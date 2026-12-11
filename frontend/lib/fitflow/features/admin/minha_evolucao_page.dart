import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';

// ────────────────────────────────────────────────────────────────────
// Modelos de Dados da Evolução
// ────────────────────────────────────────────────────────────────────

class _Milestone {
  final String id;
  final String title;
  final String description;
  final DateTime date;
  final IconData icon;
  final Color color;
  final String category; // 'financial', 'students', 'infrastructure', 'tech'

  _Milestone({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.icon,
    required this.color,
    required this.category,
  });
}

class _Achievement {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final bool isUnlocked;
  final String? unlockedDate;
  final int points;

  _Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.isUnlocked,
    this.unlockedDate,
    required this.points,
  });
}

class _OkrGoal {
  final String title;
  final String currentVal;
  final String targetVal;
  final double progress; // 0.0 a 1.0
  final Color color;
  final String deadline;
  final String mentorTip;

  _OkrGoal({
    required this.title,
    required this.currentVal,
    required this.targetVal,
    required this.progress,
    required this.color,
    required this.deadline,
    required this.mentorTip,
  });
}

// ────────────────────────────────────────────────────────────────────
// Tela Minha Evolução
// ────────────────────────────────────────────────────────────────────

class MinhaEvolucaoPage extends ConsumerStatefulWidget {
  const MinhaEvolucaoPage({super.key});

  @override
  ConsumerState<MinhaEvolucaoPage> createState() => _MinhaEvolucaoPageState();
}

