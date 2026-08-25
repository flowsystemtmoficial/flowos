import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import 'package:go_router/go_router.dart';

class StudentTutorialsPage extends ConsumerStatefulWidget {
  const StudentTutorialsPage({super.key});

  @override
  ConsumerState<StudentTutorialsPage> createState() => _StudentTutorialsPageState();
}

class _StudentTutorialsPageState extends ConsumerState<StudentTutorialsPage> {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _tutorials = [];
  List<String> _favorites = [];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _loadTutorials();
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _favorites = prefs.getStringList('favorite_tutorials') ?? [];
    });
  }

  Future<void> _toggleFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      if (_favorites.contains(id)) {
        _favorites.remove(id);
      } else {
        _favorites.add(id);
      }
    });
    await prefs.setStringList('favorite_tutorials', _favorites);
  }

  Future<void> _loadTutorials() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final client = authProvider.authService.client;
      final token = await authProvider.authService.getToken();

      if (token == null) {
        throw Exception('Sessão expirada.');
      }

      final ct = await client.query('cts:getMyCT', {
        'token': token,
      });

      if (ct == null || ct['subdomain'] == null || (ct['subdomain'] as String).isEmpty) {
        throw Exception('Subdomínio do CT não encontrado.');
      }

      final subdomain = ct['subdomain'] as String;

      final list = await client.query('tutorials:listPublicByDomain', {
        'subdomain': subdomain,
      }, true);

      if (mounted) {
        setState(() {
          _tutorials = list as List<dynamic>? ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final errorStr = e.toString().toLowerCase();
        final isNetwork = errorStr.contains('socketexception') ||
            errorStr.contains('handshakeexception') ||
            errorStr.contains('failed host lookup') ||
            errorStr.contains('certificate_verify_failed') ||
            errorStr.contains('connection failed') ||
            errorStr.contains('clientexception') ||
            errorStr.contains('network') ||
            errorStr.contains('offline') ||
            errorStr.contains('connection closed') ||
            errorStr.contains('connection abort');
        setState(() {
          _error = isNetwork
              ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
              : e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Tutoriais do CT',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // Background Glow for premium aesthetics
          Positioned(
            top: size.height * 0.1,
            right: -size.width * 0.2,
            child: Container(
              width: size.width * 0.8,
              height: size.width * 0.8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    ClientConfig.primaryColor.withValues(alpha: 0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          _isLoading
              ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(ClientConfig.primaryColor)))
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 48, color: Colors.redAccent),
                            const SizedBox(height: 16),
                            Text(
                              _error!,
                              style: const TextStyle(color: Colors.white70, fontSize: 14),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            ElevatedButton(
                              onPressed: _loadTutorials,
                              style: ElevatedButton.styleFrom(backgroundColor: ClientConfig.primaryColor),
                              child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _tutorials.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.02),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.video_library_outlined,
                                  size: 64,
                                  color: Colors.white.withValues(alpha: 0.15),
                                ),
                              ),
                              const SizedBox(height: 20),
                              const Text(
                                'Nenhum tutorial publicado',
                                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Seu CT ainda não publicou nenhum tutorial de autoatendimento.',
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 13),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                          itemCount: _tutorials.length,
                          itemBuilder: (context, index) {
                            final t = _tutorials[index];
                            final id = t['_id'] ?? index.toString();
                            final isFavorite = _favorites.contains(id);
                            final isYoutube = t['sourceType'] == 'youtube';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF121212),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isFavorite 
                                      ? ClientConfig.primaryColor.withValues(alpha: 0.2) 
                                      : Colors.white.withValues(alpha: 0.05),
                                  width: 1,
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => VideoPlayerWebViewPage(tutorial: t),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Video Indicator / Thumbnail Mock
                                      Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Container(
                                            width: 80,
                                            height: 60,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF1E1E1E),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(
                                                color: Colors.white.withValues(alpha: 0.05),
                                              ),
                                            ),
                                            child: Icon(
                                              isYoutube ? Icons.play_circle_fill : Icons.video_library,
                                              color: isYoutube ? Colors.redAccent : Colors.purpleAccent,
                                              size: 32,
                                            ),
                                          ),
                                          Positioned(
                                            bottom: 4,
                                            right: 4,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.black87,
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                isYoutube ? 'YT' : 'CT',
                                                style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 16),
                                      
                                      // Details
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    t['title'] ?? 'Sem Título',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 14,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                GestureDetector(
                                                  onTap: () => _toggleFavorite(id),
                                                  child: Icon(
                                                    isFavorite ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                                    color: isFavorite ? ClientConfig.primaryColor : Colors.white24,
                                                    size: 20,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              t['description'] ?? 'Assistir ao vídeo tutorial.',
                                              style: TextStyle(
                                                color: Colors.white.withValues(alpha: 0.5),
                                                fontSize: 12,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
        ],
      ),
    );
  }
}

class VideoPlayerWebViewPage extends ConsumerStatefulWidget {
  final Map<String, dynamic> tutorial;

  const VideoPlayerWebViewPage({super.key, required this.tutorial});

  @override
  ConsumerState<VideoPlayerWebViewPage> createState() => _VideoPlayerWebViewPageState();
}

