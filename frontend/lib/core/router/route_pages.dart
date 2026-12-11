import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Páginas GrillFlow: transição instantânea e opaca (como shell do FitFlow).
CustomTransitionPage<T> buildGrillPage<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    transitionsBuilder: (_, __, ___, child) => child,
  );
}

/// Helper para criar páginas transparentes (evita flash cinza na navegação)
CustomTransitionPage<T> buildTransparentPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    opaque: false,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}
