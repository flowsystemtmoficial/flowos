import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Volta na pilha quando possível; caso contrário navega para a home do app.
void flowPopOrHome(BuildContext context, {required String homeRoute}) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(homeRoute);
  }
}
