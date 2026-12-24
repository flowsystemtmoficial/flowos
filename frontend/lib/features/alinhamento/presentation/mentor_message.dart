import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/mentor_repository.dart';
import 'alinhamento_theme.dart';
import 'memory_editor.dart';
import 'mentor_research_result.dart';

/// Remove citações internas como [S1], [S15], [W1], [S1, S3] do texto.
String cleanMentorText(String raw) {
  return raw
      .replaceAll(RegExp(r'[ \t]*\[[SW]\d+(?:\s*,\s*[SW]\d+)*\]'), '')
      .replaceAll(RegExp(r' +([.,;:])'), r'$1')
      .trim();
}

/// Remove o cabeçalho interno [PAPEL ATIVO: ...] da bolha do usuário.
String cleanUserPromptText(String raw) {
  final match = RegExp(
    r'^\[PAPEL ATIVO:[^\]]+\][\s\S]*?\n\nSOLICITAÇÃO:\n([\s\S]*)$',
  ).firstMatch(raw);
  if (match != null) {
    return (match.group(1) ?? raw).trim();
  }
  return raw;
}

/// Remove a linha de anexos ("📎 arquivo") acrescentada ao corpo ao enviar.
String stripAttachmentLine(String body) =>
    body.replaceFirst(RegExp(r'\n📎 [^\n]*$'), '').trim();

class MentorMessage extends StatelessWidget {
  final MentorRow message;
  final void Function(String prompt)? onSendPrompt;
  final void Function(MentorRow message, String newText)? onEdit;
  final bool busy;
  final String assistantName;

  const MentorMessage({
    super.key,
    required this.message,
    this.onSendPrompt,
    this.onEdit,
    this.busy = false,
    this.assistantName = 'Jarvis',
  });

