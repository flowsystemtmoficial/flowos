// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:ui_web' as ui;
import 'package:flutter/material.dart';

class GroundingSuggestions extends StatefulWidget {
  final String content;
  const GroundingSuggestions({super.key, required this.content});
  @override
  State<GroundingSuggestions> createState() => _GroundingSuggestionsState();
}

class _GroundingSuggestionsState extends State<GroundingSuggestions> {
  late final String view = 'mentor-search-${identityHashCode(this)}';
  late final html.IFrameElement frame;
  @override
  void initState() {
    super.initState();
    frame = html.IFrameElement()
      ..title = 'Sugestões de pesquisa do Google'
      ..setAttribute('sandbox', 'allow-popups allow-popups-to-escape-sandbox')
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..srcdoc = widget.content;
    ui.platformViewRegistry.registerViewFactory(view, (_) => frame);
  }

  @override
  void didUpdateWidget(covariant GroundingSuggestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content) frame.srcdoc = widget.content;
  }

  @override
  void dispose() {
    frame.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 160, child: HtmlElementView(viewType: view));
}
