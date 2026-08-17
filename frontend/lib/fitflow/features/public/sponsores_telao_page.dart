import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/network/convex_client.dart';

/// Página pública de Telão de Patrocinadores para exibição em TV.
///
/// Acessível via URL `/tv/:ctId` sem necessidade de autenticação.
/// Exibe o carrossel de patrocinadores com transições suaves,
/// fundo desfocado e interface fullscreen otimizada para TV.
class SponsoresTelaoPage extends ConsumerStatefulWidget {
  final String ctId;

  const SponsoresTelaoPage({super.key, required this.ctId});

  @override
  ConsumerState<SponsoresTelaoPage> createState() => _SponsoresTelaoPageState();
}

class _SponsoresTelaoPageState extends ConsumerState<SponsoresTelaoPage>
    with SingleTickerProviderStateMixin {
  static const _rotateDuration = Duration(seconds: 6);
  static const _refreshDuration = Duration(minutes: 1);
  static const _convexBaseUrl = 'https://zany-cricket-430.convex.cloud';

  final _client = ConvexClient(baseUrl: _convexBaseUrl);

  List<dynamic> _sponsors = [];
  Map<String, dynamic>? _ct;
  bool _isLoading = true;
  String? _error;
  int _currentIndex = 0;

  Timer? _rotateTimer;
  Timer? _refreshTimer;

  late final AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    // Oculta a barra de status para fullscreen na TV
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );

    _loadData();
    _startRefreshTimer();
  }

  @override
  void dispose() {
    _rotateTimer?.cancel();
    _refreshTimer?.cancel();
    _fadeController.dispose();
    // Restaura UI ao sair
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _startRefreshTimer() {
    _refreshTimer = Timer.periodic(_refreshDuration, (_) => _loadData());
  }

  void _startRotateTimer() {
    _rotateTimer?.cancel();
    if (_sponsors.length <= 1) return;
    _rotateTimer = Timer.periodic(_rotateDuration, (_) => _nextSponsor());
  }

  Future<void> _loadData() async {
    try {
      // Busca dados públicos do CT pelo ID passado na URL
      final ct = await _client.query(
        'cts:getPublicById',
        {'ctId': widget.ctId},
      );
      final sponsors = await _client.query(
        'sponsors:listForTv',
        {'ctId': widget.ctId},
      );

      if (mounted) {
        setState(() {
          _ct = ct as Map<String, dynamic>?;
          _sponsors = sponsors as List<dynamic>? ?? [];
          _isLoading = false;
          _error = null;
          if (_currentIndex >= _sponsors.length) {
            _currentIndex = 0;
          }
        });
        _fadeController.forward(from: 0.0);
        _startRotateTimer();
      }
    } catch (e) {
      debugPrint('SponsoresTelaoPage: erro ao carregar dados: $e');
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _nextSponsor() {
    if (_sponsors.isEmpty) return;
    _fadeController.reverse().then((_) {
      if (mounted) {
        setState(() {
          _currentIndex = (_currentIndex + 1) % _sponsors.length;
        });
        _fadeController.forward();
      }
    });
  }

  void _prevSponsor() {
    if (_sponsors.isEmpty) return;
    _fadeController.reverse().then((_) {
      if (mounted) {
        setState(() {
          _currentIndex =
              (_currentIndex - 1 + _sponsors.length) % _sponsors.length;
        });
        _fadeController.forward();
        _startRotateTimer(); // Reinicia timer após navegação manual
      }
    });
  }

  void _goToNext() {
    _nextSponsor();
    _startRotateTimer(); // Reinicia timer após navegação manual
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0D0F),
      body: _isLoading
          ? const _LoadingView()
          : _error != null
          ? _ErrorView(error: _error!, onRetry: _loadData)
          : _ct == null
          ? const _NotFoundView()
          : _TelaoView(
              ct: _ct!,
              sponsors: _sponsors,
              currentIndex: _currentIndex,
              fadeAnimation: _fadeAnimation,
              onPrev: _prevSponsor,
              onNext: _goToNext,
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sub-widgets privados
// ─────────────────────────────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
        strokeWidth: 3,
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.white38, size: 48),
          const SizedBox(height: 16),
          Text(
            error,
            style: const TextStyle(color: Colors.white54, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, color: Color(0xFFFF6D00)),
            label: const Text(
              'Tentar novamente',
              style: TextStyle(color: Color(0xFFFF6D00)),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotFoundView extends StatelessWidget {
  const _NotFoundView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'CT não encontrado',
        style: TextStyle(color: Colors.white54, fontSize: 18),
      ),
    );
  }
}

class _TelaoView extends StatelessWidget {
  final Map<String, dynamic> ct;
  final List<dynamic> sponsors;
  final int currentIndex;
  final Animation<double> fadeAnimation;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _TelaoView({
    required this.ct,
    required this.sponsors,
    required this.currentIndex,
    required this.fadeAnimation,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final current = sponsors.isNotEmpty ? sponsors[currentIndex] : null;

    return Stack(
      fit: StackFit.expand,
      children: [
        // ── Conteúdo principal do patrocinador ──
        if (current != null)
          _SponsorDisplay(sponsor: current, fadeAnimation: fadeAnimation)
        else
          const Center(
            child: Text(
              'Nenhum patrocinador configurado para TV',
              style: TextStyle(
                color: Colors.white24,
                fontSize: 20,
                letterSpacing: 2,
              ),
              textAlign: TextAlign.center,
            ),
          ),

        // ── Logo do CT (topo esquerdo) ──
        Positioned(
          top: 24,
          left: 24,
          child: _CtBadge(ct: ct),
        ),

        // ── Indicador "Apoie nosso CT" (baixo direito) ──
        const Positioned(
          bottom: 24,
          right: 24,
          child: _SupportBadge(),
        ),



        // ── Áreas de toque para navegar (esquerda / direita) ──
        if (sponsors.length > 1) ...[
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: MediaQuery.of(context).size.width * 0.15,
            child: GestureDetector(
              onTap: onPrev,
              behavior: HitTestBehavior.opaque,
              child: const _NavArrow(direction: AxisDirection.left),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: MediaQuery.of(context).size.width * 0.15,
            child: GestureDetector(
              onTap: onNext,
              behavior: HitTestBehavior.opaque,
              child: const _NavArrow(direction: AxisDirection.right),
            ),
          ),
        ],
      ],
    );
  }
}

class _SponsorDisplay extends StatelessWidget {
  final dynamic sponsor;
  final Animation<double> fadeAnimation;

  const _SponsorDisplay({required this.sponsor, required this.fadeAnimation});

  @override
  Widget build(BuildContext context) {
    final tvLogoUrl = sponsor['tvLogoUrl'] as String?;
    final logoUrl = sponsor['logoUrl'] as String?;
    final imageUrl = tvLogoUrl ?? logoUrl;
    final name = sponsor['name'] as String? ?? 'Patrocinador';

    return FadeTransition(
      opacity: fadeAnimation,
      child: imageUrl != null
          ? Stack(
              fit: StackFit.expand,
              children: [
                // Background desfocado (efeito de iluminação ambiente)
                Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                  child: Container(color: Colors.black.withValues(alpha: 0.6)),
                ),
                // Imagem principal centralizada sem cortes
                Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => _SponsorNameFallback(name: name),
                ),
              ],
            )
          : _SponsorNameFallback(name: name),
    );
  }
}

class _SponsorNameFallback extends StatelessWidget {
  final String name;

  const _SponsorNameFallback({required this.name});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Text(
          name.toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 72,
            fontWeight: FontWeight.w900,
            letterSpacing: 6,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _CtBadge extends StatelessWidget {
  final Map<String, dynamic> ct;

  const _CtBadge({required this.ct});

  @override
  Widget build(BuildContext context) {
    final logo = ct['logo'] as String?;
    final name = ct['name'] as String? ?? 'CT';

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (logo != null) ...[
                Image.network(
                  logo,
                  height: 32,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                const SizedBox(width: 10),
              ],
              Text(
                name.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupportBadge extends StatelessWidget {
  const _SupportBadge();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: const Text(
            'APOIE NOSSO CT',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  final int count;
  final int current;

  const _DotsIndicator({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final isActive = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 28 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFFFF6D00) : Colors.white24,
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}

class _NavArrow extends ConsumerStatefulWidget {
  final AxisDirection direction;

  const _NavArrow({required this.direction});

  @override
  ConsumerState<_NavArrow> createState() => _NavArrowState();
}

class _NavArrowState extends ConsumerState<_NavArrow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isLeft = widget.direction == AxisDirection.left;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedOpacity(
        opacity: _hovered ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        child: Align(
          alignment: isLeft ? Alignment.centerLeft : Alignment.centerRight,
          child: Padding(
            padding: EdgeInsets.only(
              left: isLeft ? 20 : 0,
              right: isLeft ? 0 : 20,
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Icon(
                isLeft ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),
        ),
      ),
    );
  }
}