  Future<void> _editAndResend(BuildContext context, String original) async {
    final controller = TextEditingController(text: stripAttachmentLine(original));
    final edited = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16161D),
        title: Text('Editar mensagem', style: alnText(15, weight: FontWeight.w800)),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                minLines: 3,
                maxLines: 10,
                maxLength: 3000,
                style: alnText(14),
              ),
              const SizedBox(height: 6),
              Text(
                'Esta mensagem e as respostas seguintes serão apagadas e a conversa continua a partir do texto editado.',
                style: alnText(11, color: Colors.orangeAccent),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Reenviar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (edited == null || edited.isEmpty || edited == stripAttachmentLine(original)) {
      return;
    }
    onEdit?.call(message, edited);
  }

  List<({String label, String prompt})> _extractSuggestionButtons(
    String cleanBody,
    List<dynamic> sources,
  ) {
    final out = <({String label, String prompt})>[];
    for (final s in sources) {
      if (s is Map && '${s['source'] ?? ''}' == 'suggestion:prompt') {
        final label = '${s['label'] ?? ''}'.trim();
        final prompt = '${s['route'] ?? s['title'] ?? ''}'.trim();
        if (label.isNotEmpty && prompt.isNotEmpty) {
          out.add((label: label, prompt: prompt));
        }
      }
    }
    if (out.isNotEmpty) return out;

    final lower = cleanBody.toLowerCase();
    final hasOfferQuestion = RegExp(
      r'(quer que eu\s+(cadastr|cri|adicion|registr|estrutur|mont)|deseja que eu\s+(cadastr|cri|adicion|registr)|posso\s+(cadastrar|criar|adicionar|registrar)|sugestão estratégica:.*\?)',
      caseSensitive: false,
    ).hasMatch(cleanBody);

    if (hasOfferQuestion) {
      if (lower.contains('livro')) {
        out.add((
          label: '📚 Cadastrar esses livros na Biblioteca agora',
          prompt:
              'Sim! Cadastre agora na minha Biblioteca de Livros todos os livros que você acabou de sugerir (usando a ação criar_livro para cada um).',
        ));
      } else if (lower.contains('hábito') || lower.contains('habito')) {
        out.add((
          label: '💪 Criar hábitos sugeridos no sistema',
          prompt:
              'Sim! Crie agora no sistema os hábitos que você acabou de sugerir.',
        ));
      } else if (lower.contains('meta')) {
        out.add((
          label: '🎯 Criar metas sugeridas no Planner',
          prompt:
              'Sim! Crie agora no Planner de Metas as metas que você acabou de sugerir.',
        ));
      } else if (lower.contains('tarefa') || lower.contains('batalha')) {
        out.add((
          label: '✅ Criar tarefas sugeridas agora',
          prompt:
              'Sim! Crie agora nas minhas tarefas os itens que você acabou de sugerir.',
        ));
      } else {
        out.add((
          label: '✨ Confirmar e cadastrar sugestão no Triforce',
          prompt:
              'Sim! Pode cadastrar e executar agora no sistema a sugestão que você acabou de fazer.',
        ));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final user = message['role'] == 'user';
    final sources = (message['sources'] as List?) ?? [];
    final coverage = (message['coverage'] as List?) ?? [];
    final selected = coverage
        .where((e) => (e['selected'] as num? ?? 0) > 0)
        .length;
    final unavailable = coverage.where((e) => e['available'] == false).length;
    final partial = coverage.any(
      (e) => (e['total'] as num? ?? 0) > (e['selected'] as num? ?? 0),
    );
    final rawBody = '${message['body'] ?? ''}';
    final body = user ? cleanUserPromptText(rawBody) : cleanMentorText(rawBody);

    // Filtra apenas ações executadas (action:*) e links reais da Web (web:google),
    // ocultando os chips internos [S1], [S2]...
    final visibleChips = sources.where((s) {
      if (s is! Map) return false;
      final src = '${s['source'] ?? ''}';
      return src.startsWith('action:') || src == 'web:google';
    }).toList();

    final suggestionButtons = user
        ? const <({String label, String prompt})>[]
        : _extractSuggestionButtons(body, sources);

    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: user ? null : double.infinity,
        constraints: user ? const BoxConstraints(maxWidth: 620) : null,
        margin: EdgeInsets.only(bottom: user ? 16 : 26, top: user ? 4 : 0),
        padding: user
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 11)
            : EdgeInsets.zero,
        decoration: user
            ? BoxDecoration(
                color: kAlnPrimary.withValues(alpha: .16),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(6),
                ),
                border: Border.all(color: kAlnPrimary.withValues(alpha: .28)),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!user)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFF00E5FF)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: const Text('🔱', style: TextStyle(fontSize: 13)),
                    ),
                    const SizedBox(width: 8),
                    Text(assistantName, style: alnText(12.5, weight: FontWeight.w800)),
                  ],
                ),
              ),
            _MentorMarkdownView(text: body),
            if (user && onEdit != null)
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Editar e reenviar',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  icon: const Icon(Icons.edit_outlined, size: 15, color: kAlnTextSec),
                  onPressed: busy ? null : () => _editAndResend(context, body),
                ),
              ),
            if (!user)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Copiar resposta',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                      icon: const Icon(Icons.copy_outlined, size: 15, color: kAlnTextSec),
                      onPressed: () => Clipboard.setData(ClipboardData(text: body)),
                    ),
                    IconButton(
                      tooltip: 'Guardar na memória',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                      icon: const Icon(Icons.bookmark_add_outlined, size: 16, color: kAlnTextSec),
                      onPressed: () {
                        final firstLine = body
                            .split('\n')
                            .first
                            .replaceAll(RegExp(r'[#*`]'), '')
                            .trim();
                        editTriforceMemory(context, {
                          'title': firstLine.substring(0, firstLine.length.clamp(0, 160)),
                          'body': body.substring(0, body.length.clamp(0, 6000)),
                          'category': 'aprendizado',
                          'source':
                              'Resposta do Jarvis. Revise as informações antes de salvar.',
                          'use_in_mentor': false,
                        });
                      },
                    ),
                  ],
                ),
              ),
            if (!user && suggestionButtons.isNotEmpty && onSendPrompt != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final btn in suggestionButtons)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: kAlnPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: busy ? null : () => onSendPrompt!(btn.prompt),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                      label: Text(
                        btn.label,
                        style: alnText(12, color: Colors.white, weight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ],
            if (!user && message['research'] is Map)
              MentorResearchResult(research: message['research']),
            if (user &&
                ['failed', 'uncertain'].contains(message['request_status']))
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Resposta não concluída.',
                      style: alnText(11, color: Colors.orangeAccent),
                    ),
                    if (onSendPrompt != null)
                      TextButton.icon(
                        onPressed: busy ? null : () => onSendPrompt!(body),
                        icon: const Icon(Icons.refresh_rounded, size: 14),
                        label: Text(
                          'Tentar de novo',
                          style: alnText(11, color: kAlnPrimary, weight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
              ),
            if (visibleChips.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final source in visibleChips)
                    Builder(
                      builder: (context) {
                        final isAction =
                            '${source['source'] ?? ''}'.startsWith('action:');
                        final route = '${source['route'] ?? ''}';
                        return ActionChip(
                          backgroundColor: isAction
                              ? const Color(0xFF10B981).withValues(alpha: 0.16)
                              : null,
                          side: isAction
                              ? BorderSide(
                                  color: const Color(0xFF10B981)
                                      .withValues(alpha: 0.5),
                                )
                              : null,
                          avatar: Icon(
                            isAction ? Icons.bolt_rounded : Icons.public,
                            size: 14,
                            color: isAction ? const Color(0xFF10B981) : null,
                          ),
                          label: Text(
                            '${source['label']}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  isAction ? FontWeight.w700 : FontWeight.normal,
                              color: isAction ? const Color(0xFF34D399) : null,
                            ),
                          ),
                          onPressed: source['source'] == 'web:google' &&
                                  isMentorWebLink(route)
                              ? () => launchUrl(
                                    Uri.parse(route),
                                    mode: LaunchMode.externalApplication,
                                  )
                              : (route.startsWith('/alinhamento/') ||
                                        route.startsWith('/cerebro/'))
                                  ? () => context.go(route)
                                  : null,
                        );
                      },
                    ),
                ],
              ),
            ],
            if (!user && coverage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '$selected fontes com registros selecionados${partial ? ' · Amostra de contexto' : ''}${unavailable > 0 ? ' · $unavailable fontes indisponíveis' : ''}',
                  style: alnText(10, color: kAlnTextSec),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Renderizador de Markdown leve e selecionável para as respostas do Mentor
/// (converte ### títulos, **negrito**, *itálico* e `código` sem mostrar asteriscos brutos).
class _MentorMarkdownView extends StatelessWidget {
  final String text;
  const _MentorMarkdownView({required this.text});

  @override
  Widget build(BuildContext context) {
    final baseStyle = alnText(14).copyWith(
      height: 1.6,
      color: Colors.white.withValues(alpha: 0.92),
    );
    final bulletRe = RegExp(r'^(\s*)([-•]|\*(?=\s)|\d+[.)])\s+(.*)$');
    final blocks = <Widget>[];
    for (final line in text.split('\n')) {
      final trimmed = line.trimLeft();
      if (trimmed.isEmpty) {
        blocks.add(const SizedBox(height: 8));
        continue;
      }
      Widget? heading(int cut, double size, FontWeight w, Color c, double top) {
        return Padding(
          padding: EdgeInsets.only(top: top, bottom: 4),
          child: Text.rich(TextSpan(
            children: _parseInline(
              trimmed.substring(cut),
              alnText(size, weight: w, color: c).copyWith(height: 1.45),
            ),
          )),
        );
      }

      if (trimmed.startsWith('### ')) {
        blocks.add(heading(4, 15, FontWeight.w800, const Color(0xFFC4B5FD), 8)!);
      } else if (trimmed.startsWith('## ')) {
        blocks.add(heading(3, 16.5, FontWeight.w800, Colors.white, 10)!);
      } else if (trimmed.startsWith('# ')) {
        blocks.add(heading(2, 18, FontWeight.w900, Colors.white, 12)!);
      } else if (RegExp(r'^\d+[.)]\s+\S.{0,90}:?\s*$').hasMatch(trimmed) &&
          RegExp(r'^\d+[.)]\s+\*\*').hasMatch(trimmed)) {
        blocks.add(Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Text.rich(TextSpan(children: _parseInline(trimmed, baseStyle))),
        ));
      } else {
        final m = bulletRe.firstMatch(line);
        if (m != null) {
          final indent = (m.group(1) ?? '').length;
          final marker = m.group(2)!;
          final numbered = RegExp(r'\d').hasMatch(marker);
          blocks.add(Padding(
            padding: EdgeInsets.only(
              left: 4.0 + (indent >= 2 ? 18 : 0),
              top: 2,
              bottom: 2,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: numbered ? 24 : 16,
                  child: Text(
                    numbered ? marker : '•',
                    style: baseStyle.copyWith(
                      color: const Color(0xFFA78BFA),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: _parseInline(m.group(3)!, baseStyle)),
                  ),
                ),
              ],
            ),
          ));
        } else {
          blocks.add(Text.rich(TextSpan(children: _parseInline(line, baseStyle))));
        }
      }
    }
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: blocks,
      ),
    );
  }

  List<InlineSpan> _parseInline(String input, TextStyle base) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'\*\*\*(.+?)\*\*\*|\*\*(.+?)\*\*|\*([^\*\n]+?)\*|`([^`\n]+?)`',
    );
    var lastEnd = 0;
    for (final match in pattern.allMatches(input)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: input.substring(lastEnd, match.start), style: base));
      }
      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: match.group(1),
            style: base.copyWith(
              fontWeight: FontWeight.w800,
              fontStyle: FontStyle.italic,
              color: Colors.white,
            ),
          ),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: base.copyWith(
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: match.group(3),
            style: base.copyWith(
              fontStyle: FontStyle.italic,
              color: const Color(0xFFE2E8F0),
            ),
          ),
        );
      } else if (match.group(4) != null) {
        spans.add(
          TextSpan(
            text: match.group(4),
            style: base.copyWith(
              fontFamily: 'monospace',
              color: const Color(0xFF38BDF8),
              backgroundColor: Colors.white.withValues(alpha: 0.08),
            ),
          ),
        );
      }
      lastEnd = match.end;
    }
    if (lastEnd < input.length) {
      spans.add(TextSpan(text: input.substring(lastEnd), style: base));
    }
    return spans;
  }
}
