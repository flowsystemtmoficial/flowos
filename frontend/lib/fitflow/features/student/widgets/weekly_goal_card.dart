import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/providers/training_goal_provider.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/client_config.dart';

/// Dias com check-in na semana atual (a partir de segunda) do aluno logado.
final _weeklyAttendanceProvider = FutureProvider.autoDispose<int>((ref) async {
  final authService = ref.read(authNotifierProvider.notifier).authService;
  final token = await authService.getToken();
  if (token == null) throw Exception('Sessão expirada.');

  final data = await authService.client.query('attendance:getMyAttendance', {'token': token});

  final now = DateTime.now();
  final weekStart = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  final days = <DateTime>{};
  for (final item in (data as List? ?? const [])) {
    final ts = item['timestamp'];
    if (ts is! num) continue;
    final date = DateTime.fromMillisecondsSinceEpoch(ts.toInt());
    if (!date.isBefore(weekStart)) {
      days.add(DateTime(date.year, date.month, date.day));
    }
  }
  return days.length;
});

class WeeklyGoalCard extends ConsumerWidget {
  const WeeklyGoalCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalProvider = ref.watch(trainingGoalProvider.notifier);
    final attendance = ref.watch(_weeklyAttendanceProvider);
    final daysTrained = attendance.valueOrNull;
    final progress = goalProvider.calculateProgress(daysTrained ?? 0);
    final isGoalReached = daysTrained != null && daysTrained >= goalProvider.weeklyGoal;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'META DA SEMANA',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.4),
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _showGoalPicker(context, goalProvider),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.edit_rounded, size: 12, color: Colors.white54),
                          SizedBox(width: 4),
                          Text(
                            'Ajustar',
                            style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: (isGoalReached ? Colors.greenAccent : ClientConfig.secondaryColor).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isGoalReached ? Icons.workspace_premium_rounded : Icons.trending_up_rounded,
                      color: isGoalReached ? Colors.greenAccent : ClientConfig.secondaryColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isGoalReached ? 'Meta alcançada! 🚀' : 'Rumo à meta!',
                          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          daysTrained != null
                              ? 'Você treinou $daysTrained de ${goalProvider.weeklyGoal} dias'
                              : attendance.hasError
                                  ? 'Não foi possível carregar sua presença'
                                  : 'Carregando sua presença...',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Stack(
                children: [
                  Container(
                    height: 8,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.easeOutCubic,
                        height: 8,
                        width: constraints.maxWidth * progress,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isGoalReached 
                              ? [Colors.greenAccent, Colors.tealAccent]
                              : [ClientConfig.secondaryColor, ClientConfig.primaryColor],
                          ),
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: [
                            BoxShadow(
                              color: (isGoalReached ? Colors.greenAccent : ClientConfig.secondaryColor).withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showGoalPicker(BuildContext context, TrainingGoalNotifier provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF121212),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Meta Semanal de Treino',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Quantos dias por semana você deseja treinar?',
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(7, (index) {
                    final day = index + 1;
                    final isSelected = provider.weeklyGoal == day;
                    return GestureDetector(
                      onTap: () {
                        provider.setGoal(day);
                        context.pop();
                      },
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isSelected ? ClientConfig.primaryColor : Colors.white.withValues(alpha: 0.05),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected ? ClientConfig.primaryColor : Colors.white10,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '$day',
                            style: TextStyle(
                              color: isSelected ? Colors.black : Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      },
    );
  }
}
