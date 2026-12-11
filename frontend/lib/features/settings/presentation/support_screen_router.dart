import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../grillflow/presentation/grill_support_screen.dart';
import '../../tracking/presentation/guardian_support_screen.dart';

/// Roteia suporte para a tela correta de acordo com o flavor ativo.
class SupportScreenRouter extends ConsumerWidget {
  const SupportScreenRouter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(appConfigProvider).flavor == Flavor.grillflow) {
      return const GrillSupportScreen();
    }
    return const GuardianSupportScreen();
  }
}
