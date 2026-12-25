import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'mentor_repository.dart';
import 'mentor_specialists.dart';
import 'mentor_question.dart';

class MentorController extends ChangeNotifier {
  static const _activeRolePrefKey = 'jarvis_active_role_id';

  final MentorRepository repository;
  MentorSpecialist? specialist;
  MentorController(this.repository, {this.specialist}) {
    if (specialist != null) {
      focus = specialist!.defaultFocus;
    }
  }
  List<MentorRow> sessions = [], messages = [], _allMessages = [];
  MentorRow status = {};
  String? sessionId, previous, error;
  String? marketId;

  /// Quando definido, o Jarvis fica travado nesta infra (system_key): o servidor manda só os
  /// dados dela e libera as ações da infra. Ignora o papel salvo no roster global.
  String? infraKey;

  /// Tela aberta quando a pergunta é feita pelo copilot da infra.
  String telaAtual = '';

  /// Chamado depois de cada resposta: a IA pode ter gravado dados.
  void Function()? onRespondido;
  bool researchEnabled = false;
  bool deepMode = false;
  String researchTopic = '';
  String focus = 'geral';
  String busyStage = '';
  List<Map<String, dynamic>> attachments = [];
  Timer? _stageTimer;
  bool loading = true, busy = false, disposed = false;
  bool get enabled => status['enabled'] == true;
  void emit() {
    if (!disposed) notifyListeners();
  }

  void setSpecialist(MentorSpecialist? s) {
    specialist = s;
    if (s != null && sessionId == null) {
      focus = s.defaultFocus;
    }
    emit();
  }

