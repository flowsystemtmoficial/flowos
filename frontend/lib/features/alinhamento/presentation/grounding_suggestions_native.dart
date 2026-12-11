import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class GroundingSuggestions extends StatefulWidget {
  final String content;
  const GroundingSuggestions({super.key, required this.content});
  @override
  State<GroundingSuggestions> createState() => _GroundingSuggestionsState();
}

class _GroundingSuggestionsState extends State<GroundingSuggestions> {
  WebViewController? controller;
  @override
  void initState() {
    super.initState();
    if ([
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    ].contains(defaultTargetPlatform)) {
      controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.disabled)
        ..loadHtmlString(widget.content);
    }
  }

  @override
  void didUpdateWidget(covariant GroundingSuggestions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content) {
      controller?.loadHtmlString(widget.content);
    }
  }

  @override
  Widget build(BuildContext context) => controller == null
      ? const Text(
          'Para exibir as sugestões do Google, abra esta conversa na versão web.',
        )
      : SizedBox(height: 160, child: WebViewWidget(controller: controller!));
}
