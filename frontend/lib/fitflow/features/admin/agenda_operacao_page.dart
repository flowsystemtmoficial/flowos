import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';

/// Modelo de Aluno Experimental Agendado
class _TrialAttendee {
  final String name;
  final String phone;
  final String status; // confirmed, pending, completed
  final String origin;

  const _TrialAttendee({
    required this.name,
    required this.phone,
    required this.status,
    required this.origin,
  });
}

/// Modelo de Sessão / Horário de Treino na Agenda
class _ScheduleSession {
  final String id;
  final String timeStart;
  final String timeEnd;
  final String modality;
  final String instructor;
  final String room; // Tatame 1, Tatame 2, Sala Funcional
  final int enrolledCount;
  final int maxCapacity;
  final Color accentColor;
  final List<_TrialAttendee> trialAttendees;
  final bool isLiveNow;

  _ScheduleSession({
    required this.id,
    required this.timeStart,
    required this.timeEnd,
    required this.modality,
    required this.instructor,
    required this.room,
    required this.enrolledCount,
    required this.maxCapacity,
    required this.accentColor,
    this.trialAttendees = const [],
    this.isLiveNow = false,
  });
}

class AgendaOperacaoPage extends ConsumerStatefulWidget {
  const AgendaOperacaoPage({super.key});

  @override
  ConsumerState<AgendaOperacaoPage> createState() => _AgendaOperacaoPageState();
}

class _AgendaOperacaoPageState extends ConsumerState<AgendaOperacaoPage> {
  DateTime _selectedDate = DateTime.now();
  int _viewMode = 0; // 0 = Linha do Tempo (Dia), 1 = Grade Semanal
  String _selectedFilter = 'all'; // all, trials_only, tatame1, tatame2
  String _selectedModality = 'Todas';

  late List<_ScheduleSession> _sessions;

  @override
  void initState() {
    super.initState();
    _initSessions();
    _loadBackendSchedule();
  }

  void _initSessions() {
    _sessions = [
      _ScheduleSession(
        id: 's1',
        timeStart: '07:00',
        timeEnd: '08:00',
        modality: 'Jiu-Jitsu Iniciante / Básico',
        instructor: 'Prof. Lucas Vieira (Faixa Preta)',
        room: 'Tatame 01 - Principal',
        enrolledCount: 18,
        maxCapacity: 25,
        accentColor: const Color(0xFF3B82F6),
        trialAttendees: [
          const _TrialAttendee(
            name: 'Camila Santos',
            phone: '(11) 97777-3344',
            status: 'confirmed',
            origin: 'WhatsApp',
          ),
        ],
      ),
      _ScheduleSession(
        id: 's2',
        timeStart: '12:00',
        timeEnd: '13:00',
        modality: 'Muay Thai Intermediário',
        instructor: 'Prof. André Silva',
        room: 'Tatame 02 - Strike',
        enrolledCount: 14,
        maxCapacity: 20,
        accentColor: const Color(0xFFEF4444),
      ),
      _ScheduleSession(
        id: 's3',
        timeStart: '18:00',
        timeEnd: '19:00',
        modality: 'Boxe Tradicional & Condicionamento',
        instructor: 'Prof. Marcos Rocha',
        room: 'Tatame 02 - Strike',
        enrolledCount: 16,
        maxCapacity: 20,
        accentColor: const Color(0xFFF59E0B),
        trialAttendees: [
          const _TrialAttendee(
            name: 'Felipe Alcantara',
            phone: '(11) 95555-6677',
            status: 'confirmed',
            origin: 'Instagram',
          ),
        ],
      ),
      _ScheduleSession(
        id: 's4',
        timeStart: '19:15',
        timeEnd: '20:30',
        modality: 'Jiu-Jitsu Adulto (Todos os Níveis)',
        instructor: 'Mestre Carlos Gracie Jr.',
        room: 'Tatame 01 - Principal',
        enrolledCount: 24,
        maxCapacity: 28,
        accentColor: const Color(0xFF8B5CF6),
        isLiveNow: true,
        trialAttendees: [
          const _TrialAttendee(
            name: 'Roberto Tuji',
            phone: '(11) 98765-4321',
            status: 'confirmed',
            origin: 'WhatsApp',
          ),
          const _TrialAttendee(
            name: 'Giovani John',
            phone: '(11) 99988-7766',
            status: 'confirmed',
            origin: 'Instagram',
          ),
        ],
      ),
      _ScheduleSession(
        id: 's5',
        timeStart: '20:30',
        timeEnd: '21:30',
        modality: 'No-Gi / Submission Grappling',
        instructor: 'Prof. Lucas Vieira',
        room: 'Tatame 01 - Principal',
        enrolledCount: 12,
        maxCapacity: 20,
        accentColor: const Color(0xFF10B981),
      ),
    ];
  }

