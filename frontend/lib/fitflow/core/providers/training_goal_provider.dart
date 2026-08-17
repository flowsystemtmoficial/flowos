import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Notifier que gerencia a meta de treinos semanais do aluno.
class TrainingGoalNotifier extends AsyncNotifier<int> {
  static const _goalKey = 'weekly_training_goal';
  static const _defaultGoal = 3;

  @override
  Future<int> build() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_goalKey) ?? _defaultGoal;
    } catch (e) {
      debugPrint('Erro ao carregar meta de treino: $e');
      return _defaultGoal;
    }
  }

  Future<void> setGoal(int goal) async {
    if (goal < 1 || goal > 7) return;
    state = AsyncData(goal);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_goalKey, goal);
    } catch (e) {
      debugPrint('Erro ao salvar meta de treino: $e');
    }
  }

  double calculateProgress(int classesAttendedThisWeek) {
    final goal = state.valueOrNull ?? _defaultGoal;
    if (goal == 0) return 0.0;
    return (classesAttendedThisWeek / goal).clamp(0.0, 1.0);
  }

  int get weeklyGoal => state.valueOrNull ?? _defaultGoal;
}

/// Provider global da meta de treinos semanais.
final trainingGoalProvider =
    AsyncNotifierProvider<TrainingGoalNotifier, int>(TrainingGoalNotifier.new);
