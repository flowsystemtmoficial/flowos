import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Compat: redireciona para a tela dedicada de novo pedido.
Future<void> showGrillAddOrderSheet(BuildContext context, int mesaNumero) {
  return context.push('/grillflow/mesas/$mesaNumero/adicionar');
}