  Future<void> _loadBackendSchedule() async {
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) return;
      final client = auth.authService.client;

      // Busca dados de turmas reais se existirem
      final classesData = await client.query('classes:listByCT', {'token': token});
      if (classesData is List && classesData.isNotEmpty && mounted) {
        final List<_ScheduleSession> loaded = [];
        for (var i = 0; i < classesData.length; i++) {
          final c = Map<String, dynamic>.from(classesData[i]);
          final name = (c['name'] ?? 'Turma $i').toString();
          final start = (c['startTime'] ?? '19:00').toString();
          final end = (c['endTime'] ?? '20:00').toString();
          final instructor = (c['instructorName'] ?? 'Instrutor').toString();
          final capacity = (c['maxCapacity'] as num?)?.toInt() ?? 25;

          loaded.add(_ScheduleSession(
            id: (c['_id'] ?? c['id'] ?? 'c_$i').toString(),
            timeStart: start,
            timeEnd: end,
            modality: name,
            instructor: instructor,
            room: 'Tatame Principal',
            enrolledCount: (c['enrolledCount'] as num?)?.toInt() ?? 12,
            maxCapacity: capacity,
            accentColor: Colors.primaries[i % Colors.primaries.length],
          ));
        }

        if (loaded.isNotEmpty) {
          setState(() {
            _sessions = loaded;
          });
        }
      }
    } catch (_) {}
  }

  void _changeDate(int days) {
    setState(() {
      _selectedDate = _selectedDate.add(Duration(days: days));
    });
  }

  void _openScheduleModal() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String selectedModality = 'Jiu-Jitsu Adulto (19:15)';
    String scheduleType = 'trial'; // trial (experimental) ou regular

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF101217),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              20,
              24,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.alarm_add_rounded, color: Color(0xFFF59E0B), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Agendar Aula ou Experimental',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Reserve horário para um aluno ou lead',
                            style: GoogleFonts.inter(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Tipo de Agendamento
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => scheduleType = 'trial'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: scheduleType == 'trial'
                                  ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                                  : const Color(0xFF161822),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: scheduleType == 'trial'
                                    ? const Color(0xFFF59E0B)
                                    : Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 16,
                                  color: scheduleType == 'trial' ? const Color(0xFFF59E0B) : Colors.white54,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Aula Experimental 🥋',
                                  style: GoogleFonts.inter(
                                    color: scheduleType == 'trial' ? Colors.white : Colors.white54,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => scheduleType = 'regular'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: scheduleType == 'regular'
                                  ? const Color(0xFF3B82F6).withValues(alpha: 0.15)
                                  : const Color(0xFF161822),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: scheduleType == 'regular'
                                    ? const Color(0xFF3B82F6)
                                    : Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                  color: scheduleType == 'regular' ? const Color(0xFF3B82F6) : Colors.white54,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Aluno Matriculado',
                                  style: GoogleFonts.inter(
                                    color: scheduleType == 'regular' ? Colors.white : Colors.white54,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  _buildInputLabel('Nome do Aluno / Lead'),
                  _buildTextField(nameCtrl, 'Ex: Lucas Alcantara'),
                  const SizedBox(height: 14),

                  _buildInputLabel('WhatsApp / Telefone'),
                  _buildTextField(phoneCtrl, 'Ex: (11) 98765-4321', keyboardType: TextInputType.phone),
                  const SizedBox(height: 14),

                  _buildInputLabel('Turma e Horário'),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF161822),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedModality,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF161822),
                        style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                        items: _sessions
                            .map((s) => DropdownMenuItem(
                                  value: '${s.modality} (${s.timeStart})',
                                  child: Text('${s.timeStart} - ${s.modality}'),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setModalState(() => selectedModality = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  TouchScaleEffect(
                    onTap: () {
                      if (nameCtrl.text.trim().isEmpty) return;
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            scheduleType == 'trial'
                                ? 'Aula experimental agendada! Lembrete enviado ao WhatsApp.'
                                : 'Presença agendada na turma com sucesso!',
                          ),
                          backgroundColor: const Color(0xFF22C55E),
                        ),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: scheduleType == 'trial'
                              ? [const Color(0xFFF59E0B), const Color(0xFFD97706)]
                              : [const Color(0xFF3B82F6), const Color(0xFF2563EB)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Center(
                        child: Text(
                          'Confirmar Agendamento',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInputLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: Colors.white70,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String hint, {TextInputType? keyboardType}) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF161822),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 13),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredSessions = _sessions.where((s) {
      if (_selectedFilter == 'trials_only' && s.trialAttendees.isEmpty) {
        return false;
      }
      if (_selectedFilter == 'tatame1' && !s.room.contains('01')) {
        return false;
      }
      if (_selectedFilter == 'tatame2' && !s.room.contains('02')) {
        return false;
      }
      if (_selectedModality != 'Todas' && !s.modality.contains(_selectedModality)) {
        return false;
      }
      return true;
    }).toList();

    // Métricas da agenda do dia
    final totalSessions = _sessions.length;
    final totalTrialsToday = _sessions.fold<int>(0, (acc, s) => acc + s.trialAttendees.length);
    final totalStudentsToday = _sessions.fold<int>(0, (acc, s) => acc + s.enrolledCount);
    final totalCapacity = _sessions.fold<int>(0, (acc, s) => acc + s.maxCapacity);
    final occupancyPct = totalCapacity > 0 ? ((totalStudentsToday / totalCapacity) * 100).toStringAsFixed(0) : '0';

    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: Column(
          children: [
            // Top Bar
            _buildTopHeader(),

            // KPIs Estratégicos
            _buildKpisBar(
              totalSessions: totalSessions,
              totalTrialsToday: totalTrialsToday,
              totalStudentsToday: totalStudentsToday,
              occupancyPct: occupancyPct,
            ),

            // Barra de Navegação de Data & Filtros
            _buildDateAndFiltersBar(),

            // Conteúdo da Agenda
            Expanded(
              child: _viewMode == 0
                  ? _buildDailyTimeline(filteredSessions)
                  : _buildWeeklyView(),
            ),
          ],
        ),
      ),
    );
  }

  // --- TOP BAR ---
  Widget _buildTopHeader() {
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
              color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
              ),
            ),
            child: const Icon(
              CupertinoIcons.calendar,
              color: Color(0xFFF59E0B),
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
                      'Agenda Operacional',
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
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'GRADE & EXPERIMENTAIS',
                        style: GoogleFonts.inter(
                          color: const Color(0xFFFBBF24),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Horários de treinos, escala de tatames e alunos em aula experimental',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          // Seletor de Modo: Dia / Semana
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFF161822),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              children: [
                _buildModeBtn('Dia', 0, CupertinoIcons.clock_fill),
                _buildModeBtn('Semana', 1, CupertinoIcons.calendar_today),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Botão Agendar
          TouchScaleEffect(
            onTap: _openScheduleModal,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.add_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Agendar',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeBtn(String label, int index, IconData icon) {
    final isSelected = _viewMode == index;
    return GestureDetector(
      onTap: () => setState(() => _viewMode = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF59E0B).withValues(alpha: 0.25) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 13, color: isSelected ? const Color(0xFFFBBF24) : Colors.white54),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : Colors.white54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- KPIS NO TOPO ---
  Widget _buildKpisBar({
    required int totalSessions,
    required int totalTrialsToday,
    required int totalStudentsToday,
    required String occupancyPct,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0F14).withValues(alpha: 0.7),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.05),
          ),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildKpiCard(
              label: 'AULAS HOJE',
              value: '$totalSessions sessões',
              icon: CupertinoIcons.clock,
              color: const Color(0xFF3B82F6),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'AULAS EXPERIMENTAIS',
              value: '$totalTrialsToday agendadas',
              badgeText: 'Atenção Recepção!',
              icon: Icons.sports_martial_arts_rounded,
              color: const Color(0xFFF59E0B),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'CHECK-INS ESPERADOS',
              value: '$totalStudentsToday alunos',
              icon: Icons.people_alt_outlined,
              color: const Color(0xFF10B981),
            ),
            _buildKpiDivider(),
            _buildKpiCard(
              label: 'OCUPAÇÃO DOS TATAMES',
              value: '$occupancyPct% da lotação',
              icon: CupertinoIcons.chart_pie_fill,
              color: const Color(0xFF8B5CF6),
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

  // --- BARRA DE DATA E FILTROS RÁPIDOS ---
  Widget _buildDateAndFiltersBar() {
    final months = [
      'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
      'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'
    ];
    final dateStr = '${_selectedDate.day} de ${months[_selectedDate.month - 1]} de ${_selectedDate.year}';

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
          // Navegação de Data
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, color: Colors.white70),
                onPressed: () => _changeDate(-1),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              TouchScaleEffect(
                onTap: () {
                  setState(() => _selectedDate = DateTime.now());
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161822),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.today_rounded, size: 14, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 6),
                      Text(
                        dateStr,
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, color: Colors.white70),
                onPressed: () => _changeDate(1),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(width: 14),

          // Filtros Rápidos
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildQuickFilterBtn('Todas as Aulas', 'all'),
                  _buildQuickFilterBtn('Apenas Experimentais 🥋', 'trials_only', highlightColor: const Color(0xFFF59E0B)),
                  _buildQuickFilterBtn('Tatame 01 Principal', 'tatame1'),
                  _buildQuickFilterBtn('Tatame 02 Strike', 'tatame2'),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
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
                style: GoogleFonts.inter(color: Colors.white, fontSize: 11.5),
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

  Widget _buildQuickFilterBtn(String label, String key, {Color? highlightColor}) {
    final isSelected = _selectedFilter == key;
    final color = highlightColor ?? const Color(0xFFF59E0B);

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: TouchScaleEffect(
        onTap: () => setState(() => _selectedFilter = key),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.15) : const Color(0xFF161822),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? color : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              color: isSelected ? Colors.white : Colors.white60,
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  // --- TIMELINE DIÁRIA CRONOLÓGICA ---
  Widget _buildDailyTimeline(List<_ScheduleSession> sessions) {
    if (sessions.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy_rounded, size: 48, color: Colors.white.withValues(alpha: 0.2)),
            const SizedBox(height: 12),
            Text(
              'Nenhum treino agendado neste filtro.',
              style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      physics: const BouncingScrollPhysics(),
      itemCount: sessions.length,
      itemBuilder: (context, index) {
        final session = sessions[index];
        return _buildSessionTimelineCard(session);
      },
    );
  }

  Widget _buildSessionTimelineCard(_ScheduleSession session) {
    final hasTrials = session.trialAttendees.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF101217).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: session.isLiveNow
              ? const Color(0xFF22C55E).withValues(alpha: 0.5)
              : hasTrials
                  ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
                  : Colors.white.withValues(alpha: 0.07),
          width: session.isLiveNow || hasTrials ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Linha Principal da Turma
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Coluna do Horário
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: session.accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: session.accentColor.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        session.timeStart,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        session.timeEnd,
                        style: GoogleFonts.inter(
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),

                // Detalhes da Turma
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (session.isLiveNow) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF22C55E).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF22C55E),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'AO VIVO AGORA',
                                    style: GoogleFonts.inter(
                                      color: const Color(0xFF22C55E),
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          Flexible(
                            child: Text(
                              session.modality,
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.person_pin, size: 14, color: Colors.white.withValues(alpha: 0.5)),
                          const SizedBox(width: 5),
                          Text(
                            session.instructor,
                            style: GoogleFonts.inter(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(Icons.location_on_outlined, size: 14, color: Colors.white.withValues(alpha: 0.5)),
                          const SizedBox(width: 4),
                          Text(
                            session.room,
                            style: GoogleFonts.inter(
                              color: Colors.white60,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Barra de Ocupação da Turma
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: session.enrolledCount / session.maxCapacity,
                                minHeight: 6,
                                backgroundColor: Colors.white.withValues(alpha: 0.08),
                                valueColor: AlwaysStoppedAnimation<Color>(session.accentColor),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${session.enrolledCount}/${session.maxCapacity} vagas',
                            style: GoogleFonts.inter(
                              color: Colors.white60,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Botão de Check-in Rápido
                TouchScaleEffect(
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Lista de presença da turma de ${session.modality} aberta.')),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.checklist_rtl_rounded, color: Colors.white70, size: 18),
                        const SizedBox(height: 2),
                        Text(
                          'Presença',
                          style: GoogleFonts.inter(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Seção Especial: Alunos em Aula Experimental Nesta Turma
          if (hasTrials) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.08),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                border: Border(
                  top: BorderSide(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 15, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 6),
                      Text(
                        '${session.trialAttendees.length} AULA(S) EXPERIMENTAL(IS) AGENDADA(S)',
                        style: GoogleFonts.inter(
                          color: const Color(0xFFF59E0B),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Atenção ao fechamento de matrícula!',
                        style: GoogleFonts.inter(
                          color: Colors.white38,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: session.trialAttendees.map((att) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF161822),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 10,
                              backgroundColor: const Color(0xFFF59E0B),
                              child: Text(
                                att.name[0],
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              att.name,
                              style: GoogleFonts.inter(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 6),
                            TouchScaleEffect(
                              onTap: () {
                                context.go('/admin/painel/operacao/atendimento');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF22C55E).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.chat, size: 10, color: Color(0xFF22C55E)),
                                    SizedBox(width: 4),
                                    Text(
                                      'WhatsApp',
                                      style: TextStyle(color: Color(0xFF22C55E), fontSize: 9.5, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- VISÃO GRADE SEMANAL ---
  Widget _buildWeeklyView() {
    final days = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado'];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Grade Semanal de Horários',
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Distribuição das modalidades nos tatames ao longo da semana',
            style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 16),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: days.map((day) {
                return Container(
                  width: 200,
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF101217),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF161822),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          day,
                          style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ..._sessions.take(3).map((s) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: s.accentColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: s.accentColor.withValues(alpha: 0.3)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.timeStart,
                                  style: GoogleFonts.outfit(color: s.accentColor, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  s.modality,
                                  style: GoogleFonts.inter(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          )),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
