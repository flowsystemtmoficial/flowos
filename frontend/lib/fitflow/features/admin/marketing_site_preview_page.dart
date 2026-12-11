import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb, Factory;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class MarketingSitePreviewPage extends ConsumerStatefulWidget {
  const MarketingSitePreviewPage({super.key});

  @override
  ConsumerState<MarketingSitePreviewPage> createState() => _MarketingSitePreviewPageState();
}

class _MarketingSitePreviewPageState extends ConsumerState<MarketingSitePreviewPage> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _ct;
  late final WebViewController _webViewController;
  bool _webviewLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCTData();
  }

  void _initWebView(String subdomain) {
    if (kIsWeb) return;
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) {
            if (mounted) {
              setState(() {
                _webviewLoading = false;
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse('https://$subdomain.fightflowtm.com.br/'));
  }

  Future<void> _loadCTData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final ctData = await client.query('cts:getMyCT', {'token': token});

      if (mounted) {
        setState(() {
          _ct = ctData;
          if (_ct != null && _ct!['subdomain'] != null) {
            _initWebView(_ct!['subdomain']);
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildPreviewContent() {
    if (_ct == null || _ct!['subdomain'] == null) {
      return const Center(
        child: Text('Subdomínio não configurado.', style: TextStyle(color: Colors.white70)),
      );
    }
    
    final url = 'https://${_ct!['subdomain']}.fightflowtm.com.br/';

    if (kIsWeb) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.language_rounded, size: 64, color: Colors.white24),
            const SizedBox(height: 16),
            const Text(
              'A prévia do site não está disponível na versão Web.',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => launchUrl(Uri.parse(url)),
              icon: const Icon(Icons.open_in_new_rounded, color: Colors.black),
              label: const Text('Abrir site em nova aba', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00F0FF),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        WebViewWidget(
          controller: _webViewController,
          gestureRecognizers: {
            Factory<VerticalDragGestureRecognizer>(() => VerticalDragGestureRecognizer()),
            Factory<HorizontalDragGestureRecognizer>(() => HorizontalDragGestureRecognizer()),
          },
        ),
        if (_webviewLoading)
          const Center(
            child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFF00F0FF))),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text('Prévia (Preview)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFF00F0FF))))
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : _buildPreviewContent(),
        ),
      ),
    );
  }
}
