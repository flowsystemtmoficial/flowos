import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/mentor_controller.dart';
import '../data/mentor_repository.dart';
import '../data/mentor_specialists.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'mentor_chat.dart';

class MentorScreen extends ConsumerStatefulWidget {
  final MentorSpecialist? specialist;
  final String? initialQuestion, marketId, initialResearchTopic;
  const MentorScreen({
    super.key,
    this.specialist,
    this.initialQuestion,
    this.marketId,
    this.initialResearchTopic,
  });
  @override
  ConsumerState<MentorScreen> createState() => _MentorScreenState();
}

class _MentorScreenState extends ConsumerState<MentorScreen> {
  late final MentorController _controller;
  bool _copiandoDossie = false;

  @override
  void initState() {
    super.initState();
    _controller = MentorController(
      ref.read(mentorRepositoryProvider),
      specialist: kMentorSupremo,
    );
    _controller.marketId = widget.marketId;
    _controller.researchTopic = widget.initialResearchTopic ?? '';
    _controller.researchEnabled = _controller.researchTopic.isNotEmpty;
    _controller.initialise();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _copiarPromptMestreSupremo() async {
    if (_copiandoDossie) return;
    setState(() => _copiandoDossie = true);
    try {
      final dossie = await ref.read(mentorRepositoryProvider).dossieSupremo();
      final camadas = (dossie['camadas'] as List?) ?? const [];
      final buf = StringBuffer()
        ..writeln('# 🔱 DOSSIÊ & PROMPT MESTRE SUPREMO · SISTEMA TRIFORCE')
        ..writeln(
          'Você agora atua como o Conselho Consultivo e Estrategista-Chefe Supremo do meu Sistema Operacional Triforce.',
        )
        ..writeln(
          'Abaixo está a fotografia real e atualizada de todas as áreas da minha vida, identidade, valores, pilares, metas, hábitos, tarefas, segundo cérebro e negócios.',
        )
        ..writeln(
          'Toda resposta ou plano que você me der deve cruzar essas camadas, respeitar meus Valores e mover minhas Metas Ativas.\n',
        );
      for (final c in camadas) {
        if (c is Map) {
          buf.writeln('---');
          buf.writeln('## 📌 ${c['label'] ?? c['source'] ?? 'Camada'}');
          buf.writeln('```json');
          buf.writeln(const JsonEncoder.withIndent('  ').convert(c['data']));
          buf.writeln('```\n');
        }
      }
      buf
        ..writeln('---')
        ..writeln('## 🎯 PROTOCOLO DE RESPOSTA')
        ..writeln('1. Valide o alinhamento com meus Valores, Bússola, Memórias Permanentes e Metas de 2027.')
        ..writeln(
          '2. Conecte a recomendação nos 4 níveis da pirâmide: Processo (✅) → Consistência (💪) → Resultado (🏆) → Jornada/Identidade (🧭).',
        )
        ..writeln(
          '3. SOMENTE SE você identificar organicamente uma oportunidade real de melhoria de produto, UX ou automação para o Triforce ou qualquer outro app do meu ecossistema (FitFlow, Sentinela GPS, BarberFlow, GrillFlow, AutoFlow, Infra IA), inclua uma sugestão prática de melhoria. Não force sugestões se não identificar.',
        )
        ..writeln('4. Seja cirúrgico, prático e direto ao ponto, sem conselhos genéricos.\n')
        ..writeln('## 💬 MINHA DEMANDA AGORA:')
        ..writeln('[Escreva aqui o que você quer resolver]');

      await Clipboard.setData(ClipboardData(text: buf.toString()));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF0F172A),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.5)),
            ),
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Color(0xFF00E5FF), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Prompt Mestre Supremo copiado com todos os seus dados reais do Triforce! Cole em qualquer IA.',
                    style: alnText(12.5, color: Colors.white, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _copiandoDossie = false);
    }
  }

  Future<void> _limparConversa() async {
    if (_controller.busy || _controller.messages.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('🧹 Limpar conversa?', style: alnText(16, weight: FontWeight.w800)),
        content: Text(
          'O histórico visual deste chat será limpo para começar um novo raciocínio. '
          'Seus dados do Triforce e suas Memórias Permanentes continuam intactos.',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Limpar conversa'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _controller.clearChat();
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < 600;
    final isWide = width >= 860;
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      mostrarAssistente: false,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.mentor),
      appBar: AppBar(
        toolbarHeight: 46,
        backgroundColor: Colors.transparent,
        title: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final spec = _controller.specialist ?? kMentorSupremo;
            final title = spec.id == 'supremo'
                ? 'Jarvis'
                : 'Jarvis · ${spec.name}';
            return FlowAppBarTitle(
              title: title,
              icon: Icons.auto_awesome,
            );
          },
        ),
        actions: [
          if (!isWide)
            IconButton(
              tooltip: 'Papéis & Plataformas',
              onPressed: _openRolesSheet,
              icon: const Icon(Icons.groups_rounded, color: Color(0xFF38BDF8), size: 20),
            ),
          IconButton(
            tooltip: 'Abrir TRI (Ação Rápida)',
            onPressed: () => abrirAssistente(context),
            icon: const Icon(Icons.smart_toy_rounded, color: Color(0xFFA78BFA), size: 19),
          ),
          IconButton(
            tooltip: 'Copiar Prompt Mestre Supremo (com todos os seus dados reais do Triforce)',
            onPressed: _copiandoDossie ? null : _copiarPromptMestreSupremo,
            icon: isMobile
                ? const Icon(Icons.auto_awesome_rounded, color: Color(0xFF00E5FF), size: 18)
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome_rounded, color: Color(0xFF00E5FF), size: 14),
                        const SizedBox(width: 5),
                        Text(
                          _copiandoDossie ? 'Gerando…' : 'Copiar Prompt Mestre',
                          style: alnText(11.5, color: const Color(0xFF00E5FF), weight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
          ),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => IconButton(
              tooltip: 'Limpar conversa',
              onPressed: _controller.busy || _controller.messages.isEmpty ? null : _limparConversa,
              icon: isMobile
                  ? const Icon(Icons.delete_sweep_outlined, color: Color(0xFFF87171), size: 18)
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.delete_sweep_outlined, color: Color(0xFFF87171), size: 15),
                          const SizedBox(width: 4),
                          Text(
                            'Limpar chat',
                            style: alnText(11.5, color: const Color(0xFFF87171), weight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          IconButton(
            tooltip: 'Memória Permanente do Triforce',
            onPressed: () => context.go('/alinhamento/memoria'),
            icon: const Icon(Icons.bookmarks_outlined, size: 19),
          ),
        ],
      ),
    body: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        if (_controller.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_controller.status.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Não foi possível abrir o Jarvis.'),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _controller.initialise,
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          );
        }
        final chat = MentorChat(
          controller: _controller,
          initialQuestion: widget.initialQuestion,
        );
        if (!isWide) return chat;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 280,
              child: _JarvisRosterSidebar(
                controller: _controller,
                onRoleSelected: (role) => _controller.selectRole(role),
                onNewChat: () => _controller.newSession(),
              ),
            ),
            Container(width: 1, color: kAlnBorder),
            Expanded(child: chat),
          ],
        );
      },
    ),
  );
}

  void _openRolesSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kAlnSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.82,
        child: _JarvisRosterSidebar(
          controller: _controller,
          onRoleSelected: (role) {
            Navigator.of(ctx).pop();
            _controller.selectRole(role);
          },
          onNewChat: () {
            Navigator.of(ctx).pop();
            _controller.newSession();
          },
        ),
      ),
    );
  }
}

