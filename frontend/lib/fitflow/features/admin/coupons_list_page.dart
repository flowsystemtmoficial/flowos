import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/widgets/glass_card.dart';

class CouponsListPage extends ConsumerStatefulWidget {
  const CouponsListPage({super.key});

  @override
  ConsumerState<CouponsListPage> createState() => _CouponsListPageState();
}

class _CouponsListPageState extends ConsumerState<CouponsListPage> with TickerProviderStateMixin {
  bool _isLoadingCoupons = true;
  List<dynamic> _coupons = [];
  String? _errorCoupons;
  late AnimationController _listAnimationController;

  @override
  void initState() {
    super.initState();
    _listAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fetchCoupons();
  }

  @override
  void dispose() {
    _listAnimationController.dispose();
    super.dispose();
  }

  Future<void> _fetchCoupons() async {
    setState(() {
      _isLoadingCoupons = true;
      _errorCoupons = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final result = await client.query('discountCoupons:listByCT', {
        'token': token,
      });

      if (mounted) {
        setState(() {
          _coupons = result ?? [];
          _isLoadingCoupons = false;
        });
        unawaited(_listAnimationController.forward(from: 0.0));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorCoupons = e.toString().replaceAll('Exception: ', '');
          _isLoadingCoupons = false;
        });
      }
    }
  }

  void _navigateToCouponForm([Map<String, dynamic>? coupon]) async {
    final result = await context.push<bool>('/admin/academia/planos/cupons/formulario', extra: coupon);
    if (result == true) {
      unawaited(_fetchCoupons());
    }
  }

  Widget _buildAnimatedItem({required int index, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listAnimationController,
        curve: Interval(
          (index * 50) / 1000 > 0.9 ? 0.9 : (index * 50) / 1000,
          ((index * 50) + 350) / 1000 > 1.0 ? 1.0 : ((index * 50) + 350) / 1000,
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildCouponsTab() {
    if (_isLoadingCoupons) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
        ),
      );
    }

    if (_errorCoupons != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
          Center(
            child: Text(
              _errorCoupons!,
              style: const TextStyle(color: Colors.redAccent),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: _coupons.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildAnimatedItem(
              index: 0,
              child: const Padding(
                padding: EdgeInsets.only(bottom: 24, left: 4, right: 4),
                child: Text(
                  'Crie cupons promocionais para aplicar descontos fixos '
                  'ou percentuais nas matrículas de seus alunos.',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),
            );
          }

          final coupon = _coupons[index - 1];
          final code = coupon['code'] ?? '';
          final name = coupon['name'] ?? '';
          final discountType = coupon['discountType'] ?? 'percentage';
          final discountValue = coupon['discountValue'] ?? 0.0;
          final active = coupon['active'] ?? true;
          final usedCount = coupon['usedCount'] ?? 0;

          final valueLabel = discountType == 'percentage'
              ? '${discountValue.toStringAsFixed(0)}%'
              : 'R\$ ${discountValue.toStringAsFixed(2)}';

          return _buildAnimatedItem(
            index: index,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                borderRadius: 24,
                blur: 16,
                child: Material(color: Colors.transparent, child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  onTap: () => _navigateToCouponForm(coupon),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: active
                          ? const Color(0xFF00F0FF).withValues(
                              alpha: 0.12,
                            )
                          : Colors.white.withValues(alpha: 0.05),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.discount_rounded,
                      color: active ? const Color(0xFF00F0FF) : Colors.white24,
                      size: 24,
                    ),
                  ),
                  title: Row(
                    children: [
                      Text(
                        code,
                        style: TextStyle(
                          color: active ? Colors.white : Colors.white30,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (!active)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'INATIVO',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    '$name • Usado: $usedCount vezes',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Text(
                    valueLabel,
                    style: TextStyle(
                      color: active ? Colors.greenAccent : Colors.white24,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                )),
              ),
            ),
          );
        },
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
          'Lista de Cupons',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            onPressed: () => _navigateToCouponForm(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _fetchCoupons,
            color: const Color(0xFF00F0FF),
            backgroundColor: const Color(0xFF09090B),
            child: _buildCouponsTab(),
          ),
        ),
      ),
    );
  }
}
