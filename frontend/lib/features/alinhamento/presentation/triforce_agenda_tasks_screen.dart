import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/imob_infra_mode.dart';
import '../../../core/network/convex_client.dart';
import '../data/alinhamento_repository.dart';
import '../data/tarefa_vital.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'execucao_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

enum _AgendaTaskFilter {
  abertas('Abertas'),
  hoje('Hoje'),
  atrasadas('Atrasadas'),
  feitas('Feitas'),
  todas('Todas');

  final String label;
  const _AgendaTaskFilter(this.label);
}

/// Tela de Tarefas de um produto (Agenda OS, ImobGrowth…) vinculada diretamente
/// às Tarefas Vitais do Triforce. Uma tarefa é do produto quando pertence ao
/// plano/projeto cujo título contém uma das [keywords] ou quando a nota rápida
/// tem a [tag] (ex.: `#agendaos`).
class TriforceAgendaTasksScreen extends ConsumerStatefulWidget {
  const TriforceAgendaTasksScreen({
    super.key,
    this.productName = 'Agenda OS',
    this.keywords = const ['agenda', 'barber'],
    this.tag = '#agendaos',
    this.accentColor = const Color(0xFF8B5CF6),
    this.navIndex = AlnBottomNav.plataformas,
  });

  /// Tarefas do ImobGrowth (Triforce › Infraestruturas de IA › ImobGrowth › Tarefas).
  const TriforceAgendaTasksScreen.imobgrowth({super.key})
      : productName = 'ImobGrowth',
        keywords = const ['imobgrowth', 'imob growth', 'corretorlink'],
        tag = '#imobgrowth',
        accentColor = const Color(0xFF0EA5E9),
        navIndex = AlnBottomNav.infraIa;

  final String productName;
  final List<String> keywords;
  final String tag;
  final Color accentColor;
  final int navIndex;

  @override
  ConsumerState<TriforceAgendaTasksScreen> createState() =>
      _TriforceAgendaTasksScreenState();
}

