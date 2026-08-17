import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class MarketingSponsorsPage extends ConsumerStatefulWidget {
  const MarketingSponsorsPage({super.key});

  @override
  ConsumerState<MarketingSponsorsPage> createState() => _MarketingSponsorsPageState();
}

class _MarketingSponsorsPageState extends ConsumerState<MarketingSponsorsPage> {
  bool _isLoading = true;
  String? _error;
  int _sponsorsCount = 0;
  int _plansCount = 0;

  String? _subdomain;
  String? _customDomain;
  String? _ctId;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final sponsorsRes = await client.query('sponsors:list', {'token': token});
      final plansRes = await client.query('sponsorPlans:list', {'token': token});

      final me = await client.query('members:getMe', {'token': token});
      final ct = me?['member']?['ct'];
      if (ct != null) {
        _subdomain = ct['subdomain'] as String?;
        _customDomain = ct['customDomain'] as String?;
        _ctId = ct['_id'] as String?;
      }

      if (mounted) {
        setState(() {
          _sponsorsCount = (sponsorsRes as List?)?.length ?? 0;
          _plansCount = (plansRes as List?)?.length ?? 0;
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

  Future<String> _resolveTvUrl() async {
    return _buildTvUrl(_subdomain, _customDomain);
  }

  String _buildTvUrl(String? subdomain, String? customDomain) {
    if (customDomain != null && customDomain.trim().isNotEmpty) {
      return 'https://${customDomain.trim()}/telao-patrocinadores';
    }
    final sub = (subdomain != null && subdomain.trim().isNotEmpty) ? subdomain.trim() : 'academia';
    return 'https://$sub.fightflow.com.br/telao-patrocinadores';
  }

  Future<void> _showTvLinkOptions() async {
    final tvUrl = await _resolveTvUrl();

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF141414).withValues(alpha: 0.95),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.tv,
                          color: Color(0xFF00F0FF),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Telão da TV (Patrocinadores)',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.2,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Exiba o carrossel em tela cheia na TV do CT',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.link, color: Colors.white38, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tvUrl,
                            style: const TextStyle(
                              color: Color(0xFF00F0FF),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00F0FF),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () async {
                      context.pop();
                      try {
                        final uri = Uri.parse(tvUrl);
                        final launched = await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                        if (!launched && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Não foi possível abrir a URL: $tvUrl'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Erro ao abrir link: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.open_in_new, size: 20),
                    label: const Text(
                      'Abrir Telão da TV',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_ctId != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF00F0FF),
                        side: const BorderSide(
                          color: Color(0xFF00F0FF),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () async {
                        context.pop();
                        final appTvUrl = Uri.parse(
                          'https://app.fightflow.com.br/#/tv/$_ctId',
                        );
                        try {
                          await launchUrl(
                            appTvUrl,
                            mode: LaunchMode.externalApplication,
                          );
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Erro ao abrir: $e'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.tv_outlined, size: 20),
                      label: const Text(
                        'Abrir Telão via App',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  if (_ctId != null) const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () async {
                      context.pop();
                      await Clipboard.setData(ClipboardData(text: tvUrl));
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF1E1E1E),
                            content: Row(
                              children: [
                                const Icon(Icons.check_circle, color: Colors.greenAccent, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Link do Telão copiado: $tvUrl',
                                    style: const TextStyle(color: Colors.white, fontSize: 12),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            duration: const Duration(seconds: 3),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy, size: 20),
                    label: const Text(
                      'Copiar Link do Telão',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.15),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () async {
                      context.pop();
                      try {
                        await SharePlus.instance.share(
                          ShareParams(
                            text: 'Acesse o Telão de Patrocinadores do CT: $tvUrl',
                          ),
                        );
                      } catch (e) {
                        debugPrint('Erro ao compartilhar: $e');
                      }
                    },
                    icon: const Icon(Icons.share_outlined, size: 20),
                    label: const Text(
                      'Compartilhar Link',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _navigateToSponsorsList() {
    context.push('/admin/academia/patrocinadores/lista');
  }

  void _navigateToPlansList() {
    context.push('/admin/academia/patrocinadores/planos');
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
              decoration: const BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Color(0xFF1F2937),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Patrocinadores e Planos',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _loadData,
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                  ),
                )
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      color: const Color(0xFF00F0FF),
                      child: GridView.count(
                        padding: const EdgeInsets.all(16),
                        crossAxisCount: _getCrossAxisCount(context),
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        childAspectRatio: 1.15,
                        children: [
                          _buildLinkCard(
                            title: 'Patrocinadores',
                            subtitle: 'Lista de apoiadores e parceiros',
                            icon: Icons.handshake_outlined,
                            color: const Color(0xFF00F0FF),
                            badgeText: '$_sponsorsCount ativos',
                            imagePath: 'assets/capas/Patrocinadores.png',
                            onTap: _navigateToSponsorsList,
                          ),
                          _buildLinkCard(
                            title: 'Planos de Apoio',
                            subtitle: 'Gerenciar opções de patrocínio',
                            icon: Icons.monetization_on_outlined,
                            color: const Color(0xFF00F0FF),
                            badgeText: '$_plansCount planos',
                            onTap: _navigateToPlansList,
                          ),
                          _buildLinkCard(
                            title: 'Telão da TV',
                            subtitle: 'Exibir no estúdio/CT',
                            icon: Icons.tv,
                            color: const Color(0xFF00F0FF),
                            onTap: _showTvLinkOptions,
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  int _getCrossAxisCount(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    if (width > 1100) return 5;
    if (width > 800) return 4;
    if (width > 550) return 3;
    return 2;
  }

  Widget _buildLinkCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    String? badgeText,
    Color? badgeColor,
    String? imagePath,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.5,
              ),
            ),
            child: Stack(
              children: [
                if (imagePath != null)
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0.15,
                      child: Image.asset(
                        imagePath,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const SizedBox(),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          const Color(0xFF09090B).withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: color.withValues(alpha: 0.2),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              icon,
                              color: color,
                              size: 24,
                            ),
                          ),
                          if (badgeText != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (badgeColor ?? color).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: (badgeColor ?? color).withValues(alpha: 0.3),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                badgeText,
                                style: TextStyle(
                                  color: badgeColor ?? color,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