class _JarvisRosterSidebar extends ConsumerStatefulWidget {
  final MentorController controller;
  final ValueChanged<MentorSpecialist> onRoleSelected;
  final VoidCallback onNewChat;

  const _JarvisRosterSidebar({
    required this.controller,
    required this.onRoleSelected,
    required this.onNewChat,
  });

  @override
  ConsumerState<_JarvisRosterSidebar> createState() => _JarvisRosterSidebarState();
}

class _JarvisRosterSidebarState extends ConsumerState<_JarvisRosterSidebar> {
  final _searchCtrl = TextEditingController();
  int _tab = 0; // 0 = Todos, 1 = Plataformas, 2 = Infra IA
  bool _platformsExpanded = true;
  bool _infraExpanded = true;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logos = ref.watch(ecosystemLogosProvider).asData?.value ?? const {};
    final activeSpec = widget.controller.specialist ?? kMentorSupremo;
    final query = _searchCtrl.text.trim().toLowerCase();
    bool matches(MentorSpecialist r) =>
        query.isEmpty ||
        r.name.toLowerCase().contains(query) ||
        r.role.toLowerCase().contains(query);
    final filteredRoles = kPlatformRoles.where(matches).toList();
    final filteredInfra = kInfraIaRoles.where(matches).toList();

