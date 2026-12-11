import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'pipeline_provider.dart';
import 'pipeline_lead_details_dialog.dart';

class PipelinePage extends ConsumerStatefulWidget {
  const PipelinePage({super.key});

  @override
  ConsumerState<PipelinePage> createState() => _PipelinePageState();
}

class _PipelinePageState extends ConsumerState<PipelinePage> {
  String _selectedModality = 'Todas';
  String _searchQuery = '';
  int _viewIndex = 0; // 0 = Kanban, 1 = Métricas Estratégicas

  final List<PipelineStage> _stages = kPipelineStages;

  @override
  void initState() {
    super.initState();
    // Inicia o carregamento e sincronização com backend via Riverpod
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(pipelineLeadsProvider.notifier).loadLeads();
    });
  }

  void _moveLeadStage(String leadId, String newStageId) {
    ref.read(pipelineLeadsProvider.notifier).moveLeadStage(leadId, newStageId);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Lead movido com sucesso!'),
        duration: Duration(seconds: 1),
        backgroundColor: Color(0xFF16161C),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final isDesktop = screenWidth >= 900;

    // Leads reativos do provider
    final leads = ref.watch(pipelineLeadsProvider);

    // Filtros de leads
    final filteredLeads = leads.where((l) {
      if (_selectedModality != 'Todas' && !l.modality.contains(_selectedModality)) {
        return false;
      }
      if (_searchQuery.isNotEmpty &&
          !l.name.toLowerCase().contains(_searchQuery.toLowerCase()) &&
          !l.phone.contains(_searchQuery)) {
        return false;
      }
      return true;
    }).toList();

    // Métricas calculadas em tempo real
    final totalLeads = filteredLeads.length;
    final wonLeads = filteredLeads.where((l) => l.stageId == 'won').length;
    final conversionRate = totalLeads > 0 ? ((wonLeads / totalLeads) * 100).toStringAsFixed(1) : '0.0';
    final totalPipelineValue = filteredLeads
        .where((l) => l.stageId != 'lost')
        .fold<double>(0.0, (acc, l) => acc + l.estimatedValue);
    final trialsCount = filteredLeads.where((l) => l.stageId == 'trial').length;

    return Scaffold(
      backgroundColor: const Color(0xFF070709), // Fundo escuro padrão
      body: AnimatedBackground(
        child: Column(
          children: [
            // Top Bar com Header e Navegação (sem botão de adicionar lead manual)
            _buildTopHeader(isDesktop),

            // Barra de Filtros e Busca (sempre visível para filtrar leads ou métricas)
            _buildFiltersBar(),

            // Conteúdo principal
            // REGRA: KPIs em cima do Kanban NÃO aparecem quando _viewIndex == 0.
            // Os KPIs aparecem exclusivamente na aba de métricas (_viewIndex == 1).
            Expanded(
              child: _viewIndex == 0
                  ? _buildKanbanBoard(filteredLeads)
                  : _buildAnalyticsWithKpis(
                      filteredLeads: filteredLeads,
                      wonLeads: wonLeads,
                      totalPipelineValue: totalPipelineValue,
                      totalLeads: totalLeads,
                      conversionRate: conversionRate,
                      trialsCount: trialsCount,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // --- HEADER PRINCIPAL ---
  Widget _buildTopHeader(bool isDesktop) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101217).withValues(alpha: 0.95),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Row(
        children: [
          TouchScaleEffect(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/admin/painel/operacao');
              }
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF16161C),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF3B82F6).withValues(alpha: 0.3),
              ),
            ),
            child: const Icon(
              CupertinoIcons.rectangle_split_3x1,
              color: Color(0xFF3B82F6),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'Pipeline de Matrículas',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'FUNIL COMERCIAL',
                        style: GoogleFonts.inter(
                          color: const Color(0xFF60A5FA),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Dê dois cliques em qualquer card para ver o histórico e ficha do lead',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          // Seletor de Modo: Kanban / Análise
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFF161822),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                _buildViewToggleBtn(
                  icon: CupertinoIcons.square_grid_2x2,
                  label: 'Kanban',
                  isSelected: _viewIndex == 0,
                  onTap: () => setState(() => _viewIndex = 0),
                ),
                _buildViewToggleBtn(
                  icon: CupertinoIcons.chart_bar_alt_fill,
                  label: 'Métricas',
                  isSelected: _viewIndex == 1,
                  onTap: () => setState(() => _viewIndex = 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewToggleBtn({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF3B82F6) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : Colors.white60,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                color: isSelected ? Colors.white : Colors.white60,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- BARRA DE MÉTRICAS ESTRATÉGICAS (KPIS) ---
  Widget _buildKpisBar({
    required int totalLeads,
    required String conversionRate,
    required double totalPipelineValue,
    required int trialsCount,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101217).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildKpiCard(
              label: 'TOTAL NO FUNIL',
              value: '$totalLeads leads',
              icon: Icons.people_alt_outlined,
              color: const Color(0xFF06B6D4),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'TAXA DE CONVERSÃO',
              value: '$conversionRate%',
              badgeText: '+3.4% m/m',
              icon: CupertinoIcons.flame_fill,
              color: const Color(0xFF10B981),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'MRR EM NEGOCIAÇÃO',
              value: 'R\$ ${totalPipelineValue.toStringAsFixed(0)}/mês',
              icon: CupertinoIcons.money_dollar_circle_fill,
              color: const Color(0xFF8B5CF6),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'AULAS EXPERIMENTAIS',
              value: '$trialsCount agendadas',
              badgeText: 'Alta prioridade',
              icon: Icons.sports_martial_arts_rounded,
              color: const Color(0xFFF59E0B),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    String? badgeText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              Row(
                children: [
                  Text(
                    value,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (badgeText != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeText,
                        style: GoogleFonts.inter(
                          color: color,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKpiDivider() {
    return Container(
      height: 28,
      width: 1,
      color: Colors.white.withValues(alpha: 0.08),
    );
  }

  // --- BARRA DE FILTROS E BUSCA ---
  Widget _buildFiltersBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1117),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.05),
          ),
        ),
      ),
      child: Row(
        children: [
          // Campo de busca
          Expanded(
            child: Container(
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF161822),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Icon(Icons.search, size: 16, color: Colors.white.withValues(alpha: 0.4)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
                      decoration: InputDecoration(
                        hintText: 'Filtrar por nome ou WhatsApp...',
                        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Seletor de Modalidade
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF161822),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedModality,
                dropdownColor: const Color(0xFF161822),
                style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
                icon: const Icon(Icons.arrow_drop_down, color: Colors.white54, size: 18),
                items: ['Todas', 'Jiu-Jitsu', 'Muay Thai', 'Boxe']
                    .map((m) => DropdownMenuItem(value: m, child: Text('Modalidade: $m')))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedModality = val);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- KANBAN BOARD DRAG & DROP RESILIENTE ---
  Widget _buildKanbanBoard(List<PipelineLead> leads) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            // Regra AGENTS.md Seção 5: crossAxisAlignment stretch na Row que agrupa colunas com scroll interno
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _stages.map((stage) {
              final stageLeads = leads.where((l) => l.stageId == stage.id).toList();
              final stageTotalValue = stageLeads.fold<double>(0.0, (acc, l) => acc + l.estimatedValue);

              return _buildKanbanColumn(stage, stageLeads, stageTotalValue);
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildKanbanColumn(
    PipelineStage stage,
    List<PipelineLead> stageLeads,
    double totalValue,
  ) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != stage.id,
      onAcceptWithDetails: (details) {
        _moveLeadStage(details.data, stage.id);
      },
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;

        return Container(
          width: 310,
          margin: const EdgeInsets.only(right: 14),
          decoration: BoxDecoration(
            color: isHovered
                ? stage.color.withValues(alpha: 0.08)
                : const Color(0xFF101217).withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isHovered
                  ? stage.color
                  : Colors.white.withValues(alpha: 0.07),
              width: isHovered ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              // Cabeçalho da Coluna
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF141720),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                  border: Border(
                    bottom: BorderSide(
                      color: stage.color.withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(stage.icon, color: stage.color, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            stage.title,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: stage.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${stageLeads.length}',
                            style: GoogleFonts.inter(
                              color: stage.color,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          stage.subtitle,
                          style: GoogleFonts.inter(
                            color: Colors.white38,
                            fontSize: 10,
                          ),
                        ),
                        Text(
                          'R\$ ${totalValue.toStringAsFixed(0)}/m',
                          style: GoogleFonts.inter(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Lista Rolável de Cards de Leads
              Expanded(
                child: stageLeads.isEmpty
                    ? Center(
                        child: Text(
                          'Arraste um lead para cá',
                          style: GoogleFonts.inter(
                            color: Colors.white24,
                            fontSize: 11.5,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(10),
                        physics: const BouncingScrollPhysics(),
                        itemCount: stageLeads.length,
                        itemBuilder: (context, index) {
                          final lead = stageLeads[index];
                          return _buildLeadCard(lead, stage);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLeadCard(PipelineLead lead, PipelineStage stage) {
    // Card Base acionado com duplo clique para abrir detalhes completos
    Widget cardContent({bool isDragging = false}) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: () => showPipelineLeadDetails(context, ref, lead),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF161822),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDragging
                  ? stage.color
                  : Colors.white.withValues(alpha: 0.08),
              width: isDragging ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDragging ? 0.35 : 0.15),
                blurRadius: isDragging ? 12 : 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Linha do Topo: Nome, Origem e Ações
              Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: stage.color.withValues(alpha: 0.2),
                    child: Text(
                      lead.name.isNotEmpty ? lead.name[0].toUpperCase() : 'L',
                      style: GoogleFonts.inter(
                        color: stage.color,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      lead.name,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      lead.origin,
                      style: GoogleFonts.inter(
                        color: Colors.white60,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Modalidade e Valor
              Row(
                children: [
                  const Icon(Icons.sports_martial_arts_outlined, size: 13, color: Colors.white54),
                  const SizedBox(width: 4),
                  Text(
                    lead.modality,
                    style: GoogleFonts.inter(
                      color: Colors.white70,
                      fontSize: 11,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'R\$ ${lead.estimatedValue.toStringAsFixed(0)}/mês',
                    style: GoogleFonts.inter(
                      color: const Color(0xFF22C55E),
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),

              if (lead.trialDate != null && lead.trialDate!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.alarm_on_rounded, size: 12, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 5),
                      Text(
                        'Experimental: ${lead.trialDate}',
                        style: GoogleFonts.inter(
                          color: const Color(0xFFF59E0B),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (lead.notes != null && lead.notes!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  lead.notes!,
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 10.5,
                    height: 1.25,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],

              const SizedBox(height: 8),

              // Ações Rápidas no Card
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Atalho para abrir os detalhes completos (ou dar duplo clique)
                  TouchScaleEffect(
                    onTap: () => showPipelineLeadDetails(context, ref, lead),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 12, color: Color(0xFF60A5FA)),
                          const SizedBox(width: 4),
                          Text(
                            'Ficha / 2 Cliques',
                            style: GoogleFonts.inter(
                              color: const Color(0xFF60A5FA),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Menu de Mover Rápido
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_horiz_rounded, size: 16, color: Colors.white38),
                    color: const Color(0xFF161822),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    onSelected: (targetStageId) {
                      _moveLeadStage(lead.id, targetStageId);
                    },
                    itemBuilder: (ctx) => _stages
                        .where((s) => s.id != lead.stageId)
                        .map((s) => PopupMenuItem(
                              value: s.id,
                              child: Row(
                                children: [
                                  Icon(s.icon, size: 14, color: s.color),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Mover para ${s.title}',
                                    style: GoogleFonts.inter(color: Colors.white, fontSize: 11),
                                  ),
                                ],
                              ),
                            ))
                        .toList(),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    // Regra AGENTS.md Seção 5: Draggable no Desktop/Web com Material feedback
    if (kIsWeb) {
      return Draggable<String>(
        data: lead.id,
        feedback: SizedBox(
          width: 290,
          child: Material(
            color: Colors.transparent,
            child: cardContent(isDragging: true),
          ),
        ),
        childWhenDragging: Opacity(
          opacity: 0.3,
          child: cardContent(),
        ),
        child: cardContent(),
      );
    }

    return LongPressDraggable<String>(
      data: lead.id,
      delay: const Duration(milliseconds: 150),
      feedback: SizedBox(
        width: 290,
        child: Material(
          color: Colors.transparent,
          child: cardContent(isDragging: true),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: cardContent(),
      ),
      child: cardContent(),
    );
  }

  // --- ABA DE ANÁLISE DE CONVERSÃO DO FUNIL COM KPIS NO TOPO ---
  Widget _buildAnalyticsWithKpis({
    required List<PipelineLead> filteredLeads,
    required int wonLeads,
    required double totalPipelineValue,
    required int totalLeads,
    required String conversionRate,
    required int trialsCount,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Barra de Métricas Estratégicas (KPIs) exibida EXCLUSIVAMENTE nesta aba
          _buildKpisBar(
            totalLeads: totalLeads,
            conversionRate: conversionRate,
            totalPipelineValue: totalPipelineValue,
            trialsCount: trialsCount,
          ),
          const SizedBox(height: 24),

          Text(
            'Diagnóstico Estratégico do Funil',
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Visualize onde os potenciais alunos estão parando e aumente suas matrículas',
            style: GoogleFonts.inter(
              color: Colors.white54,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 20),

          // Barras de Conversão Etapa por Etapa
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF101217),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              children: _stages.map((stage) {
                final count = filteredLeads.where((l) => l.stageId == stage.id).length;
                final pct = filteredLeads.isNotEmpty ? (count / filteredLeads.length) : 0.0;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(stage.icon, size: 14, color: stage.color),
                              const SizedBox(width: 8),
                              Text(
                                stage.title,
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '$count leads (${(pct * 100).toStringAsFixed(1)}%)',
                            style: GoogleFonts.inter(
                              color: stage.color,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: pct,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          valueColor: AlwaysStoppedAnimation<Color>(stage.color),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),

          // Dicas Estratégicas para o Gestor da Academia
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF8B5CF6).withValues(alpha: 0.12),
                  const Color(0xFF3B82F6).withValues(alpha: 0.08),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(CupertinoIcons.lightbulb_fill, color: Color(0xFFFBBF24), size: 24),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dica de Alta Conversão para sua Academia',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Leads que realizam aula experimental têm 78% mais chances de fechar a matrícula. Envie lembretes automáticos via WhatsApp 2 horas antes do treino marcado para garantir o comparecimento!',
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