class _VideoPlayerWebViewPageState extends ConsumerState<VideoPlayerWebViewPage> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setUserAgent('Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36')
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) {
            if (mounted) {
              setState(() {
                _isLoading = false;
              });
            }
          },
        ),
      );

    _loadVideo();
  }

  void _loadVideo() {
    final isYoutube = widget.tutorial['sourceType'] == 'youtube';
    if (isYoutube) {
      final youtubeVideoId = widget.tutorial['youtubeVideoId'];
      final html = '''
        <!DOCTYPE html>
        <html>
        <head>
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
          <style>
            body {
              margin: 0;
              padding: 0;
              background-color: black;
              display: flex;
              justify-content: center;
              align-items: center;
              height: 100vh;
              overflow: hidden;
            }
            iframe {
              width: 100%;
              height: 100%;
              border: none;
            }
          </style>
        </head>
        <body>
          <iframe 
            src="https://www.youtube-nocookie.com/embed/$youtubeVideoId?autoplay=1&playsinline=1&enablejsapi=1" 
            allow="autoplay; encrypted-media; picture-in-picture" 
            allowfullscreen
            referrerpolicy="strict-origin-when-cross-origin">
          </iframe>
        </body>
        </html>
      ''';
      _controller.loadHtmlString(html, baseUrl: 'https://www.youtube-nocookie.com');
    } else {
      final videoUrl = widget.tutorial['videoUrl'];
      final html = '''
        <!DOCTYPE html>
        <html>
        <head>
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
          <style>
            body {
              margin: 0;
              padding: 0;
              background-color: black;
              display: flex;
              justify-content: center;
              align-items: center;
              height: 100vh;
              overflow: hidden;
            }
            video {
              width: 100%;
              height: 100%;
              object-fit: contain;
            }
          </style>
        </head>
        <body>
          <video controls autoplay playsinline>
            <source src="$videoUrl" type="video/mp4">
            Seu navegador não suporta vídeos HTML5.
          </video>
        </body>
        </html>
      ''';
      _controller.loadHtmlString(html);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isYoutube = widget.tutorial['sourceType'] == 'youtube';

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text(
          widget.tutorial['title'] ?? 'Reproduzir Tutorial',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        centerTitle: true,
        actions: isYoutube
            ? [
                IconButton(
                  icon: const Icon(Icons.open_in_new_rounded, color: Colors.white),
                  tooltip: 'Abrir no YouTube',
                  onPressed: () async {
                    final youtubeVideoId = widget.tutorial['youtubeVideoId'];
                    final url = Uri.parse('https://www.youtube.com/watch?v=$youtubeVideoId');
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      final success = await launchUrl(url, mode: LaunchMode.externalApplication);
                      if (!success) {
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Não foi possível abrir o link do YouTube.')),
                        );
                      }
                    } catch (e) {
                      final errorStr = e.toString().toLowerCase();
                      final isNetwork = errorStr.contains('socketexception') ||
                          errorStr.contains('handshakeexception') ||
                          errorStr.contains('failed host lookup') ||
                          errorStr.contains('certificate_verify_failed') ||
                          errorStr.contains('connection failed') ||
                          errorStr.contains('clientexception') ||
                          errorStr.contains('network') ||
                          errorStr.contains('offline') ||
                          errorStr.contains('connection closed') ||
                          errorStr.contains('connection abort');
                      final msg = isNetwork
                          ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
                          : 'Erro ao abrir: ${e.toString().replaceAll('Exception: ', '')}';
                      messenger.showSnackBar(
                        SnackBar(content: Text(msg)),
                      );
                    }
                  },
                ),
              ]
            : null,
      ),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              children: [
                WebViewWidget(controller: _controller),
                if (_isLoading)
                                  Center(
                                    child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(ClientConfig.primaryColor)),
                                  ),
              ],
            ),
          ),
          if (isYoutube) ...[
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ElevatedButton.icon(
                onPressed: () async {
                  final youtubeVideoId = widget.tutorial['youtubeVideoId'];
                  final url = Uri.parse('https://www.youtube.com/watch?v=$youtubeVideoId');
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    final success = await launchUrl(url, mode: LaunchMode.externalApplication);
                    if (!success) {
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Não foi possível abrir o link do YouTube.')),
                      );
                    }
                  } catch (e) {
                    final errorStr = e.toString().toLowerCase();
                    final isNetwork = errorStr.contains('socketexception') ||
                        errorStr.contains('handshakeexception') ||
                        errorStr.contains('failed host lookup') ||
                        errorStr.contains('certificate_verify_failed') ||
                        errorStr.contains('connection failed') ||
                        errorStr.contains('clientexception') ||
                        errorStr.contains('network') ||
                        errorStr.contains('offline') ||
                        errorStr.contains('connection closed') ||
                        errorStr.contains('connection abort');
                    final msg = isNetwork
                        ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
                        : 'Erro ao abrir: ${e.toString().replaceAll('Exception: ', '')}';
                    messenger.showSnackBar(
                      SnackBar(content: Text(msg)),
                    );
                  }
                },
                icon: const Icon(Icons.play_circle_fill, color: Colors.white),
                label: const Text(
                  'Assistir no App do YouTube',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF0000), // YouTube Red
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 4,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'Nota: Alguns criadores desativam a reprodução externa em aplicativos. Se o vídeo acima não carregar, use o botão acima para assistir diretamente no YouTube.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