    return Container(
      color: const Color(0xFF0C0E14),
      child: Column(
        children: [
          // Top Search + Add button
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: kAlnSurfaceAlt,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: kAlnBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, size: 15, color: kAlnTextSec),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            style: alnText(12),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: 'Buscar...',
                              hintStyle: alnText(12, color: kAlnTextSec),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Nova conversa neste papel',
                  onPressed: widget.onNewChat,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: const Icon(Icons.add_rounded, size: 20, color: Colors.white70),
                ),
              ],
            ),
          ),

          // Filter Tabs: Todos | Plataformas
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _rosterTab('Todos', 0),
                const SizedBox(width: 14),
                _rosterTab('Plataformas', 1, count: kPlatformRoles.length),
                const SizedBox(width: 14),
                _rosterTab('Infra IA', 2, count: kInfraIaRoles.length),
              ],
            ),
          ),
          Container(height: 1, color: kAlnBorder),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 20),
              children: [
                // Featured Orchestrator Avatar (Jarvis)
                if (_tab == 0 && (query.isEmpty || 'jarvis orquestrador'.contains(query)))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: InkWell(
                      onTap: () => widget.onRoleSelected(kMentorSupremo),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                        decoration: BoxDecoration(
                          color: activeSpec.id == 'supremo'
                              ? kAlnPrimary.withValues(alpha: 0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: activeSpec.id == 'supremo'
                                ? kAlnPrimary.withValues(alpha: 0.45)
                                : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF38BDF8), Color(0xFF6366F1)],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
                                        blurRadius: 14,
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text('🔱', style: TextStyle(fontSize: 26)),
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1E293B),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    child: Text(
                                      '${kAllJarvisRoles.length}',
                                      style: alnText(9.5, weight: FontWeight.w800),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text('Jarvis', style: alnText(13, weight: FontWeight.w800)),
                            const SizedBox(height: 3),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Orquestrador',
                                style: alnText(10, color: kAlnTextSec, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Pasta: Infraestruturas de IA
                if (_tab != 1) ...[
                  _folderHeader(
                    'Infraestruturas de IA (${filteredInfra.length})',
                    _infraExpanded,
                    () => setState(() => _infraExpanded = !_infraExpanded),
                  ),
                  if (_infraExpanded) ...[
                    const SizedBox(height: 4),
                    for (final role in filteredInfra)
                      _platformRoleTile(role, activeSpec.id == role.id, logos),
                  ],
                  const SizedBox(height: 10),
                ],

                // Pasta: Plataformas
                if (_tab != 2) ...[
                  _folderHeader(
                    'Plataformas (${filteredRoles.length})',
                    _platformsExpanded,
                    () => setState(() => _platformsExpanded = !_platformsExpanded),
                  ),
                  if (_platformsExpanded) ...[
                    const SizedBox(height: 4),
                    for (final role in filteredRoles)
                      _platformRoleTile(role, activeSpec.id == role.id, logos),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _folderHeader(String label, bool expanded, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          children: [
            Text(
              label,
              style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec),
            ),
            const Spacer(),
            Icon(
              expanded ? Icons.folder_open_rounded : Icons.folder_rounded,
              size: 15,
              color: kAlnTextSec,
            ),
          ],
        ),
      ),
    );
  }

  Widget _rosterTab(String label, int index, {int? count}) {
    final selected = _tab == index;
    return InkWell(
      onTap: () => setState(() => _tab = index),
      child: Container(
        padding: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? kAlnPrimary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: alnText(
                12,
                weight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? Colors.white : kAlnTextSec,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 5),
              Text(
                '$count',
                style: alnText(
                  11,
                  weight: FontWeight.w700,
                  color: selected ? kAlnPrimary : kAlnTextSec,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _platformRoleTile(
    MentorSpecialist role,
    bool selected,
    Map<String, String> logos,
  ) {
    final meta = kPlatformRoleMeta[role.id];
    final color = meta?.color ?? kAlnPrimary;
    final logoUrl = meta != null ? logos[meta.ecosystemKey] : null;
    final hasSession = widget.controller.sessions.any(
      (s) => '${s['title'] ?? ''}'.startsWith('[${role.name}]'),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: () => widget.onRoleSelected(role),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.4) : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.85), color.withValues(alpha: 0.35)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.all(2),
                child: ClipOval(
                  child: Container(
                    color: const Color(0xFF0F131D),
                    alignment: Alignment.center,
                    child: (logoUrl != null && logoUrl.isNotEmpty)
                        ? Image.network(
                            normalizeUrl(logoUrl),
                            width: 26,
                            height: 26,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) =>
                                Text(role.icon, style: const TextStyle(fontSize: 18)),
                          )
                        : Text(role.icon, style: const TextStyle(fontSize: 18)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            role.name,
                            style: alnText(13, weight: FontWeight.w800),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (meta != null) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              meta.tag,
                              style: alnText(9.5, color: kAlnTextSec, weight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasSession ? 'Conversa ativa · ${role.role}' : role.role,
                      style: alnText(11, color: kAlnTextSec),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
