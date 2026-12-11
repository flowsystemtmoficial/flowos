import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';

class FitflowPlatformPlanInfo {
  final String planId;
  final String label;
  final bool isPremium;

  const FitflowPlatformPlanInfo({
    required this.planId,
    required this.label,
    required this.isPremium,
  });
}

String fitflowPlanLabel(String planName) {
  switch (planName) {
    case 'growth':
      return 'Plano Growth';
    case 'pro':
      return 'Plano Pro';
    case 'elite':
      return 'Plano Elite';
    case 'white-label':
      return 'Plano White-label';
    case 'basico':
    case 'starter':
    case 'gratuito':
    default:
      return 'Plano Starter';
  }
}

bool fitflowPlanIsPremium(String planName) {
  return !{'basico', 'starter', 'gratuito'}.contains(planName);
}

FitflowPlatformPlanInfo _planFromUser(Map<String, dynamic>? user) {
  final platformPlan = user?['platformPlan']?.toString() ?? 'basico';
  if (platformPlan == 'pro') {
    return const FitflowPlatformPlanInfo(
      planId: 'pro',
      label: 'Plano Pro',
      isPremium: true,
    );
  }
  return const FitflowPlatformPlanInfo(
    planId: 'starter',
    label: 'Plano Starter',
    isPremium: false,
  );
}

final fitflowPlatformPlanProvider =
    FutureProvider.autoDispose<FitflowPlatformPlanInfo>((ref) async {
  final auth = ref.read(authNotifierProvider.notifier);
  final user = ref.watch(authNotifierProvider).currentUser;
  final token = await auth.authService.getToken();

  if (token == null) {
    return _planFromUser(user);
  }

  try {
    final client = auth.authService.client;
    final data = await client.action(
      'platformSubscription:getMyPlan',
      {'token': token},
      true,
    );
    final planName = data != null
        ? ((data as Map)['planName'] ?? 'starter').toString()
        : 'starter';
    return FitflowPlatformPlanInfo(
      planId: planName,
      label: fitflowPlanLabel(planName),
      isPremium: fitflowPlanIsPremium(planName),
    );
  } catch (_) {
    return _planFromUser(user);
  }
});
