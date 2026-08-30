import 'package:flutter/material.dart';

import '../../../../core/theme/flow_background.dart';
import '../grill_theme.dart';

/// Scaffold opaco para módulos GrillFlow — evita ver a tela anterior durante navegação.
class GrillPageScaffold extends StatelessWidget {
  const GrillPageScaffold({
    super.key,
    this.appBar,
    required this.body,
    this.withFlowBackground = true,
    this.extendBodyBehindAppBar = false,
    this.floatingActionButton,
  });

  final PreferredSizeWidget? appBar;
  final Widget body;
  final bool withFlowBackground;
  final bool extendBodyBehindAppBar;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final content = withFlowBackground ? FlowBackground(child: body) : body;

    return Scaffold(
      backgroundColor: kGrillPageBackground,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      body: content,
    );
  }
}
