import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import 'providers/pomodoro_provider.dart';

const Color _ink = Color(0xFF070A0E);
const Color _focus = Color(0xFFFF6B4A);
const Color _break = Color(0xFF2DD4BF);
const Color _chalk = Color(0xFFE8EDF5);
const Color _mute = Color(0xFF7A8494);

class FlowOSPomodoroScreen extends ConsumerStatefulWidget {
  /// Optional: include this task in the general session (does not replace others).
  final String? addTaskId;
  final String? addTaskTitle;
  final bool autoStart;

  const FlowOSPomodoroScreen({
    super.key,
    this.addTaskId,
    this.addTaskTitle,
    this.autoStart = false,
  });

  @override
  ConsumerState<FlowOSPomodoroScreen> createState() => _FlowOSPomodoroScreenState();
}

class _FlowOSPomodoroScreenState extends ConsumerState<FlowOSPomodoroScreen> {
  bool _handlingFinish = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pomo = ref.read(pomodoroProvider);
      final id = widget.addTaskId;
      if (id != null && id.isNotEmpty) {
        pomo.addTask(id: id, title: widget.addTaskTitle ?? 'Tarefa');
      }
      if (widget.autoStart && !pomo.session.isRunning) {
        pomo.start();
      }
    });
  }

  Color _phaseColor(PomodoroPhase phase) {
    return phase == PomodoroPhase.focus ? _focus : _break;
  }

  void _handlePhaseFinished(PomodoroSession s) {
    if (_handlingFinish || !s.justFinishedPhase) return;
    _handlingFinish = true;
    HapticFeedback.mediumImpact();
    final label = s.phase == PomodoroPhase.focus
        ? 'Pausa concluída. Hora de focar.'
        : 'Bloco de foco concluído. Respire.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(label),
        backgroundColor: _phaseColor(s.phase).withValues(alpha: 0.92),
        behavior: SnackBarBehavior.floating,
      ),
    );
    ref.read(pomodoroProvider).clearFinishedFlag();
    _handlingFinish = false;
  }

  Future<void> _pickTasks() async {
    final pomo = ref.read(pomodoroProvider);
    List<Map<String, dynamic>> open = [];
    try {
      final result = await ref.read(convexClientProvider).query('gt_tasks:list', {});
      open = ((result as List?) ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .where((t) {
            final parent = t['parentId'];
            final isRoot = parent == null || parent.toString().isEmpty;
            final status = t['status']?.toString() ?? 'todo';
            return isRoot && status != 'done';
          })
          .toList();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao carregar tarefas: $e'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1F2833),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Text(
                  'TAREFAS DA SESSÃO',
                  style: GoogleFonts.ibmPlexMono(
                    color: _mute,
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Marque o que você vai atacar neste bloco. Pode ser várias.',
                  style: GoogleFonts.ibmPlexSans(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: MediaQuery.of(ctx).size.height * 0.45,
                  child: open.isEmpty
                      ? const Center(
                          child: Text('Nenhuma tarefa aberta no Kanban.', style: TextStyle(color: Colors.white38)),
                        )
                      : ListView.builder(
                          itemCount: open.length,
                          itemBuilder: (_, i) {
                            final t = open[i];
                            final id = t['_id']?.toString() ?? '';
                            final title = t['title']?.toString() ?? 'Tarefa';
                            final selected = pomo.hasTask(id);
                            return CheckboxListTile(
                              value: selected,
                              activeColor: _focus,
                              checkColor: Colors.black,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 14)),
                              onChanged: (v) {
                                if (v == true) {
                                  pomo.addTask(id: id, title: title);
                                } else {
                                  pomo.removeTask(id);
                                }
                                (ctx as Element).markNeedsBuild();
                              },
                            );
                          },
                        ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _focus,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text('Pronto', style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pomo = ref.watch(pomodoroProvider);
    final s = pomo.session;
    final color = _phaseColor(s.phase);

    if (s.justFinishedPhase) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handlePhaseFinished(s);
      });
    }

    final cycleDots = s.completedFocus == 0
        ? 0
        : (s.completedFocus % PomodoroController.focusesPerLongBreak == 0
            ? PomodoroController.focusesPerLongBreak
            : s.completedFocus % PomodoroController.focusesPerLongBreak);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Foco Pomodoro',
          icon: Icons.timer_outlined,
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
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              children: [
                _phaseTabs(pomo, s),
                const SizedBox(height: 12),
                Expanded(
                  flex: 5,
                  child: _ring(s, color),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sessão geral de foco',
                  style: GoogleFonts.spaceGrotesk(
                    color: _chalk,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${s.completedFocus} bloco${s.completedFocus == 1 ? '' : 's'} · ${s.linkedTasks.length} tarefa${s.linkedTasks.length == 1 ? '' : 's'}',
                  style: GoogleFonts.ibmPlexMono(color: _mute, fontSize: 11, letterSpacing: 0.6),
                ),
                const SizedBox(height: 12),
                _linkedTasksPanel(pomo, s),
                const SizedBox(height: 12),
                _controls(pomo, s, color),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(PomodoroController.focusesPerLongBreak, (i) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Icon(
                        Icons.circle,
                        size: 10,
                        color: i < cycleDots ? _focus : Colors.white12,
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linkedTasksPanel(PomodoroController pomo, PomodoroSession s) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: _ink.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'NESTE BLOCO',
                  style: GoogleFonts.ibmPlexMono(
                    color: _mute,
                    fontSize: 10,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _pickTasks,
                icon: const Icon(Icons.playlist_add, size: 16, color: _focus),
                label: Text('Tarefas', style: GoogleFonts.ibmPlexSans(color: _focus, fontSize: 12)),
              ),
            ],
          ),
          if (s.linkedTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Text(
                'Nenhuma tarefa vinculada — foque livre ou adicione várias.',
                style: GoogleFonts.ibmPlexSans(color: Colors.white38, fontSize: 12),
              ),
            )
          else
            ...s.linkedTasks.map((t) {
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.circle, size: 8, color: _focus),
                title: Text(
                  t.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Abrir',
                      onPressed: () => context.push('/admin/tasks/${t.id}'),
                      icon: const Icon(Icons.open_in_new, size: 16, color: Colors.white38),
                    ),
                    IconButton(
                      tooltip: 'Remover da sessão',
                      onPressed: () => pomo.removeTask(t.id),
                      icon: const Icon(Icons.close, size: 16, color: Colors.white38),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _phaseTabs(PomodoroController pomo, PomodoroSession s) {
    Widget chip(String label, PomodoroPhase phase, VoidCallback onTap) {
      final selected = s.phase == phase;
      final c = _phaseColor(phase);
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? c.withValues(alpha: 0.18) : _ink.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? c : Colors.white12),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.ibmPlexMono(
                color: selected ? c : _mute,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        chip('FOCO', PomodoroPhase.focus, pomo.setFocus),
        const SizedBox(width: 8),
        chip('5 MIN', PomodoroPhase.shortBreak, pomo.setShortBreak),
        const SizedBox(width: 8),
        chip('15 MIN', PomodoroPhase.longBreak, pomo.setLongBreak),
      ],
    );
  }

  Widget _ring(PomodoroSession s, Color color) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, constraints.maxHeight);
        return Center(
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size(size, size),
                  painter: _PomodoroRingPainter(
                    progress: s.progress,
                    color: color,
                    track: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.phaseLabel,
                      style: GoogleFonts.ibmPlexMono(
                        color: color,
                        fontSize: 11,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.mmss,
                      style: GoogleFonts.spaceGrotesk(
                        color: _chalk,
                        fontSize: size * 0.2,
                        fontWeight: FontWeight.w700,
                        height: 1,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.isRunning ? 'em andamento' : 'pausado',
                      style: GoogleFonts.ibmPlexSans(color: _mute, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _controls(PomodoroController pomo, PomodoroSession s, Color color) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: pomo.resetPhase,
            style: OutlinedButton.styleFrom(
              foregroundColor: _mute,
              side: const BorderSide(color: Colors.white12),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Reiniciar'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: ElevatedButton(
            onPressed: pomo.toggle,
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(s.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 24),
                const SizedBox(width: 6),
                Text(
                  s.isRunning ? 'Pausar' : 'Iniciar',
                  style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton(
            onPressed: pomo.skipToNext,
            style: OutlinedButton.styleFrom(
              foregroundColor: _mute,
              side: const BorderSide(color: Colors.white12),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Pular'),
          ),
        ),
      ],
    );
  }
}

class _PomodoroRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color track;

  _PomodoroRingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.42;
    final stroke = size.width * 0.035;

    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        colors: [color.withValues(alpha: 0.25), color],
        stops: const [0.0, 1.0],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _PomodoroRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
