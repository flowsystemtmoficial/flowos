import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/widgets/glass_card.dart';
import 'package:flow_os/core/widgets/flow_app_bar_title.dart';

class PlansListPage extends ConsumerStatefulWidget {
  const PlansListPage({super.key});

  @override
  ConsumerState<PlansListPage> createState() => _PlansListPageState();
}

class _PlansListPageState extends ConsumerState<PlansListPage> with TickerProviderStateMixin {
  bool _isLoadingPlans = true;
  List<dynamic> _plans = [];
  String? _errorPlans;
  late AnimationController _listAnimationController;

  @override
  void initState() {
    super.initState();
    _listAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fetchPlans();
  }

  @override
  void dispose() {
    _listAnimationController.dispose();
    super.dispose();
  }

  Future<void> _fetchPlans() async {
    setState(() {
      _isLoadingPlans = true;
      _errorPlans = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final result = await client.query('plans:getPlans', {
        'token': token,
      });

      if (mounted) {
        setState(() {
          _plans = result ?? [];
          _isLoadingPlans = false;
        });
        unawaited(_listAnimationController.forward(from: 0.0));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorPlans = e.toString().replaceAll('Exception: ', '');
          _isLoadingPlans = false;
        });
      }
    }
  }

  void _navigateToPlanForm([Map<String, dynamic>? plan]) async {
    final result = await context.push<bool>('/admin/academia/planos/formulario', extra: plan);
    if (result == true) {
      unawaited(_fetchPlans());
    }
  }

  Future<void> _deletePlan(String id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF161616),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Excluir Plano',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: Text(
          'Deseja excluir o plano "$name"? Se houver membros vinculados, o plano será apenas desativado.',
          style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final result = await client.mutation('plans:deleteInternalPlan', {
        'token': token,
        'id': id,
      });

      if (!mounted) return;

      final message = result is Map && result['message'] != null
          ? result['message'].toString()
          : 'Plano excluído com sucesso.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      await _fetchPlans();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao excluir: ${e.toString().replaceAll('Exception: ', '')}'),
        ),
      );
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

  Widget _buildPlansTab() {
    if (_isLoadingPlans) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
        ),
      );
    }

    if (_errorPlans != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
          Center(
            child: Text(
              _errorPlans!,
              style: const TextStyle(color: Colors.redAccent),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: _plans.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildAnimatedItem(
              index: 0,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24, left: 4, right: 4),
                child: Text(
                  'Gerencie os planos cadastrados na sua academia. '
                  'Alunos novos poderão selecionar estes planos no '
                  'portal de matrículas.',
                  style: GoogleFonts.outfit(
                    color: Colors.white60,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),
            );
          }

          final plan = _plans[index - 1];
          final planId = plan['_id']?.toString() ?? plan['id']?.toString();
          final name = plan['name'] ?? 'Plano Sem Nome';
          final description = plan['description'] ?? 'Sem descrição';
          final amount = plan['amount'] ?? 0.0;
          final type = plan['type'] == 'daily' ? 'DIÁRIO' : 'MENSAL';
          final enrollsAll = plan['enrollsInAllCategories'] == true;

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
                  onTap: () => _navigateToPlanForm(plan),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ClientConfig.primaryColor.withValues(
                        alpha: 0.12,
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.card_membership_rounded,
                      color: ClientConfig.primaryColor,
                      size: 24,
                    ),
                  ),
                  title: Text(
                    name,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                      if (enrollsAll) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: ClientConfig.primaryColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Text(
                            'TODAS AS TURMAS',
                            style: GoogleFonts.outfit(
                              color: ClientConfig.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 9,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'R\$ ${amount.toStringAsFixed(2)}',
                            style: GoogleFonts.outfit(
                              color: ClientConfig.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              type,
                              style: GoogleFonts.outfit(
                                color: Colors.white38,
                                fontWeight: FontWeight.bold,
                                fontSize: 9,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (planId != null) ...[
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                          onPressed: () => _deletePlan(planId, name),
                          tooltip: 'Excluir plano',
                        ),
                      ],
                    ],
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
        title: FlowAppBarTitle(
          title: 'Lista de Planos',
          icon: Icons.card_membership_outlined,
          gradientColors: [ClientConfig.primaryColor, ClientConfig.primaryColor.withValues(alpha: 0.7)],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            onPressed: () => _navigateToPlanForm(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _fetchPlans,
            color: ClientConfig.primaryColor,
            backgroundColor: const Color(0xFF09090B),
            child: _buildPlansTab(),
          ),
        ),
      ),
    );
  }
}