class _TriforceAgendaTasksScreenState
    extends ConsumerState<TriforceAgendaTasksScreen> {
  Color get _accentColor => widget.accentColor;
  static const Color _green = Color(0xFF10B981);
  static const Color _red = Color(0xFFF87171);

  final _quickTitleCtrl = TextEditingController();
  bool _isCreating = false;
  bool _showAllTriforce = false;
  _AgendaTaskFilter _filter = _AgendaTaskFilter.abertas;
  String? _selectedProjectId;

  static const Duration _autoRefreshEvery = Duration(seconds: 20);
  Timer? _autoRefresh;
  DateTime? _lastSync;

  @override
  void initState() {
    super.initState();
    _autoRefresh = Timer.periodic(_autoRefreshEvery, (_) {
      if (!mounted || _isCreating) return;
      ref.invalidate(tarefasVitaisProvider);
    });
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    _quickTitleCtrl.dispose();
    super.dispose();
  }

  bool _hasKeyword(String text) =>
      widget.keywords.any((k) => text.contains(k));

  ProjetoRef? _findAgendaProject(List<ProjetoRef> projetos) {
    for (final p in projetos) {
      final t = p.titulo.toLowerCase();
      if (_hasKeyword(t)) {
        return p;
      }
    }
    return null;
  }

  bool _isAgendaTask(TarefaVital t, ProjetoRef? agendaProject) {
    if (_selectedProjectId != null && _selectedProjectId!.isNotEmpty) {
      return t.projectId == _selectedProjectId;
    }
    if (agendaProject != null && t.projectId == agendaProject.id) {
      return true;
    }
    final projTitle = (t.projetoTitulo ?? '').toLowerCase();
    if (_hasKeyword(projTitle)) {
      return true;
    }
    final nota = (t.notaRapida ?? '').toLowerCase();
    return nota.contains(widget.tag) ||
        nota.contains(widget.productName.toLowerCase());
  }

  bool _matchesStatusFilter(TarefaVital t, DateTime hoje) {
    final prazo = t.prazo ?? t.dataInicio;
    switch (_filter) {
      case _AgendaTaskFilter.abertas:
        return t.aberta;
      case _AgendaTaskFilter.hoje:
        return t.aberta && (t.top3 || (prazo != null && !prazo.isAfter(hoje)));
      case _AgendaTaskFilter.atrasadas:
        return t.atrasada;
      case _AgendaTaskFilter.feitas:
        return t.feita;
      case _AgendaTaskFilter.todas:
        return true;
    }
  }

  Future<void> _createQuickTask(ProjetoRef? agendaProject) async {
    final title = _quickTitleCtrl.text.trim();
    if (title.isEmpty || _isCreating) return;

    setState(() => _isCreating = true);
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      final targetProjectId = _selectedProjectId ?? agendaProject?.id;

      await repo.criarTarefa({
        'titulo': title,
        'vital': true,
        'tipoTarefa': 'operacional',
        'statusTarefa': 'a_fazer',
        if (targetProjectId != null && targetProjectId.isNotEmpty)
          'projectId': targetProjectId
        else
          'notaRapida': widget.tag,
      });

      _quickTitleCtrl.clear();
      ref.invalidate(tarefasVitaisProvider);
      ref.invalidate(painelExecucaoProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tarefa criada e sincronizada com o Triforce!'),
            backgroundColor: _green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao criar tarefa: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  Future<void> _linkExistingTask(
    TarefaVital t,
    ProjetoRef? agendaProject,
  ) async {
    try {
      final convex = ref.read(convexClientProvider);
      final targetProjectId = _selectedProjectId ?? agendaProject?.id;

      final payload = <String, dynamic>{
        'id': t.id,
        if (targetProjectId != null && targetProjectId.isNotEmpty)
          'projectId': targetProjectId
        else
          'notaRapida': [
            if ((t.notaRapida ?? '').trim().isNotEmpty) t.notaRapida!.trim(),
            widget.tag,
          ].join(' '),
      };

      await convex.mutation('alinhamento:updateRegistro', payload);
      ref.invalidate(tarefasVitaisProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tarefa "${t.titulo}" vinculada ao ${widget.productName}!'),
            backgroundColor: _accentColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao vincular tarefa: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _openLinkTaskSheet(
    List<TarefaVital> allTasks,
    ProjetoRef? agendaProject,
  ) {
    final candidates = allTasks
        .where((t) => t.aberta && !_isAgendaTask(t, agendaProject))
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF14161D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.link_rounded, color: _accentColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Vincular Tarefa do Triforce ao ${widget.productName}',
                      style: alnText(15, weight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (candidates.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Todas as tarefas abertas do Triforce já estão vinculadas ou não há tarefas abertas disponíveis.',
                    style: alnText(13, color: kAlnTextSec),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: candidates.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final t = candidates[i];
                      return ListTile(
                        tileColor: kAlnSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(color: kAlnBorder),
                        ),
                        title: Text(
                          '${t.vital ? '⚔️ ' : ''}${t.titulo}',
                          style: alnText(13.5, weight: FontWeight.w600),
                        ),
                        subtitle: t.projetoTitulo != null
                            ? Text(
                                '${t.projetoIcone ?? '📁'} ${t.projetoTitulo}',
                                style: alnText(11, color: kAlnTextSec),
                              )
                            : null,
                        trailing: FilledButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _linkExistingTask(t, agendaProject);
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: _accentColor,
                          ),
                          child: const Text('Vincular'),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dados = ref.watch(tarefasVitaisProvider);
    final agora = DateTime.now();
    final hoje = DateTime(agora.year, agora.month, agora.day);

    return AlnScaffold(
      navIndex: widget.navIndex,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF14161D) : Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _accentColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.task_alt_rounded,
                color: _accentColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${widget.productName} • Tarefas',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  Text(
                    'Sincronizado em tempo real com Tarefas Vitais do Triforce',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          _buildLiveBadge(isDark),
          const SizedBox(width: 16),
        ],
      ),
      body: dados.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => Center(
          child: CircularProgressIndicator(color: _accentColor),
        ),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(tarefasVitaisProvider)),
        data: (d) {
          _lastSync = DateTime.now();
          final agendaProject = _findAgendaProject(d.projetos);
          final scopedTasks = _showAllTriforce
              ? d.tarefas
              : d.tarefas
                  .where((t) => _isAgendaTask(t, agendaProject))
                  .toList();

          final openCount = scopedTasks.where((t) => t.aberta).length;
          final lateCount = scopedTasks.where((t) => t.atrasada).length;
          final todayCount = scopedTasks.where((t) {
            final p = t.prazo ?? t.dataInicio;
            return t.aberta && (t.top3 || (p != null && !p.isAfter(hoje)));
          }).length;
          final doneCount = scopedTasks.where((t) => t.feita).length;

          final visibleTasks = scopedTasks
              .where((t) => _matchesStatusFilter(t, hoje))
              .toList()
            ..sort((a, b) {
              if (_filter == _AgendaTaskFilter.feitas &&
                  a.feitaEm != null &&
                  b.feitaEm != null) {
                return b.feitaEm!.compareTo(a.feitaEm!);
              }
              final pa = a.prazo ?? a.dataInicio;
              final pb = b.prazo ?? b.dataInicio;
              if (pa == null && pb != null) return 1;
              if (pb == null && pa != null) return -1;
              if (pa != null && pb != null) {
                final c = pa.compareTo(pb);
                if (c != 0) return c;
              }
              return (a.prioridade?.index ?? 3)
                  .compareTo(b.prioridade?.index ?? 3);
            });

          return RefreshIndicator(
            color: _accentColor,
            onRefresh: () async {
              ref.invalidate(tarefasVitaisProvider);
              ref.invalidate(painelExecucaoProvider);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                _buildKpiRow(
                  isDark,
                  openCount,
                  lateCount,
                  todayCount,
                  doneCount,
                ),
                const SizedBox(height: 16),
                _buildToolbar(
                  isDark,
                  d.projetos,
                  d.tarefas,
                  agendaProject,
                  {
                    _AgendaTaskFilter.abertas: openCount,
                    _AgendaTaskFilter.hoje: todayCount,
                    _AgendaTaskFilter.atrasadas: lateCount,
                    _AgendaTaskFilter.feitas: doneCount,
                    _AgendaTaskFilter.todas: scopedTasks.length,
                  },
                ),
                const SizedBox(height: 12),
                _buildQuickCreateBar(isDark, agendaProject),
                const SizedBox(height: 16),
                if (visibleTasks.isEmpty)
                  _buildEmptyState(isDark, agendaProject, d.tarefas)
                else
                  ..._buildGroups(visibleTasks, hoje, isDark),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLiveBadge(bool isDark) {
    final t = _lastSync;
    final hh = t == null
        ? '--:--'
        : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Tooltip(
      message: 'Atualiza sozinho a cada ${_autoRefreshEvery.inSeconds}s',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: _green.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: _green,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'Ao vivo · $hh',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _green,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGroups(
    List<TarefaVital> tasks,
    DateTime hoje,
    bool isDark,
  ) {
    if (_filter == _AgendaTaskFilter.feitas) {
      return [_groupHeader('Concluídas', _green, tasks.length, isDark),
        ...tasks.map((t) => _spaced(_buildTaskCard(t, isDark)))];
    }
    final late = <TarefaVital>[];
    final today = <TarefaVital>[];
    final next = <TarefaVital>[];
    final noDate = <TarefaVital>[];
    final done = <TarefaVital>[];
    for (final t in tasks) {
      final p = t.prazo ?? t.dataInicio;
      if (t.feita) {
        done.add(t);
      } else if (t.atrasada) {
        late.add(t);
      } else if (p == null) {
        noDate.add(t);
      } else if (!p.isAfter(hoje.add(const Duration(hours: 23, minutes: 59)))) {
        today.add(t);
      } else {
        next.add(t);
      }
    }
    final groups = <(String, Color, List<TarefaVital>)>[
      ('Atrasadas', _red, late),
      ('Hoje', const Color(0xFFF5B942), today),
      ('Próximos dias', _accentColor, next),
      ('Sem prazo', kAlnTextSec, noDate),
      ('Concluídas', _green, done),
    ];
    return [
      for (final g in groups)
        if (g.$3.isNotEmpty) ...[
          _groupHeader(g.$1, g.$2, g.$3.length, isDark),
          ...g.$3.map((t) => _spaced(_buildTaskCard(t, isDark))),
          const SizedBox(height: 6),
        ],
    ];
  }

  Widget _spaced(Widget w) =>
      Padding(padding: const EdgeInsets.only(bottom: 10), child: w);

  Widget _groupHeader(String label, Color color, int count, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10, left: 2),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _relativeDate(DateTime d) {
    final n = DateTime.now();
    final hoje = DateTime(n.year, n.month, n.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(hoje).inDays;
    if (diff == 0) return 'Hoje';
    if (diff == 1) return 'Amanhã';
    if (diff == -1) return 'Ontem';
    if (diff < 0) return '${-diff} dias de atraso';
    if (diff <= 7) return 'Em $diff dias';
    return _formatDate(d);
  }

  Widget _buildKpiRow(
    bool isDark,
    int open,
    int late,
    int today,
    int done,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;
        final cardWidth = isWide
            ? (constraints.maxWidth - 36) / 4
            : (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildKpiCard('Abertas', '$open', Icons.pending_actions_rounded, _accentColor, cardWidth, isDark),
            _buildKpiCard('Atrasadas', '$late', Icons.warning_amber_rounded, late > 0 ? _red : kAlnTextSec, cardWidth, isDark),
            _buildKpiCard('Para hoje', '$today', Icons.today_rounded, const Color(0xFFF5B942), cardWidth, isDark),
            _buildKpiCard('Feitas', '$done', Icons.check_circle_rounded, _green, cardWidth, isDark),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(
    String label,
    String value,
    IconData icon,
    Color color,
    double width,
    bool isDark,
  ) {
    return Container(
      width: cardWidthOrMin(width),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  double cardWidthOrMin(double w) => w < 120 ? 120 : w;

  Widget _buildToolbar(
    bool isDark,
    List<ProjetoRef> projetos,
    List<TarefaVital> allTasks,
    ProjetoRef? agendaProject,
    Map<_AgendaTaskFilter, int> counts,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12,
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final f in _AgendaTaskFilter.values)
            ChoiceChip(
              label: Text('${f.label} · ${counts[f] ?? 0}'),
              showCheckmark: false,
              selected: _filter == f,
              selectedColor: _accentColor,
              labelStyle: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _filter == f
                    ? Colors.white
                    : (isDark ? Colors.white70 : Colors.black87),
              ),
              onSelected: (_) => setState(() => _filter = f),
            ),
          FilterChip(
            label: const Text('Todas do Triforce'),
            selected: _showAllTriforce,
            selectedColor: const Color(0xFF00E5FF).withValues(alpha: 0.2),
            onSelected: (v) => setState(() => _showAllTriforce = v),
          ),
          if (projetos.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F1115) : const Color(0xFFF1F3F5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedProjectId ?? '__auto__',
                  dropdownColor: isDark ? const Color(0xFF14161D) : Colors.white,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: '__auto__',
                      child: Text('Vínculo: ${widget.productName} (Auto)'),
                    ),
                    ...projetos.map(
                      (p) => DropdownMenuItem(
                        value: p.id,
                        child: Text('${p.icone ?? '📁'} ${p.titulo}'),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _selectedProjectId =
                          (val == null || val == '__auto__') ? null : val;
                    });
                  },
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => _openLinkTaskSheet(allTasks, agendaProject),
            icon: const Icon(Icons.link_rounded, size: 16),
            label: const Text('Vincular existente'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accentColor,
              side: BorderSide(color: _accentColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickCreateBar(bool isDark, ProjetoRef? agendaProject) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _accentColor.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.add_rounded, color: _accentColor),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _quickTitleCtrl,
              onSubmitted: (_) => _createQuickTask(agendaProject),
              decoration: InputDecoration(
                hintText: 'Nova tarefa rápida do ${widget.productName} (vai direto para o Triforce)...',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white38 : Colors.black38,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),
          if (_isCreating)
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _accentColor,
              ),
            )
          else
            FilledButton(
              onPressed: () => _createQuickTask(agendaProject),
              style: FilledButton.styleFrom(
                backgroundColor: _accentColor,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              child: const Text('Criar'),
            ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(TarefaVital t, bool isDark) {
    final prazo = t.prazo ?? t.dataInicio;
    return Material(
      color: isDark ? const Color(0xFF14161D) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: t.atrasada
              ? _red.withValues(alpha: 0.5)
              : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          // No ImobGrowth web só abrem rotas da infra: vai direto ao formulário (editar/excluir).
          await context.push(
            isImobInfraOnlyOf(context)
                ? '${GoRouterState.of(context).uri.path}/${t.id}'
                : '/alinhamento/tarefas/${t.id}',
          );
          ref.invalidate(tarefasVitaisProvider);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: t.feita,
                activeColor: _green,
                side: const BorderSide(color: kAlnTextSec, width: 1.5),
                onChanged: t.status == StatusTarefa.cancelado
                    ? null
                    : (v) => concluirTarefa(
                          context,
                          ref,
                          id: t.id,
                          feito: v == true,
                          vital: t.vital,
                          titulo: t.titulo,
                          projectId: t.projectId,
                          visionId: t.visionId,
                          identityId: t.identityId,
                        ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t.top3 ? '⭐ ' : ''}${t.vital ? '⚔️ ' : ''}${t.titulo}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: t.feita
                              ? kAlnTextSec
                              : (isDark ? Colors.white : Colors.black87),
                          decoration: t.feita ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (t.projetoTitulo != null)
                            _chip(
                              '${t.projetoIcone ?? '📁'} ${t.projetoTitulo}',
                              _accentColor,
                            ),
                          if (prazo != null)
                            _chip(
                              _relativeDate(prazo),
                              t.atrasada ? _red : kAlnTextSec,
                            ),
                          _chip('+${t.xpTarefa} XP', const Color(0xFFF5B942)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: isDark ? Colors.white30 : Colors.black26,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    bool isDark,
    ProjetoRef? agendaProject,
    List<TarefaVital> allTasks,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12,
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.task_alt_rounded,
            size: 48,
            color: _accentColor.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            'Nenhuma tarefa vinculada ao ${widget.productName} neste filtro',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Crie uma tarefa acima ou vincule uma tarefa existente do Triforce.',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white54 : Colors.black54,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _openLinkTaskSheet(allTasks, agendaProject),
            icon: const Icon(Icons.link_rounded, size: 16),
            label: const Text('Vincular tarefa do Triforce'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _accentColor,
              side: BorderSide(color: _accentColor),
            ),
          ),
        ],
      ),
    );
  }
}

