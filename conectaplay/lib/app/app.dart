import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import 'routes.dart';
import 'theme.dart';

class ConectaPlayApp extends ConsumerWidget {
  const ConectaPlayApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: ConectaTheme.darkTheme,
      routerConfig: router,
    );
  }
}
