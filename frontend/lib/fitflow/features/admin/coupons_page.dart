import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'coupon_form_page.dart';

class CouponsPage extends ConsumerStatefulWidget {
  const CouponsPage({super.key});

  @override
  ConsumerState<CouponsPage> createState() => _CouponsPageState();
}

class _CouponsPageState extends ConsumerState<CouponsPage> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  List<dynamic> _coupons = [];
  String? _error;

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
      _isLoading = true;
      _error = null;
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
          _isLoading = false;
        });
        _listAnimationController.forward(from: 0.0);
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

  void _navigateToCouponForm([Map<String, dynamic>? coupon]) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => CouponFormPage(coupon: coupon),
      ),
    );

    if (result == true) {
      _fetchCoupons();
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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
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
        title: const Text(
          'Cupons de Desconto',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 0.2),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _fetchCoupons,
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                  ),
                )
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : RefreshIndicator(
                      onRefresh: _fetchCoupons,
                      color: const Color(0xFFFF6D00),
                      backgroundColor: const Color(0xFF1A1A1A),
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16.0),
                        itemCount: _coupons.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return _buildAnimatedItem(
                              index: 0,
                              child: const Padding(
                                padding: EdgeInsets.only(bottom: 24, left: 4, right: 4),
                                child: Text(
                                  'Crie cupons promocionais para aplicar descontos fixos ou percentuais nas matrículas de seus alunos.',
                                  style: TextStyle(color: Colors.white60, fontSize: 14, height: 1.5),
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
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                                  child: Material(
                                    color: Colors.white.withValues(alpha: 0.03),
                                    borderRadius: BorderRadius.circular(24),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                                      ),
                                      child: Material(color: Colors.transparent, child: ListTile(
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                        onTap: () => _navigateToCouponForm(coupon),
                                        leading: Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: active
                                                ? const Color(0xFFFF6D00).withValues(alpha: 0.12)
                                                : Colors.white.withValues(alpha: 0.05),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.discount_rounded,
                                            color: active ? const Color(0xFFFF6D00) : Colors.white24,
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
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: Colors.redAccent.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: const Text(
                                                  'INATIVO',
                                                  style: TextStyle(color: Colors.redAccent, fontSize: 8, fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                          ],
                                        ),
                                        subtitle: Text(
                                          '$name • Usado: $usedCount vezes',
                                          style: const TextStyle(color: Colors.white54, fontSize: 12),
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
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ),
    );
  }
}