  Future<void> selectRole(MentorSpecialist role) async {
    if (busy) return;
    specialist = role;
    focus = role.defaultFocus;
    error = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeRolePrefKey, role.id);
    } catch (_) {}
    _applyRoleFilter();
    emit();
  }

  Future<void> initialise() async {
    loading = true;
    error = null;
    emit();
    try {
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedId = infraKey == null ? prefs.getString(_activeRolePrefKey) : null;
        if (savedId != null && savedId.isNotEmpty) {
          final found = savedId == kMentorSupremo.id
              ? kMentorSupremo
              : kAllJarvisRoles.cast<MentorSpecialist?>().firstWhere(
                    (r) => r?.id == savedId,
                    orElse: () => null,
                  );
          if (found != null) {
            specialist = found;
            focus = found.defaultFocus;
          }
        }
      } catch (_) {}
      await refresh();
    } catch (e) {
      error = '$e';
    }
    loading = false;
    emit();
  }

  Future<void> refresh() async {
    status = await repository.status();
    sessions = await repository.sessions();
    if (sessions.isNotEmpty) {
      sessionId ??= '${sessions.first['id']}';
      final result = await repository.messages(sessionId!);
      if (result['sessionId'] != null) {
        sessionId = '${result['sessionId']}';
      }
      setMessages(result);
    }
  }

  void newSession() {
    if (busy) return;
    sessionId = null;
    marketId = null;
    researchEnabled = false;
    researchTopic = '';
    previous = null;
    messages = [];
    error = null;
    emit();
  }

  Future<void> select(MentorRow row) async {
    if (busy) return;
    busy = true;
    error = null;
    emit();
    try {
      final result = await repository.messages('${row['id']}');
      sessionId = '${row['id']}';
      focus = '${row['focus']}';
      setMessages(result);
      final savedContext = mentorConversationContext(messages);
      marketId = savedContext.marketId;
      researchTopic = savedContext.topic;
      researchEnabled = researchTopic.isNotEmpty;
    } catch (e) {
      error = '$e';
    }
    busy = false;
    emit();
  }

  void _applyRoleFilter() {
    final spec = specialist ?? kMentorSupremo;
    final targetKey = spec.id == 'supremo'
        ? 'supremo'
        : spec.name.trim().toLowerCase();
    final roleRegex = RegExp(r'^\[PAPEL ATIVO:\s*([^\(\]\n]+)');
    String currentRole = 'supremo';
    // A IA da infra já se chamou "Jarvis · <infra>": a função (o setor) liga as conversas antigas.
    final funcao = '(${spec.role})]'.toLowerCase();
    final filtered = <MentorRow>[];
    for (final m in _allMessages) {
      if (m['role'] == 'user') {
        final body = '${m['body'] ?? ''}';
        final match = roleRegex.firstMatch(body);
        currentRole = match != null
            ? match.group(1)!.trim().toLowerCase()
            : 'supremo';
        final header = body.split('\n').first.toLowerCase();
        if (spec.isInfra && currentRole.startsWith('jarvis · ') && header.contains(funcao)) {
          currentRole = targetKey;
        }
      }
      if (currentRole == targetKey) {
        filtered.add(m);
      }
    }
    messages = filtered;
  }

  void setMessages(MentorRow result, {bool prepend = false}) {
    final rows = (result['messages'] as List)
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    _allMessages = prepend ? [...rows, ..._allMessages] : rows;
    _applyRoleFilter();
    previous = result['previous']?.toString();
  }

  Future<void> older() async {
    if (busy || sessionId == null || previous == null) return;
    busy = true;
    emit();
    try {
      setMessages(
        await repository.messages(sessionId!, before: previous),
        prepend: true,
      );
    } catch (e) {
      error = '$e';
    }
    busy = false;
    emit();
  }

  /// Carrega todas as páginas anteriores da conversa (o servidor entrega 80 por vez) e devolve
  /// as mensagens do papel ativo, em ordem cronológica. Usado pela exportação.
  Future<List<MentorRow>> loadFullConversation() async {
    if (busy) return messages;
    busy = true;
    emit();
    try {
      // Limite de segurança contra um cursor que nunca zera.
      for (var page = 0; page < 100 && sessionId != null && previous != null; page++) {
        setMessages(
          await repository.messages(sessionId!, before: previous),
          prepend: true,
        );
      }
      return List<MentorRow>.of(messages);
    } finally {
      busy = false;
      emit();
    }
  }

  void addAttachment(String name, String mimeType, String base64Data) {
    if (attachments.length >= 3) return;
    attachments = [
      ...attachments,
      {'name': name, 'mimeType': mimeType, 'data': base64Data},
    ];
    emit();
  }

  void removeAttachment(int index) {
    if (index < 0 || index >= attachments.length) return;
    final next = [...attachments]..removeAt(index);
    attachments = next;
    emit();
  }

  void _startStageProgress() {
    _stageTimer?.cancel();
    busyStage = 'Consultando Dossiê Holístico e Financeiro…';
    var tick = 0;
    _stageTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      tick++;
      if (!busy || disposed) return;
      if (tick == 1) {
        busyStage = 'Cruzando metas, contas e histórico…';
      } else if (tick == 2) {
        busyStage = deepMode
            ? 'Analisando em Modo Profundo…'
            : 'Analisando estratégia com IA…';
      } else {
        busyStage = 'Executando ações e finalizando resposta…';
      }
      emit();
    });
  }

  void _stopStageProgress() {
    _stageTimer?.cancel();
    _stageTimer = null;
    busyStage = '';
  }

  Future<void> dailyBriefing() => ask(
    'Faça meu Briefing Executivo de Hoje: cruze minhas contas atrasadas ou vencendo hoje, saldo das contas, Top 3 batalhas e hábitos do dia, E TAMBÉM o pulso de todas as plataformas (BioFlow visitas/cliques/NFC, Sentinela GPS faturas/veículos, GrillFlow vendas/fiado, AutoFlow estoque/parcelas, CorretorLink leads, Agenda OS e FitFlow) e da Infraestrutura de IA ImobGrowth (clientes white-label, MRR, imóveis, leads e chamados de suporte), me dando um plano de ataque direto e prático.',
  );

  Future<void> ask(String input) async {
    final question = input.trim();
    if (busy || !enabled || question.isEmpty || question.length > 3000) return;
    if (researchEnabled &&
        (researchTopic.trim().isEmpty || researchTopic.length > 400)) {
      error = 'Informe um tema público de até 400 caracteres para pesquisar.';
      emit();
      return;
    }
    busy = true;
    error = null;
    _startStageProgress();
    emit();
    final sentAttachments = [...attachments];
    attachments = [];
    try {
      final spec = specialist ?? kMentorSupremo;
      var contextualQuestion = marketId != null && marketId!.isNotEmpty
          ? buildMentorQuestion(question, null, marketId)
          : question;
      if (spec.id != 'supremo' && spec.systemPrompt.isNotEmpty) {
        contextualQuestion =
            '[PAPEL ATIVO: ${spec.name} (${spec.role})]\n${spec.systemPrompt}${telaAtual.isEmpty ? '' : '\nTELA ABERTA PELO USUÁRIO AGORA: $telaAtual. Se o pedido não disser do que se trata, é sobre essa tela.'}\n\nSOLICITAÇÃO:\n$contextualQuestion';
      }
      final sessionTitle = spec.id == 'supremo'
          ? question
          : '[${spec.name}] $question';
      sessionId ??= '${(await repository.create(sessionTitle, focus))['id']}';
      messages = [
        ...messages,
        {
          'role': 'user',
          'body': sentAttachments.isEmpty
              ? question
              : '$question\n📎 ${sentAttachments.map((a) => a['name']).join(', ')}',
          'specialist_name': spec.name,
          'specialist_icon': spec.icon,
          if (researchEnabled) 'research': {'topic': researchTopic.trim()},
        },
      ];
      emit();

      final requestId = const Uuid().v4();
      var streamingAdded = false;
      void onStreamDelta(String partial) {
        if (disposed) return;
        _stopStageProgress();
        final assistantDraft = <String, dynamic>{
          'role': 'assistant',
          'body': partial,
          'specialist_name': spec.name,
          'specialist_icon': spec.icon,
          'streaming': true,
        };
        if (!streamingAdded) {
          streamingAdded = true;
          messages = [...messages, assistantDraft];
        } else {
          messages = [
            ...messages.sublist(0, messages.length - 1),
            assistantDraft,
          ];
        }
        emit();
      }

      await repository.askStream(
        sessionId!,
        contextualQuestion,
        requestId,
        researchTopic: researchEnabled ? researchTopic.trim() : null,
        focus: focus,
        infraKey: infraKey,
        deepMode: deepMode,
        attachments: sentAttachments,
        onDelta: onStreamDelta,
      );
    } catch (e) {
      error = '$e'.replaceFirst('Exception: ', '');
    } finally {
      _stopStageProgress();
      try {
        if (sessionId != null) {
          final res = await repository.messages(sessionId!);
          setMessages(res);
        }
        await refresh();
      } catch (_) {
        error ??=
            'Não foi possível atualizar a conversa. Abra o histórico antes de reenviar.';
      }
      busy = false;
      emit();
      if (!disposed) onRespondido?.call();
    }
  }

  /// Edita uma pergunta enviada: apaga ela e tudo que veio depois (do papel ativo)
  /// e reenvia o texto corrigido.
  Future<void> editAndResend(MentorRow message, String newText) async {
    if (busy || !enabled) return;
    final text = newText.trim();
    final index = messages.indexWhere((m) => identical(m, message));
    if (text.isEmpty || text.length > 3000 || index < 0) return;
    final ids = [
      for (final m in messages.sublist(index))
        if (m['id'] != null) '${m['id']}',
    ];
    if (ids.isNotEmpty) {
      busy = true;
      error = null;
      emit();
      try {
        await repository.removeMessages(ids);
        final res = await repository.messages(sessionId ?? 'supremo');
        setMessages(res);
      } catch (e) {
        error = '$e'.replaceFirst('Exception: ', '');
        busy = false;
        emit();
        return;
      }
      busy = false;
      emit();
    }
    await ask(text);
  }

  Future<void> clearChat() async {
    if (busy) return;
    busy = true;
    error = null;
    emit();
    try {
      await repository.remove(sessionId ?? 'supremo');
      sessionId = null;
      _allMessages = [];
      messages = [];
      previous = null;
      await refresh();
    } catch (e) {
      error = '$e';
    }
    busy = false;
    emit();
  }

  Future<void> remove(MentorRow row) async {
    if (busy) return;
    busy = true;
    error = null;
    emit();
    try {
      await repository.remove('${row['id']}');
      if (sessionId == row['id']) {
        sessionId = null;
        messages = [];
        previous = null;
      }
      await refresh();
    } catch (e) {
      error = '$e';
    }
    busy = false;
    emit();
  }

  @override
  void dispose() {
    _stageTimer?.cancel();
    disposed = true;
    super.dispose();
  }
}