class _MinhaEvolucaoPageState extends ConsumerState<MinhaEvolucaoPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Estado dos marcos históricos
  late List<_Milestone> _milestones;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _initDefaultData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _initDefaultData() {
    final now = DateTime.now();

    _milestones = [
      _Milestone(
        id: 'm1',
        title: 'Fundação & Primeiros 50 Alunos',
        description: 'Inauguração oficial da academia e validação da primeira grade de horários.',
        date: now.subtract(const Duration(days: 365)),
        icon: CupertinoIcons.flag_fill,
        color: const Color(0xFF10B981),
        category: 'students',
      ),
      _Milestone(
        id: 'm2',
        title: 'Virada para Recorrência no Cartão (RaaS)',
        description: 'Fim dos boletos manuais. 80% dos novos contratos migrados para débito automático no cartão.',
        date: now.subtract(const Duration(days: 260)),
        icon: CupertinoIcons.creditcard_fill,
        color: const Color(0xFF8B5CF6),
        category: 'financial',
      ),
      _Milestone(
        id: 'm3',
        title: 'Marca de 150 Alunos Ativos',
        description: 'Superação do ponto de equilíbrio (Break-even). Academia atingiu lucratividade líquida de 24%.',
        date: now.subtract(const Duration(days: 180)),
        icon: CupertinoIcons.person_3_fill,
        color: const Color(0xFF06B6D4),
        category: 'students',
      ),
      _Milestone(
        id: 'm4',
        title: 'Ativação do Motor IA & Automação WhatsApp',
        description: 'Implementação de régua de mensagens para redução de faltas e lembretes de cobrança automáticos.',
        date: now.subtract(const Duration(days: 90)),
        icon: CupertinoIcons.sparkles,
        color: const Color(0xFFF59E0B),
        category: 'tech',
      ),
      _Milestone(
        id: 'm5',
        title: 'Recorde Histórico: 280 Alunos & Churn < 3.8%',
        description: 'Menor taxa de evasão de toda a história do negócio após adoção da mentoria executiva.',
        date: now.subtract(const Duration(days: 20)),
        icon: CupertinoIcons.star_fill,
        color: const Color(0xFFEC4899),
        category: 'financial',
      ),
    ];
  }

  void _showAddMilestoneDialog() {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    String category = 'students';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF111726),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(CupertinoIcons.flag_fill, color: Color(0xFF10B981), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Registrar Novo Marco',
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Celebre e documente as grandes conquistas do seu negócio:',
                        style: GoogleFonts.inter(color: Colors.white60, fontSize: 12),
                      ),
                      const SizedBox(height: 16),

                      // Título
                      Text('Título da Conquista', style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: titleController,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Ex: Reforma da Sala de Spinning, 300 Alunos...',
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Descrição
                      Text('Detalhes & Impacto', style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: descController,
                        maxLines: 3,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'O que mudou na academia? Qual foi o impacto no faturamento ou na equipe?',
                          hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Categoria
                      Text('Categoria', style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          _buildChoiceChip('Alunos', 'students', category, (val) => setDialogState(() => category = val)),
                          _buildChoiceChip('Financeiro', 'financial', category, (val) => setDialogState(() => category = val)),
                          _buildChoiceChip('Estrutura', 'infrastructure', category, (val) => setDialogState(() => category = val)),
                          _buildChoiceChip('Tecnologia / IA', 'tech', category, (val) => setDialogState(() => category = val)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white38)),
                ),
                TouchScaleEffect(
                  onTap: () {
                    if (titleController.text.trim().isEmpty) return;

                    final newM = _Milestone(
                      id: 'm_${DateTime.now().millisecondsSinceEpoch}',
                      title: titleController.text.trim(),
                      description: descController.text.trim().isEmpty ? 'Conquista registrada na trajetória FitFlow.' : descController.text.trim(),
                      date: DateTime.now(),
                      icon: category == 'financial'
                          ? CupertinoIcons.creditcard_fill
                          : category == 'infrastructure'
                              ? CupertinoIcons.building_2_fill
                              : category == 'tech'
                                  ? CupertinoIcons.sparkles
                                  : CupertinoIcons.person_3_fill,
                      color: category == 'financial'
                          ? const Color(0xFF8B5CF6)
                          : category == 'infrastructure'
                              ? const Color(0xFF3B82F6)
                              : category == 'tech'
                                  ? const Color(0xFFF59E0B)
                                  : const Color(0xFF10B981),
                      category: category,
                    );

                    setState(() {
                      _milestones.insert(0, newM);
                    });

                    Navigator.pop(ctx);

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF10B981),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        content: const Text('Novo marco histórico registrado com sucesso!', style: TextStyle(color: Colors.white)),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('Registrar Vitória', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildChoiceChip(String label, String value, String current, Function(String) onSelect) {
    final isSelected = value == current;
    return ChoiceChip(
      label: Text(label, style: TextStyle(color: isSelected ? Colors.white : Colors.white70, fontSize: 11)),
      selected: isSelected,
      selectedColor: const Color(0xFF10B981),
      backgroundColor: Colors.white.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide.none),
      onSelected: (_) => onSelect(value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnimatedBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              _buildLevelBanner(),
              _buildTabBar(),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildOverviewTab(),
                    _buildMilestonesTab(),
                    _buildAchievementsTab(),
                    _buildOkrsTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Header Superior
  // ────────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0E131F).withValues(alpha: 0.85),
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
      ),
      child: Row(
        children: [
          TouchScaleEffect(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/admin/painel');
              }
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: const Icon(CupertinoIcons.arrow_left, color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 14),

          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF10B981), Color(0xFF3B82F6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 3)),
              ],
            ),
            child: const Icon(CupertinoIcons.graph_circle_fill, color: Colors.white, size: 22),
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
                      'Minha Evolução',
                      style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        'TRAJETÓRIA EMPRESARIAL',
                        style: GoogleFonts.plusJakartaSans(color: const Color(0xFF10B981), fontSize: 9, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Acompanhe o crescimento, maturidade e grandes conquistas da sua academia',
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Botão Registrar Novo Marco
          TouchScaleEffect(
            onTap: _showAddMilestoneDialog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 2)),
                ],
              ),
              child: Row(
                children: [
                  const Icon(CupertinoIcons.plus_circle_fill, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Novo Marco',
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Banner de Nível de Maturidade da Academia
  // ────────────────────────────────────────────────────────────────────
  Widget _buildLevelBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF10B981).withValues(alpha: 0.15),
            const Color(0xFF06B6D4).withValues(alpha: 0.08),
            const Color(0xFF111726),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Badge de Nível
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF06B6D4)]),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.4), blurRadius: 12, offset: const Offset(0, 4)),
                  ],
                ),
                child: Center(
                  child: Text(
                    'NV. 3',
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Título e Descrição do Nível
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Nível 3: Escala & Recorrência',
                          style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF34D399).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'FASE ATUAL',
                            style: GoogleFonts.plusJakartaSans(color: const Color(0xFF34D399), fontSize: 9, fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Operação estável com mais de 250 alunos. O próximo marco é Nível 4 (Alta Rentabilidade & Otimização de Horários).',
                      style: GoogleFonts.inter(color: Colors.white60, fontSize: 12),
                    ),
                  ],
                ),
              ),

              // XP
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '3.420 / 5.000 XP',
                    style: GoogleFonts.plusJakartaSans(color: const Color(0xFF10B981), fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  Text(
                    'Faltam 1.580 XP para Nv. 4',
                    style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Barra de Progresso do Nível
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: 3420 / 5000,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
            ),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Barra de Abas
  // ────────────────────────────────────────────────────────────────────
  Widget _buildTabBar() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0A0D14).withValues(alpha: 0.6),
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
      ),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        labelColor: const Color(0xFF10B981),
        unselectedLabelColor: Colors.white54,
        indicatorColor: const Color(0xFF10B981),
        indicatorWeight: 3,
        labelStyle: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w500),
        tabs: const [
          Tab(icon: Icon(CupertinoIcons.chart_pie_fill, size: 16), text: 'Panorama & Pilares'),
          Tab(icon: Icon(CupertinoIcons.flag_fill, size: 16), text: 'Linha do Tempo de Vitórias'),
          Tab(icon: Icon(CupertinoIcons.rosette, size: 16), text: 'Conquistas & Badges'),
          Tab(icon: Icon(Icons.track_changes, size: 16), text: 'Metas do Ciclo (OKRs)'),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Aba 1: Panorama & Pilares (Antes vs Agora)
  // ────────────────────────────────────────────────────────────────────
  Widget _buildOverviewTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      physics: const BouncingScrollPhysics(),
      children: [
        // Comparativo Antes vs Agora
        Text(
          'A Transformação da sua Academia (Início vs Atual)',
          style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),

        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          childAspectRatio: 2.2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          children: [
            _buildMetricEvolutionCard(
              title: 'Alunos Ativos',
              initialVal: '45 alunos',
              currentVal: '280 alunos',
              growth: '+522%',
              icon: CupertinoIcons.person_3_fill,
              color: const Color(0xFF10B981),
            ),
            _buildMetricEvolutionCard(
              title: 'Faturamento Mensal (MRR)',
              initialVal: 'R\$ 5.400 /mês',
              currentVal: 'R\$ 36.400 /mês',
              growth: '+574%',
              icon: CupertinoIcons.money_dollar_circle_fill,
              color: const Color(0xFF06B6D4),
            ),
            _buildMetricEvolutionCard(
              title: 'Permanência Média (LTV)',
              initialVal: '3,8 meses',
              currentVal: '8,4 meses',
              growth: '+121%',
              icon: CupertinoIcons.arrow_2_circlepath,
              color: const Color(0xFF8B5CF6),
            ),
            _buildMetricEvolutionCard(
              title: 'Ticket Médio por Aluno',
              initialVal: 'R\$ 119,00',
              currentVal: 'R\$ 149,90',
              growth: '+26%',
              icon: CupertinoIcons.creditcard_fill,
              color: const Color(0xFFF59E0B),
            ),
            _buildMetricEvolutionCard(
              title: 'Taxa de Churn (Evasão)',
              initialVal: '12,4% ao mês',
              currentVal: '3,8% ao mês',
              growth: '-69% (Melhoria)',
              icon: CupertinoIcons.graph_square_fill,
              color: const Color(0xFFEC4899),
            ),
            _buildMetricEvolutionCard(
              title: 'Frequência Semanal Média',
              initialVal: '2,1x / semana',
              currentVal: '3,6x / semana',
              growth: '+71%',
              icon: CupertinoIcons.flame_fill,
              color: const Color(0xFF10B981),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Card com Insight do Mentor IA
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF111726).withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(CupertinoIcons.sparkles, color: Color(0xFF10B981), size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Diagnóstico Executivo do Mentor IA',
                      style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sua taxa de permanência saltou para 8,4 meses graças à transição para a recorrência no cartão e às réguas automáticas de presença do WhatsApp. Para desbloquear o Nível 4, foque em monetizar os horários das 10h às 16h com planos Off-Peak e aulas corporativas.',
                      style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, height: 1.45),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        TouchScaleEffect(
                          onTap: () => context.go('/admin/painel/mentor'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(CupertinoIcons.chat_bubble_2_fill, size: 13, color: Color(0xFF10B981)),
                                const SizedBox(width: 6),
                                Text(
                                  'Conversar com Mentor sobre Nível 4',
                                  style: GoogleFonts.plusJakartaSans(color: const Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMetricEvolutionCard({
    required String title,
    required String initialVal,
    required String currentVal,
    required String growth,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111726).withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
              ),
              Icon(icon, color: color, size: 16),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No Início: $initialVal',
                    style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    currentVal,
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  growth,
                  style: GoogleFonts.plusJakartaSans(color: color, fontSize: 10, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Aba 2: Linha do Tempo de Vitórias (Milestones)
  // ────────────────────────────────────────────────────────────────────
  Widget _buildMilestonesTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      physics: const BouncingScrollPhysics(),
      itemCount: _milestones.length,
      itemBuilder: (context, index) {
        final m = _milestones[index];
        final isLast = index == _milestones.length - 1;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Linha e Ponto
              Column(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: m.color.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: m.color, width: 2),
                      boxShadow: [
                        BoxShadow(color: m.color.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Icon(m.icon, color: Colors.white, size: 16),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),

              // Conteúdo do Card
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111726).withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              m.title,
                              style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              DateFormat('dd/MM/yyyy').format(m.date),
                              style: GoogleFonts.inter(color: m.color, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          m.description,
                          style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Aba 3: Conquistas & Badges
  // ────────────────────────────────────────────────────────────────────
  Widget _buildAchievementsTab() {
    final achievements = [
      _Achievement(
        id: 'ach_1',
        title: 'Mestre da Recorrência',
        description: 'Mais de 75% dos alunos cadastrados em débito automático no cartão.',
        icon: CupertinoIcons.creditcard_fill,
        color: const Color(0xFF8B5CF6),
        isUnlocked: true,
        unlockedDate: '15/06/2026',
        points: 500,
      ),
      _Achievement(
        id: 'ach_2',
        title: 'Retenção Blindada',
        description: 'Taxa de churn mantida abaixo de 4% por 3 meses consecutivos.',
        icon: CupertinoIcons.shield_fill,
        color: const Color(0xFF10B981),
        isUnlocked: true,
        unlockedDate: '02/09/2026',
        points: 750,
      ),
      _Achievement(
        id: 'ach_3',
        title: 'Comunidade Fiel',
        description: 'Mais de 10.000 check-ins registrados pelos alunos no aplicativo.',
        icon: CupertinoIcons.person_3_fill,
        color: const Color(0xFF06B6D4),
        isUnlocked: true,
        unlockedDate: '28/09/2026',
        points: 600,
      ),
      _Achievement(
        id: 'ach_4',
        title: 'Automação Ativa',
        description: 'Mais de 500 mensagens de régua de WhatsApp enviadas automaticamente.',
        icon: CupertinoIcons.sparkles,
        color: const Color(0xFFF59E0B),
        isUnlocked: true,
        unlockedDate: '10/10/2026',
        points: 400,
      ),
      _Achievement(
        id: 'ach_5',
        title: 'Clube dos 500 Alunos',
        description: 'Atingir 500 alunos ativos com contrato vigente na academia.',
        icon: CupertinoIcons.star_fill,
        color: const Color(0xFFEC4899),
        isUnlocked: false,
        points: 1500,
      ),
      _Achievement(
        id: 'ach_6',
        title: 'Inadimplência Zero',
        description: 'Menos de 1% de atrasos nas cobranças ao final do mês de fechamento.',
        icon: CupertinoIcons.checkmark_seal_fill,
        color: const Color(0xFF3B82F6),
        isUnlocked: false,
        points: 1000,
      ),
    ];

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 2.3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: achievements.length,
      itemBuilder: (context, index) {
        final a = achievements[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: a.isUnlocked ? const Color(0xFF111726).withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: a.isUnlocked ? a.color.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.06),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: a.isUnlocked ? a.color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                  border: Border.all(color: a.isUnlocked ? a.color : Colors.white24),
                ),
                child: Icon(a.icon, color: a.isUnlocked ? a.color : Colors.white24, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            a.title,
                            style: GoogleFonts.plusJakartaSans(
                              color: a.isUnlocked ? Colors.white : Colors.white38,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: a.isUnlocked ? a.color.withValues(alpha: 0.2) : Colors.transparent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '+${a.points} XP',
                            style: GoogleFonts.inter(
                              color: a.isUnlocked ? a.color : Colors.white24,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      a.description,
                      style: GoogleFonts.inter(color: a.isUnlocked ? Colors.white60 : Colors.white24, fontSize: 11),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Aba 4: Metas do Ciclo (OKRs)
  // ────────────────────────────────────────────────────────────────────
  Widget _buildOkrsTab() {
    final goals = [
      _OkrGoal(
        title: 'Meta 1: Atingir 350 Alunos Ativos',
        currentVal: '280 alunos',
        targetVal: '350 alunos',
        progress: 280 / 350,
        color: const Color(0xFF10B981),
        deadline: '31 de Dezembro',
        mentorTip: 'Reative 25 ex-alunos usando a nova campanha de WhatsApp de volta aos treinos.',
      ),
      _OkrGoal(
        title: 'Meta 2: 90% da Base no Plano Recorrente (RaaS)',
        currentVal: '76%',
        targetVal: '90%',
        progress: 0.76 / 0.90,
        color: const Color(0xFF8B5CF6),
        deadline: '15 de Novembro',
        mentorTip: 'Ofereça isenção de matrícula exclusivamente para quem aderir à recorrência no cartão.',
      ),
      _OkrGoal(
        title: 'Meta 3: Ocupar 70% da Grade de Horários das 14h às 16h',
        currentVal: '42%',
        targetVal: '70%',
        progress: 0.42 / 0.70,
        color: const Color(0xFF06B6D4),
        deadline: '30 de Novembro',
        mentorTip: 'Crie o Plano Off-Peak com 20% de desconto para treino exclusivo na faixa da tarde.',
      ),
      _OkrGoal(
        title: 'Meta 4: Tempo Médio de Resposta no WhatsApp < 3 minutos',
        currentVal: '4,2 min',
        targetVal: '3,0 min',
        progress: 0.85,
        color: const Color(0xFFF59E0B),
        deadline: 'Em andamento',
        mentorTip: 'Ative o bot de triagem para qualificar o objetivo do aluno antes da consultora assumir.',
      ),
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      physics: const BouncingScrollPhysics(),
      itemCount: goals.length,
      separatorBuilder: (_, unused) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final g = goals[index];

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF111726).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    g.title,
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: g.color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Prazo: ${g.deadline}',
                      style: GoogleFonts.inter(color: g.color, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Atual: ${g.currentVal}', style: GoogleFonts.inter(color: Colors.white70, fontSize: 12)),
                  Text('Alvo: ${g.targetVal}', style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 6),

              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: g.progress.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  valueColor: AlwaysStoppedAnimation<Color>(g.color),
                ),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(CupertinoIcons.lightbulb_fill, color: g.color, size: 14),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Dica do Mentor: ${g.mentorTip}',
                        style: GoogleFonts.inter(color: Colors.white70, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
