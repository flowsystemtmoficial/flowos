import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../grillflow/core/config/client_config.dart' as grill_config;

const kGrillBrasaFallback = Color(0xFFFF4500);
const kGrillAmbarFallback = Color(0xFFFFB300);
const kGrillBackground = Color(0xFF0B0C10);
const kGrillPageBackground = Color(0xFF000000);
const kGrillSurface = Color(0xFF1F2833);
const kGrillTextSec = Color(0xFFC5C6C7);

Color grillPrimary(BuildContext context) {
  final primary = Theme.of(context).colorScheme.primary;
  return primary.a > 0 ? primary : kGrillBrasaFallback;
}

Color grillSecondary(BuildContext context) {
  if (grill_config.ClientConfig.isCustomClient) {
    return grill_config.ClientConfig.secondaryColor;
  }
  final secondary = Theme.of(context).colorScheme.secondary;
  return secondary.a > 0 ? secondary : kGrillAmbarFallback;
}

import '../core/grill_access.dart';

void grillPopOrHome(BuildContext context, {String? homeRoute}) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(homeRoute ?? '/grillflow/command-center');
  }
}
