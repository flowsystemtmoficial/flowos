import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';

// Pulso da Semana — ops pulse for a solo founder, not a SaaS analytics clone.
const Color _ink = Color(0xFF080B10);
const Color _slate = Color(0xFF141A22);
const Color _pulse = Color(0xFF2DD4BF);
const Color _ember = Color(0xFFFF7A59);
const Color _chalk = Color(0xFFE8EDF5);
const Color _mute = Color(0xFF7A8494);
const Color _gold = Color(0xFFF0C75E);

class FlowOSTasksWeekDashboardScreen extends ConsumerStatefulWidget {
  const FlowOSTasksWeekDashboardScreen({super.key});

  @override
  ConsumerState<FlowOSTasksWeekDashboardScreen> createState() =>
      _FlowOSTasksWeekDashboardScreenState();
}

class _FlowOSTasksWeekDashboardScreenState
    extends ConsumerState<FlowOSTasksWeekDashboardScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _tasks = [];
  bool _isLoading = true;
  String? _error;
  int _weekOffset = 0; // 0 = current week
  int? _selectedDayIndex; // 0..6 within week, null = all

  late final AnimationController _pulseCtrl;

  static final _products = [
    {'id': 'sites', 'name': 'FGA Sites', 'color': const Color(0xFF10B981)},
    {'id': 'open', 'name': 'OPEN', 'color': const Color(0xFFFF6B35)},
    {'id': 'fitflow', 'name': 'FitFlow', 'color': const Color(0xFF00F0FF)},
    {'id': 'guardian', 'name': 'Sentinela', 'color': const Color(0xFF00E5FF)},
    {'id': 'barberflow', 'name': 'Agenda OS', 'color': Colors.purpleAccent},
    {'id': 'grillflow', 'name': 'GrillFlow', 'color': Colors.orangeAccent},
    {'id': 'flowos', 'name': 'FGA', 'color': _pulse},
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fetch();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  DateTime _mondayOf(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  DateTimeRange get _weekRange {
    final monday = _mondayOf(DateTime.now()).add(Duration(days: 7 * _weekOffset));
    final sunday = monday.add(const Duration(days: 6));
    return DateTimeRange(start: monday, end: sunday);
  }

  List<DateTime> get _weekDays {
    final start = _weekRange.start;
    return List.generate(7, (i) => start.add(Duration(days: i)));
  }

  DateTime? _parseTs(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    if (raw is String && raw.trim().isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _inWeek(DateTime? d) {
    if (d == null) return false;
    final day = DateTime(d.year, d.month, d.day);
    final start = _weekRange.start;
    final end = _weekRange.end;
    return !day.isBefore(start) && !day.isAfter(end);
  }

  Future<void> _fetch() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:list', {});
      final permissions = getPermissions(ref.read(currentUserProvider)?.email);
      final raw = (result as List?) ?? [];
      final scoped = raw
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((t) {
            if (permissions.hasFullAdmin) return true;
            return permissions.allowedProductIds.contains(t['productId']);
          })
          .toList();
      if (!mounted) return;
      setState(() {
        _tasks = scoped;
        _isLoading = false;
      });
      final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduce) {
        _pulseCtrl.value = 1;
      } else {
        _pulseCtrl.forward(from: 0);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Map<String, dynamic>? _productMeta(String? id) {
    if (id == null) return null;
    final m = _products.where((p) => p['id'] == id);
    return m.isEmpty ? null : m.first;
  }

  _WeekStats get _stats {
    final days = _weekDays;
    final dayDone = List<int>.filled(7, 0);
    final dayDue = List<int>.filled(7, 0);
    final doneTasks = <Map<String, dynamic>>[];
    final dueTasks = <Map<String, dynamic>>[];
    final overdueNow = <Map<String, dynamic>>[];
    final productDone = <String, int>{};

    final today = DateTime.now();
    final todayDay = DateTime(today.year, today.month, today.day);

    for (final t in _tasks) {
      final status = t['status']?.toString() ?? 'todo';
      final parent = t['parentId'];
      final isRoot = parent == null || parent.toString().isEmpty;
      if (!isRoot) continue;

      final due = _parseTs(t['dueAt']);
      final updated = _parseTs(t['updatedAt']);

      if (status == 'done' && _inWeek(updated)) {
        doneTasks.add(t);
        for (var i = 0; i < 7; i++) {
          if (updated != null && _sameDay(updated, days[i])) dayDone[i]++;
        }
        final pid = t['productId']?.toString() ?? 'flowos';
        productDone[pid] = (productDone[pid] ?? 0) + 1;
      }

      if (_inWeek(due)) {
        dueTasks.add(t);
        for (var i = 0; i < 7; i++) {
          if (due != null && _sameDay(due, days[i])) dayDue[i]++;
        }
      }

      if (due != null && status != 'done') {
        final dueDay = DateTime(due.year, due.month, due.day);
        if (dueDay.isBefore(todayDay)) overdueNow.add(t);
      }
    }

    String? topProductId;
    var topCount = 0;
    productDone.forEach((k, v) {
      if (v > topCount) {
        topCount = v;
        topProductId = k;
      }
    });

    return _WeekStats(
      dayDone: dayDone,
      dayDue: dayDue,
      doneTasks: doneTasks,
      dueTasks: dueTasks,
      overdueNow: overdueNow,
      topProductId: topProductId,
      topProductCount: topCount,
    );
  }

  String _verdict(_WeekStats s) {
    final done = s.doneTasks.length;
    final overdue = s.overdueNow.length;
    final due = s.dueTasks.length;
    final peak = s.dayDone.reduce(math.max);

    if (done == 0 && due == 0) {
      return _weekOffset == 0
          ? 'Semana ainda em branco — hora de atacar o Kanban.'
          : 'Semana quieta. Pouco movimento registrado.';
    }
    if (done >= 8 && overdue <= 1) {
      return 'Semana de máquina. $done entregas, pouca dívida.';
    }
    if (overdue >= 4) {
      return 'Pressão alta: $overdue atrasadas pedem foco cirúrgico.';
    }
    if (peak >= 3) {
      final dayIdx = s.dayDone.indexOf(peak);
      final label = const ['segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo'][dayIdx];
      return 'Pico em $label ($peak). Ritmo irregular, mas com força.';
    }
    if (done > 0 && done < due) {
      return 'Mais prazo do que fechamento — priorize o que vence.';
    }
    if (done >= 3) {
      return 'Boa cadência: $done fechadas nesta janela.';
    }
    return 'Semana em construção — $done feitas, $due no radar.';
  }

  String _weekTitle() {
    final r = _weekRange;
    const months = [
      'jan', 'fev', 'mar', 'abr', 'mai', 'jun',
      'jul', 'ago', 'set', 'out', 'nov', 'dez',
    ];
    String fmt(DateTime d) => '${d.day} ${months[d.month - 1]}';
    return '${fmt(r.start)} — ${fmt(r.end)}';
  }

  List<Map<String, dynamic>> _timelineForDay(int? dayIndex, _WeekStats s) {
    final pool = <String, Map<String, dynamic>>{};
    void addAll(List<Map<String, dynamic>> list) {
      for (final t in list) {
        pool[t['_id']?.toString() ?? t.hashCode.toString()] = t;
      }
    }

    addAll(s.doneTasks);
    addAll(s.dueTasks);

    var items = pool.values.toList();
    if (dayIndex != null) {
      final day = _weekDays[dayIndex];
      items = items.where((t) {
        final due = _parseTs(t['dueAt']);
        final updated = _parseTs(t['updatedAt']);
        final status = t['status']?.toString();
        final hitDue = due != null && _sameDay(due, day);
        final hitDone = status == 'done' && updated != null && _sameDay(updated, day);
        return hitDue || hitDone;
      }).toList();
    }

    items.sort((a, b) {
      final aDone = a['status'] == 'done';
      final bDone = b['status'] == 'done';
      if (aDone != bDone) return aDone ? 1 : -1;
      final aDue = _parseTs(a['dueAt']) ?? DateTime(2099);
      final bDue = _parseTs(b['dueAt']) ?? DateTime(2099);
      return aDue.compareTo(bDue);
    });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final stats = _isLoading ? null : _stats;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Pulso da Semana',
          icon: Icons.monitor_heart_outlined,
          automaticallyImplyLeading: true,
          leading: IconButton(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          actions: [
            IconButton(
              tooltip: 'Kanban',
              onPressed: () => context.push('/admin/kanban'),
              icon: const Icon(Icons.view_kanban_outlined, color: Colors.white70),
            ),
            IconButton(
              tooltip: 'Atualizar',
              onPressed: _isLoading ? null : _fetch,
              icon: const Icon(Icons.refresh, color: Colors.white70),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: _pulse))
            : _error != null
                ? Center(
                    child: Text('Erro: $_error', style: const TextStyle(color: _ember)),
                  )
                : RefreshIndicator(
                    color: _pulse,
                    onRefresh: _fetch,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                      children: [
                        _buildWeekNav(),
                        const SizedBox(height: 20),
                        _buildVerdictHero(stats!),
                        const SizedBox(height: 28),
                        _buildPulseRibbon(stats, reduceMotion),
                        const SizedBox(height: 28),
                        _buildSignalRow(stats),
                        const SizedBox(height: 28),
                        if (stats.topProductId != null) ...[
                          _buildTopProduct(stats),
                          const SizedBox(height: 28),
                        ],
                        _buildDayStrip(),
                        const SizedBox(height: 16),
                        _buildTimeline(stats),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildWeekNav() {
    final isCurrent = _weekOffset == 0;
    return Row(
      children: [
        IconButton(
          onPressed: () => setState(() {
            _weekOffset -= 1;
            _selectedDayIndex = null;
            _pulseCtrl.forward(from: 0);
          }),
          icon: const Icon(Icons.chevron_left, color: _chalk),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                isCurrent ? 'ESTA SEMANA' : 'SEMANA',
                style: GoogleFonts.ibmPlexMono(
                  color: _pulse,
                  fontSize: 10,
                  letterSpacing: 2.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _weekTitle(),
                textAlign: TextAlign.center,
                style: GoogleFonts.spaceGrotesk(
                  color: _chalk,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _weekOffset >= 0
              ? null
              : () => setState(() {
                    _weekOffset += 1;
                    _selectedDayIndex = null;
                    _pulseCtrl.forward(from: 0);
                  }),
          icon: Icon(
            Icons.chevron_right,
            color: _weekOffset >= 0 ? _mute.withValues(alpha: 0.35) : _chalk,
          ),
        ),
      ],
    );
  }

  Widget _buildVerdictHero(_WeekStats stats) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0E151C), Color(0xFF152028)],
        ),
        border: Border.all(color: _pulse.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: _pulse.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: stats.overdueNow.isEmpty ? _pulse : _ember,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (stats.overdueNow.isEmpty ? _pulse : _ember).withValues(alpha: 0.6),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'VEREDITO',
                style: GoogleFonts.ibmPlexMono(
                  color: _mute,
                  fontSize: 10,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _verdict(stats),
            style: GoogleFonts.spaceGrotesk(
              color: _chalk,
              fontSize: 22,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPulseRibbon(_WeekStats stats, bool reduceMotion) {
    final maxBar = math.max(
      1,
      math.max(stats.dayDone.reduce(math.max), stats.dayDue.reduce(math.max)),
    );
    final labels = ['SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB', 'DOM'];
    final today = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'RITMO',
          style: GoogleFonts.ibmPlexMono(
            color: _mute,
            fontSize: 10,
            letterSpacing: 2.2,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 148,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(7, (i) {
              final done = stats.dayDone[i];
              final due = stats.dayDue[i];
              final isToday = _sameDay(_weekDays[i], today) && _weekOffset == 0;
              final selected = _selectedDayIndex == i;
              final hDone = 18.0 + (done / maxBar) * 90.0;
              final hDue = 18.0 + (due / maxBar) * 90.0;

              return Expanded(
                child: AnimatedBuilder(
                  animation: _pulseCtrl,
                  builder: (context, _) {
                    final t = reduceMotion ? 1.0 : Curves.easeOutCubic.transform(
                      ((_pulseCtrl.value * 7) - i).clamp(0.0, 1.0),
                    );
                    return Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, (1 - t) * 16),
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _selectedDayIndex = selected ? null : i;
                          }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                SizedBox(
                                  height: 110,
                                  child: Stack(
                                    alignment: Alignment.bottomCenter,
                                    children: [
                                      if (due > 0)
                                        Align(
                                          alignment: Alignment.bottomCenter,
                                          child: Container(
                                            width: 14,
                                            height: hDue * t,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: _gold.withValues(alpha: 0.55),
                                                width: 1.4,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Align(
                                        alignment: Alignment.bottomCenter,
                                        child: Container(
                                          width: 10,
                                          height: hDone * t,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(8),
                                            gradient: LinearGradient(
                                              begin: Alignment.bottomCenter,
                                              end: Alignment.topCenter,
                                              colors: [
                                                _pulse,
                                                _pulse.withValues(alpha: 0.35),
                                              ],
                                            ),
                                            boxShadow: done > 0
                                                ? [
                                                    BoxShadow(
                                                      color: _pulse.withValues(alpha: 0.35),
                                                      blurRadius: 10,
                                                    ),
                                                  ]
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  labels[i],
                                  style: GoogleFonts.ibmPlexMono(
                                    color: selected || isToday ? _pulse : _mute,
                                    fontSize: 9,
                                    fontWeight: selected || isToday ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  '${_weekDays[i].day}',
                                  style: GoogleFonts.spaceGrotesk(
                                    color: selected || isToday ? _chalk : _mute,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _legendDot(_pulse, 'Feitas'),
            const SizedBox(width: 14),
            _legendDot(_gold, 'Com prazo', outlined: true),
            const Spacer(),
            if (_selectedDayIndex != null)
              TextButton(
                onPressed: () => setState(() => _selectedDayIndex = null),
                child: Text(
                  'Ver semana inteira',
                  style: GoogleFonts.ibmPlexSans(color: _pulse, fontSize: 12),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _legendDot(Color color, String label, {bool outlined = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: outlined ? Colors.transparent : color,
            borderRadius: BorderRadius.circular(3),
            border: outlined ? Border.all(color: color, width: 1.5) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: GoogleFonts.ibmPlexSans(color: _mute, fontSize: 11)),
      ],
    );
  }

  Widget _buildSignalRow(_WeekStats stats) {
    return Row(
      children: [
        Expanded(
          child: _signalCard(
            label: 'FEITAS',
            value: '${stats.doneTasks.length}',
            accent: _pulse,
            hint: 'nesta janela',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _signalCard(
            label: 'NO RADAR',
            value: '${stats.dueTasks.length}',
            accent: _gold,
            hint: 'com prazo',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _signalCard(
            label: 'ATRASO',
            value: '${stats.overdueNow.length}',
            accent: _ember,
            hint: 'abertas agora',
          ),
        ),
      ],
    );
  }

  Widget _signalCard({
    required String label,
    required String value,
    required Color accent,
    required String hint,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: BoxDecoration(
        color: _slate.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.ibmPlexMono(
              color: accent,
              fontSize: 9,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.spaceGrotesk(
              color: _chalk,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          const SizedBox(height: 6),
          Text(hint, style: GoogleFonts.ibmPlexSans(color: _mute, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildTopProduct(_WeekStats stats) {
    final prod = _productMeta(stats.topProductId);
    final color = (prod?['color'] as Color?) ?? _pulse;
    final name = prod?['name']?.toString() ?? stats.topProductId!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.bolt, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PRODUTO DOMINANTE',
                  style: GoogleFonts.ibmPlexMono(
                    color: _mute,
                    fontSize: 9,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: GoogleFonts.spaceGrotesk(
                    color: _chalk,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${stats.topProductCount}×',
            style: GoogleFonts.spaceGrotesk(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayStrip() {
    final labels = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _selectedDayIndex == null
              ? 'LINHA DO TEMPO'
              : 'DIA · ${const ['SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB', 'DOM'][_selectedDayIndex!]} ${_weekDays[_selectedDayIndex!].day}',
          style: GoogleFonts.ibmPlexMono(
            color: _mute,
            fontSize: 10,
            letterSpacing: 2.2,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 8,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              if (i == 0) {
                final selected = _selectedDayIndex == null;
                return _miniDayChip(
                  label: 'ALL',
                  selected: selected,
                  onTap: () => setState(() => _selectedDayIndex = null),
                );
              }
              final day = i - 1;
              return _miniDayChip(
                label: labels[day],
                selected: _selectedDayIndex == day,
                onTap: () => setState(() => _selectedDayIndex = day),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _miniDayChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _pulse.withValues(alpha: 0.18) : _ink.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? _pulse : Colors.white10),
        ),
        child: Text(
          label,
          style: GoogleFonts.ibmPlexMono(
            color: selected ? _pulse : _mute,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildTimeline(_WeekStats stats) {
    final items = _timelineForDay(_selectedDayIndex, stats);
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: _slate.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
        ),
        child: Column(
          children: [
            Icon(Icons.nightlight_round, color: _mute.withValues(alpha: 0.7), size: 32),
            const SizedBox(height: 12),
            Text(
              'Nada neste recorte.',
              style: GoogleFonts.spaceGrotesk(color: _chalk, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              'Toque num dia do ritmo ou volte ao Kanban.',
              style: GoogleFonts.ibmPlexSans(color: _mute, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => context.push('/admin/kanban'),
              child: Text('Abrir Kanban', style: GoogleFonts.ibmPlexSans(color: _pulse)),
            ),
          ],
        ),
      );
    }

    return Column(
      children: items.map((task) {
        final done = task['status'] == 'done';
        final due = _parseTs(task['dueAt']);
        final prod = _productMeta(task['productId']?.toString());
        final overdue = due != null &&
            !done &&
            DateTime(due.year, due.month, due.day)
                .isBefore(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day));

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final id = task['_id']?.toString();
                if (id == null) return;
                await context.push('/admin/tasks/$id', extra: task);
                if (mounted) _fetch();
              },
              child: Ink(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _slate.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: overdue
                        ? _ember.withValues(alpha: 0.45)
                        : done
                            ? _pulse.withValues(alpha: 0.2)
                            : Colors.white10,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: (done ? _pulse : overdue ? _ember : _gold).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        done
                            ? Icons.check_rounded
                            : overdue
                                ? Icons.warning_amber_rounded
                                : Icons.flag_outlined,
                        color: done ? _pulse : overdue ? _ember : _gold,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task['title']?.toString() ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.ibmPlexSans(
                              color: _chalk,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              decoration: done ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (prod != null)
                                Text(
                                  prod['name'] as String,
                                  style: GoogleFonts.ibmPlexMono(
                                    color: prod['color'] as Color,
                                    fontSize: 10,
                                  ),
                                ),
                              Text(
                                done
                                    ? 'Feita'
                                    : overdue
                                        ? 'Atrasada'
                                        : due != null
                                            ? 'Prazo ${due.day.toString().padLeft(2, '0')}/${due.month.toString().padLeft(2, '0')}'
                                            : 'Aberta',
                                style: GoogleFonts.ibmPlexMono(
                                  color: _mute,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: _mute, size: 18),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _WeekStats {
  final List<int> dayDone;
  final List<int> dayDue;
  final List<Map<String, dynamic>> doneTasks;
  final List<Map<String, dynamic>> dueTasks;
  final List<Map<String, dynamic>> overdueNow;
  final String? topProductId;
  final int topProductCount;

  _WeekStats({
    required this.dayDone,
    required this.dayDue,
    required this.doneTasks,
    required this.dueTasks,
    required this.overdueNow,
    required this.topProductId,
    required this.topProductCount,
  });
}
