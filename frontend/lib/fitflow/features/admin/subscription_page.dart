import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'plan_upgrade_bottom_sheet.dart';
import 'events_sales_page.dart';
import 'sponsors_sales_page.dart';
import 'site_sales_page.dart';
import 'store_sales_page.dart';

class SubscriptionPage extends ConsumerStatefulWidget {
  const SubscriptionPage({super.key});

  @override
  ConsumerState<SubscriptionPage> createState() => _SubscriptionPageState();
}

const List<Map<String, dynamic>> _allPlans = [
  {
    'id': 'starter',
    'name': 'Starter',
    'priceLabel': 'R\$ 50/mês',
    'description': 'Ideal para academias iniciantes',
    'features': [
      'App white-label com a marca do seu CT',
      'Até 50 alunos ativos',
      'Até 3 instrutores',
      'Análise Financeira',
      'Publicação na Play Store e PWA',
    ],
  },
  {
    'id': 'growth',
    'name': 'Growth',
    'priceLabel': 'R\$ 97/mês',
    'description': 'Para academias em expansão rápida',
    'features': [
      'Tudo do Plano Starter',
      'App white-label com a marca do seu CT',
      'Até 100 alunos ativos',
      'Até 5 instrutores de equipe',
    ],
  },
  {
    'id': 'pro',
    'name': 'Pro',
    'priceLabel': 'R\$ 147/mês',
    'description': 'Para academias consolidadas',
    'features': [
      'Tudo do Plano Growth',
      'App white-label com a marca do seu CT',
      'Até 200 alunos ativos',
      'Até 10 instrutores de equipe',
      'Módulo de Marketing e tutoriais',
      'Suporte prioritário',
    ],
  },
  {
    'id': 'elite',
    'name': 'Elite',
    'priceLabel': 'R\$ 247/mês',
    'description': 'Para academias de alta performance',
    'features': [
      'App white-label com a marca do seu CT',
      'Alunos ativos ilimitados',
      'Instrutores de equipe ilimitados',
      'Tudo incluído no plano Pro',
      'Relatórios financeiros consolidados',
      'Dashboards avançados',
      'Suporte prioritário VIP 24/7',
    ],
  },
];

class _SubscriptionPageState extends ConsumerState<SubscriptionPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _planData;
  int _focusedPlanIndex = 2; // Pro padrão
  bool _siteEnabled = false;
  bool _siteLoading = false;
  bool _eventsEnabled = false;
  bool _eventsLoading = false;
  bool _sponsorsEnabled = false;
  bool _sponsorsLoading = false;
  bool _storeEnabled = false;
  bool _storeLoading = false;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _loadPlan();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _loadPlan() async {
    setState(() { _loading = true; _error = null; });
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada. Faça login novamente.');
      final client = auth.authService.client;

      final data = await client.action('platformSubscription:getMyPlan', {'token': token}, true);
      final siteData = await client.action('platformAddon:getSiteStatus', {'token': token}, true);
      final eventsData = await client.action('platformAddon:getEventsStatus', {'token': token}, true);
      final sponsorsData = await client.action('platformAddon:getSponsorsStatus', {'token': token}, true);
      final storeData = await client.action('platformAddon:getStoreStatus', {'token': token}, true);

      if (!mounted) return;
      final currentPlan = data != null ? ((data as Map)['planName'] ?? 'gratuito').toString() : 'gratuito';
      final planIdToFind = (currentPlan == 'basico' || currentPlan == 'starter')
          ? 'starter'
          : (currentPlan == 'white-label' ? 'elite' : currentPlan);
      final idx = _allPlans.indexWhere((p) => p['id'] == planIdToFind);
      final targetPage = idx >= 0 ? idx : 2;

      setState(() {
        _planData = data != null ? Map<String, dynamic>.from(data as Map) : {};
        _focusedPlanIndex = targetPage;
        _loading = false;
        _siteEnabled = (siteData as Map?)?['siteEnabled'] as bool? ?? false;
        _eventsEnabled = (eventsData as Map?)?['eventsEnabled'] as bool? ?? false;
        _sponsorsEnabled = (sponsorsData as Map?)?['sponsorsEnabled'] as bool? ?? false;
        _storeEnabled = (storeData as Map?)?['storeEnabled'] as bool? ?? false;
      });

      _fadeController.forward(from: 0);
    } catch (e) {
      if (mounted) {
        final errStr = e.toString();
        if (errStr.contains('Sessão expirada') ||
            errStr.contains('Sessão inválida') ||
            errStr.contains('Não autenticado') ||
            errStr.contains('Token ausente')) {
          final auth = ref.read(authNotifierProvider.notifier);
          auth.logout();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Sessão expirada. Faça login novamente.'),
            backgroundColor: Colors.redAccent,
          ));
          Navigator.of(context).popUntil((route) => route.isFirst);
          return;
        }
        setState(() {
          _error = errStr.replaceAll('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  bool _isCurrentPlan(String planId) {
    final currentPlan = _planData?['planName'] as String? ?? 'starter';
    if (currentPlan == 'basico' || currentPlan == 'starter') {
      return planId == 'starter' || planId == 'basico';
    }
    // White-label legado conta como Elite (todos os planos já são white-label)
    if (currentPlan == 'white-label') {
      return planId == 'elite';
    }
    return planId == currentPlan;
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
        title: Text(
          'Planos e Assinaturas',
          style: GoogleFonts.outfit(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loadPlan,
            icon: const Icon(Icons.refresh, color: Colors.white54, size: 20),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFFFF6D00))))
              : _error != null
                  ? _buildError()
                  : FadeTransition(opacity: _fadeAnim, child: _buildContent()),
        ),
      ),
    );
  }

  Widget _buildContent() {
    final currentPlan = _planData?['planName'] as String? ?? 'basico';
    final renewalAt = (_planData?['renewalAt'] as num?)?.toInt();
    final history = (_planData?['paymentHistory'] as List<dynamic>?) ?? [];
    final pending = (_planData?['pendingInvoices'] as List<dynamic>?) ?? [];
    final usageRaw = _planData?['usage'];
    final usage = usageRaw is Map
        ? Map<String, dynamic>.from(usageRaw)
        : <String, dynamic>{};

    return RefreshIndicator(
      onRefresh: _loadPlan,
      color: const Color(0xFFFF6D00),
      backgroundColor: const Color(0xFF161616),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 120),
        children: [
          SizedBox(
            height: 440,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _allPlans.length,
              itemBuilder: (context, idx) {
                final plan = _allPlans[idx];
                final isFocused = idx == _focusedPlanIndex;
                return GestureDetector(
                  onTap: () => setState(() => _focusedPlanIndex = idx),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    width: 250,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: isFocused
                          ? Border.all(color: Colors.white, width: 2.2)
                          : Border.all(color: Colors.transparent, width: 2.2),
                    ),
                    child: _buildPlanCover(idx, plan, currentPlan, renewalAt),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildSectionTitle('Limites do Plano Atual'),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildUsageCard(usage),
          ),

          if (pending.isNotEmpty) ...[
            const SizedBox(height: 28),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildSectionTitle('Faturas Pendentes'),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: pending.map((p) {
                  if (p == null) return const SizedBox.shrink();
                  return _buildHistoryItem(Map<String, dynamic>.from(p as Map));
                }).toList(),
              ),
            ),
          ],

          const SizedBox(height: 36),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildSectionTitle('Adicionais Disponíveis'),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Funcionalidades extras que podem ser contratadas independente do seu plano.',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 460,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                SizedBox(width: 300, child: _buildSiteAddonCard()),
                const SizedBox(width: 14),
                SizedBox(width: 300, child: _buildEventsAddonCard()),
                const SizedBox(width: 14),
                SizedBox(width: 300, child: _buildSponsorsAddonCard()),
                const SizedBox(width: 14),
                SizedBox(width: 300, child: _buildStoreAddonCard()),
                const SizedBox(width: 8),
              ],
            ),
          ),

          const SizedBox(height: 36),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildSectionTitle('Histórico de Faturas'),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: history.isEmpty
                ? _glassCard(
                    child: const Text(
                      'Nenhuma fatura paga ou encerrada ainda.',
                      style: TextStyle(color: Colors.white38, fontSize: 13),
                    ),
                  )
                : Column(
                    children: history.map((p) {
                      if (p == null) return const SizedBox.shrink();
                      return _buildHistoryItem(Map<String, dynamic>.from(p as Map));
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }

  int? _parseLimit(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  /// Limites conhecidos por plano — fallback se a API não mandar `usage.max*`.
  ({int? maxStudents, int? maxInstructors}) _limitsForPlan(String planName) {
    switch (planName.toLowerCase().trim()) {
      case 'starter':
      case 'basico':
        return (maxStudents: 50, maxInstructors: 3);
      case 'growth':
        return (maxStudents: 100, maxInstructors: 5);
      case 'pro':
        return (maxStudents: 200, maxInstructors: 10);
      case 'elite':
      case 'white-label':
        return (maxStudents: null, maxInstructors: null);
      default:
        return (maxStudents: 50, maxInstructors: 3);
    }
  }

  Widget _buildUsageCard(Map<String, dynamic> usage) {
    final students = (usage['activeStudents'] as num?)?.toInt() ?? 0;
    final instructors = (usage['instructors'] as num?)?.toInt() ?? 0;
    final planName = (_planData?['planName'] as String?) ?? 'basico';
    final planInfo = _planData?['planInfo'];
    final planInfoMap = planInfo is Map ? Map<String, dynamic>.from(planInfo) : null;
    final fallback = _limitsForPlan(planName);

    // Prefer usage → planInfo → tabela local do plano (nunca tratar “ausente” como ilimitado)
    final maxStudents = _parseLimit(usage['maxStudents']) ??
        _parseLimit(planInfoMap?['maxStudents']) ??
        fallback.maxStudents;
    final maxInstructors = _parseLimit(usage['maxInstructors']) ??
        _parseLimit(planInfoMap?['maxInstructors']) ??
        fallback.maxInstructors;

    return _glassCard(
      child: Column(
        children: [
          _buildUsageRow(
            icon: Icons.groups_outlined,
            label: 'Alunos ativos',
            current: students,
            max: maxStudents,
          ),
          const SizedBox(height: 18),
          _buildUsageRow(
            icon: Icons.sports_martial_arts_outlined,
            label: 'Instrutores',
            current: instructors,
            max: maxInstructors,
          ),
        ],
      ),
    );
  }

  Widget _buildUsageRow({
    required IconData icon,
    required String label,
    required int current,
    required int? max,
  }) {
    final isUnlimited = max == null;
    final ratio = isUnlimited ? 0.0 : (max <= 0 ? 1.0 : (current / max).clamp(0.0, 1.0));
    final nearLimit = !isUnlimited && ratio >= 0.85;
    final overLimit = !isUnlimited && current > max;
    final barColor = overLimit
        ? Colors.redAccent
        : nearLimit
            ? const Color(0xFFFF9100)
            : const Color(0xFF10B981);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.white70, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              isUnlimited ? '$current / Ilimitado' : '$current / $max',
              style: TextStyle(
                color: overLimit ? Colors.redAccent : Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: isUnlimited ? 0.08 : ratio,
            minHeight: 8,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            valueColor: AlwaysStoppedAnimation<Color>(
              isUnlimited ? Colors.white24 : barColor,
            ),
          ),
        ),
        if (overLimit) ...[
          const SizedBox(height: 6),
          const Text(
            'Acima do limite do plano — upgrade necessário para novos cadastros.',
            style: TextStyle(color: Colors.redAccent, fontSize: 11),
          ),
        ] else if (nearLimit) ...[
          const SizedBox(height: 6),
          const Text(
            'Perto do limite do plano.',
            style: TextStyle(color: Color(0xFFFF9100), fontSize: 11),
          ),
        ],
      ],
    );
  }

  Widget _buildSiteAddonCard() {
    const addonColor = Color(0xFF0EA5E9);
    const double coverHeight = 130;
    
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.black.withValues(alpha: 0.45),
        border: Border.all(
          color: _siteEnabled
              ? Colors.greenAccent
              : addonColor.withValues(alpha: 0.6),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: _siteEnabled
                ? Colors.greenAccent.withValues(alpha: 0.18)
                : addonColor.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // Imagem de Capa do Adicional
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Image.asset(
                'assets/capas/fga_site_cover.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: addonColor.withValues(alpha: 0.12),
                ),
              ),
            ),
            // Gradiente na capa
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.55),
                      Colors.black.withValues(alpha: 0.92),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            // Tinta de cor do plano na capa
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      addonColor.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Ícone neon de fundo
            Positioned(
              right: -24,
              bottom: -24,
              child: Icon(
                Icons.language_outlined,
                size: 160,
                color: addonColor.withValues(alpha: 0.06),
              ),
            ),
            // Linha neon no topo
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      _siteEnabled ? Colors.greenAccent.withValues(alpha: 0.8) : addonColor.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, coverHeight + 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cabeçalho
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: addonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: addonColor.withValues(alpha: 0.4), width: 1),
                        ),
                        child: Text(
                          'ADICIONAL',
                          style: TextStyle(
                            color: addonColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_siteEnabled)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.greenAccent, width: 1.2),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle, color: Colors.greenAccent, size: 13),
                              SizedBox(width: 5),
                              Text(
                                'ATIVO',
                                style: TextStyle(
                                  color: Colors.greenAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Título e descrição
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: addonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: addonColor.withValues(alpha: 0.3)),
                        ),
                        child: Icon(Icons.language_outlined, color: addonColor, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Site Público da Academia',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Página profissional de divulgação com informações da academia, planos e cadastro de novos alunos.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _siteEnabled ? 'Contratado por' : 'Valor único de',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 11,
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'R\$ 300',
                                style: TextStyle(
                                  color: _siteEnabled ? Colors.greenAccent : Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'único',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.4),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (!_siteEnabled)
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () async {
                                final updated = await SiteSalesPage.show(context, siteEnabled: _siteEnabled);
                                if (updated == true && mounted) {
                                  _loadPlan();
                                }
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              child: Text(
                                'Saiba mais',
                                style: TextStyle(
                                  color: addonColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: _siteLoading ? null : _activateSiteAddon,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: addonColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              child: _siteLoading
                                  ? const SizedBox(
                                      width: 18, height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Text(
                                      'Contratar',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                            ),
                          ],
                        )
                      else
                        OutlinedButton(
                          onPressed: _siteLoading ? null : _deactivateSiteAddon,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white54,
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Cancelar', style: TextStyle(fontSize: 13)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _activateSiteAddon() async {
    setState(() => _siteLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada.');
      final client = auth.authService.client;
      final res = await client.action('platformAddon:activateSite', {'token': token}, true);

      if (mounted) {
        setState(() => _siteLoading = false);
        final map = res as Map?;
        if (map != null && map['success'] == true) {
          final subscriptionPaymentId = map['subscriptionPaymentId'] as String?;
          final pixData = {
            'mercadopagoQrCode': map['mercadopagoQrCode'],
            'mercadopagoQrCodeBase64': map['mercadopagoQrCodeBase64'],
            'amountCents': map['amountCents'],
          };
          
          _openUpgradeSheet(
            initialPixData: pixData,
            initialSubscriptionPaymentId: subscriptionPaymentId,
            initialSelectedPlanId: 'site-addon',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _siteLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao iniciar ativação do site: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deactivateSiteAddon() async {
    setState(() => _siteLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada.');
      final client = auth.authService.client;
      await client.action('platformAddon:deactivateSite', {'token': token}, true);
      if (mounted) {
        setState(() {
          _siteEnabled = false;
          _siteLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Site cancelado.'),
            backgroundColor: Colors.blueGrey,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _siteLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Widget _buildEventsAddonCard() {
    const addonColor = Color(0xFF9333EA);
    const double coverHeight = 130;
    
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.black.withValues(alpha: 0.35),
        border: Border.all(
          color: _eventsEnabled
              ? Colors.greenAccent.withValues(alpha: 0.35)
              : addonColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // Imagem de Capa do Adicional
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Image.asset(
                'assets/capas/fga_events_cover.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: addonColor.withValues(alpha: 0.12),
                ),
              ),
            ),
            // Gradiente na capa
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.55),
                      Colors.black.withValues(alpha: 0.92),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            // Tinta de cor do plano na capa
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      addonColor.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Linha neon no topo
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      _eventsEnabled ? Colors.greenAccent.withValues(alpha: 0.8) : addonColor.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, coverHeight + 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: addonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: addonColor.withValues(alpha: 0.4), width: 1),
                        ),
                        child: Text(
                          'ADICIONAL',
                          style: TextStyle(
                            color: addonColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_eventsEnabled)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.greenAccent, width: 1.2),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle, color: Colors.greenAccent, size: 13),
                              SizedBox(width: 5),
                              Text(
                                'ATIVO',
                                style: TextStyle(
                                  color: Colors.greenAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: addonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: addonColor.withValues(alpha: 0.3)),
                        ),
                        child: Icon(Icons.emoji_events_outlined, color: addonColor, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Eventos & Graduações',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Crie campeonatos, exames de faixas, controle presenças e venda inscrições com Pix automático.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _eventsEnabled ? 'Contratado por' : 'Assinatura de',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 11,
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'R\$ 39,90',
                                style: TextStyle(
                                  color: _eventsEnabled ? Colors.greenAccent : Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '/mês',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.4),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (!_eventsEnabled)
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () async {
                                final updated = await EventsSalesPage.show(context);
                                if (updated == true) {
                                  _loadPlan();
                                }
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              child: Text(
                                'Saiba mais',
                                style: TextStyle(
                                  color: addonColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: _eventsLoading ? null : _activateEventsAddon,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: addonColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              child: _eventsLoading
                                  ? const SizedBox(
                                      width: 16, height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Text(
                                      'Contratar',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                            ),
                          ],
                        )
                      else
                        OutlinedButton(
                          onPressed: _eventsLoading ? null : _deactivateEventsAddon,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white54,
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Cancelar', style: TextStyle(fontSize: 13)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSponsorsAddonCard() {
    const addonColor = Color(0xFFF59E0B);
    const double coverHeight = 130;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.black.withValues(alpha: 0.35),
        border: Border.all(
          color: _sponsorsEnabled
              ? Colors.greenAccent.withValues(alpha: 0.35)
              : addonColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Image.asset(
                'assets/patrocinios.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: addonColor.withValues(alpha: 0.12),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.55),
                      Colors.black.withValues(alpha: 0.92),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      addonColor.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      _sponsorsEnabled ? Colors.greenAccent.withValues(alpha: 0.8) : addonColor.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, coverHeight + 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: addonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: addonColor.withValues(alpha: 0.4), width: 1),
                        ),
                        child: Text(
                          'ADICIONAL',
                          style: TextStyle(
                            color: addonColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_sponsorsEnabled)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.greenAccent, width: 1.2),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle, color: Colors.greenAccent, size: 13),
                              SizedBox(width: 5),
                              Text(
                                'ATIVO',
                                style: TextStyle(
                                  color: Colors.greenAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: addonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: addonColor.withValues(alpha: 0.3)),
                        ),
                        child: Icon(Icons.handshake_outlined, color: addonColor, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Patrocinadores & Visibilidade',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Monetize com logos no site, telão de eventos e cards de luta. Crie planos Bronze, Prata e Ouro.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _sponsorsEnabled ? 'Contratado por' : 'Assinatura de',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 11,
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'R\$ 29,90',
                                style: TextStyle(
                                  color: _sponsorsEnabled ? Colors.greenAccent : Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '/mês',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.4),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (!_sponsorsEnabled)
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () async {
                                final updated = await SponsorsSalesPage.show(context);
                                if (updated == true) {
                                  _loadPlan();
                                }
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              child: Text(
                                'Saiba mais',
                                style: TextStyle(
                                  color: addonColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: _sponsorsLoading ? null : _activateSponsorsAddon,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: addonColor,
                                foregroundColor: const Color(0xFF1A1000),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              child: _sponsorsLoading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1A1000)),
                                    )
                                  : const Text(
                                      'Contratar',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                            ),
                          ],
                        )
                      else
                        OutlinedButton(
                          onPressed: _sponsorsLoading ? null : _deactivateSponsorsAddon,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white54,
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Cancelar', style: TextStyle(fontSize: 13)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoreAddonCard() {
    const addonColor = Color(0xFF10B981);
    const double coverHeight = 130;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.black.withValues(alpha: 0.35),
        border: Border.all(
          color: _storeEnabled
              ? Colors.greenAccent.withValues(alpha: 0.35)
              : addonColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Image.asset(
                'assets/capas/Loja.png',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: addonColor.withValues(alpha: 0.12),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.55),
                      Colors.black.withValues(alpha: 0.92),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      addonColor.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      _storeEnabled ? Colors.greenAccent.withValues(alpha: 0.8) : addonColor.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, coverHeight + 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: addonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: addonColor.withValues(alpha: 0.4), width: 1),
                        ),
                        child: Text(
                          'ADICIONAL',
                          style: TextStyle(
                            color: addonColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_storeEnabled)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.greenAccent, width: 1.2),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle, color: Colors.greenAccent, size: 13),
                              SizedBox(width: 5),
                              Text(
                                'ATIVO',
                                style: TextStyle(
                                  color: Colors.greenAccent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: addonColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: addonColor.withValues(alpha: 0.3)),
                        ),
                        child: Icon(Icons.storefront_outlined, color: addonColor, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Loja Online do CT',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Venda kimono, faixas e suplementos no app dos alunos com estoque e PIX automático.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _storeEnabled ? 'Contratado por' : 'Assinatura de',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 11,
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'R\$ 29,90',
                                style: TextStyle(
                                  color: _storeEnabled ? Colors.greenAccent : Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '/mês',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.4),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (!_storeEnabled)
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () async {
                                final updated = await StoreSalesPage.show(context);
                                if (updated == true) {
                                  _loadPlan();
                                }
                              },
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              child: Text(
                                'Saiba mais',
                                style: TextStyle(
                                  color: addonColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: _storeLoading ? null : _activateStoreAddon,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: addonColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 0,
                              ),
                              child: _storeLoading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Text(
                                      'Contratar',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                            ),
                          ],
                        )
                      else
                        OutlinedButton(
                          onPressed: _storeLoading ? null : _deactivateStoreAddon,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white54,
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Cancelar', style: TextStyle(fontSize: 13)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _activateEventsAddon() async {
    setState(() => _eventsLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada.');
      final client = auth.authService.client;
      final res = await client.action('platformAddon:activateEvents', {'token': token}, true);

      if (mounted) {
        setState(() => _eventsLoading = false);
        final map = res as Map?;
        if (map != null && map['success'] == true) {
          final subscriptionPaymentId = map['subscriptionPaymentId'] as String?;
          final pixData = {
            'mercadopagoQrCode': map['mercadopagoQrCode'],
            'mercadopagoQrCodeBase64': map['mercadopagoQrCodeBase64'],
            'amountCents': map['amountCents'],
          };
          
          _openUpgradeSheet(
            initialPixData: pixData,
            initialSubscriptionPaymentId: subscriptionPaymentId,
            initialSelectedPlanId: 'events-addon',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _eventsLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao iniciar ativação de eventos: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deactivateEventsAddon() async {
    setState(() => _eventsLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada.');
      final client = auth.authService.client;
      await client.action('platformAddon:deactivateEvents', {'token': token}, true);
      if (mounted) {
        setState(() {
          _eventsEnabled = false;
          _eventsLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Módulo de Eventos cancelado.'),
            backgroundColor: Colors.blueGrey,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _eventsLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _activateSponsorsAddon() async {
    setState(() => _sponsorsLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada.');
      final client = auth.authService.client;
      final res = await client.action('platformAddon:activateSponsors', {'token': token}, true);

      if (mounted) {
        setState(() => _sponsorsLoading = false);
        final map = res as Map?;
        if (map != null && map['success'] == true) {
          final subscriptionPaymentId = map['subscriptionPaymentId'] as String?;
          final pixData = {
            'mercadopagoQrCode': map['mercadopagoQrCode'],
            'mercadopagoQrCodeBase64': map['mercadopagoQrCodeBase64'],
            'amountCents': map['amountCents'],
          };

          _openUpgradeSheet(
            initialPixData: pixData,
            initialSubscriptionPaymentId: subscriptionPaymentId,
            initialSelectedPlanId: 'sponsors-addon',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sponsorsLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao iniciar ativação de patrocinadores: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deactivateSponsorsAddon() async {
    setState(() => _sponsorsLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada.');
      final client = auth.authService.client;
      await client.action('platformAddon:deactivateSponsors', {'token': token}, true);
      if (mounted) {
        setState(() {
          _sponsorsEnabled = false;
          _sponsorsLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Módulo de Patrocinadores cancelado.'),
            backgroundColor: Colors.blueGrey,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sponsorsLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _activateStoreAddon() async {
    setState(() => _storeLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada.');
      final client = auth.authService.client;
      final res = await client.action('platformAddon:activateStore', {'token': token}, true);

      if (mounted) {
        setState(() => _storeLoading = false);
        final map = res as Map?;
        if (map != null && map['success'] == true) {
          final subscriptionPaymentId = map['subscriptionPaymentId'] as String?;
          final pixData = {
            'mercadopagoQrCode': map['mercadopagoQrCode'],
            'mercadopagoQrCodeBase64': map['mercadopagoQrCodeBase64'],
            'amountCents': map['amountCents'],
          };

          _openUpgradeSheet(
            initialPixData: pixData,
            initialSubscriptionPaymentId: subscriptionPaymentId,
            initialSelectedPlanId: 'store-addon',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _storeLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao iniciar ativação da loja: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _deactivateStoreAddon() async {
    setState(() => _storeLoading = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada.');
      final client = auth.authService.client;
      await client.action('platformAddon:deactivateStore', {'token': token}, true);
      if (mounted) {
        setState(() {
          _storeEnabled = false;
          _storeLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Módulo de Loja Online cancelado.'),
            backgroundColor: Colors.blueGrey,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _storeLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Widget _buildPlanCover(int index, Map<String, dynamic> plan, String currentPlan, int? renewalAt) {
    final planId = plan['id'] as String;
    final (planColor, _) = _planColors(planId);
    final isFocused = index == _focusedPlanIndex;
    final isActive = _isCurrentPlan(planId);

    IconData planIcon = Icons.star;
    String coverAsset = 'assets/capas/fitflow_plan_starter.jpg';
    switch (planId) {
      case 'starter':
        planIcon = Icons.flash_on_outlined;
        coverAsset = 'assets/capas/fitflow_plan_starter.jpg';
        break;
      case 'growth':
        planIcon = Icons.trending_up;
        coverAsset = 'assets/capas/fitflow_plan_growth.jpg';
        break;
      case 'pro':
        planIcon = Icons.workspace_premium;
        coverAsset = 'assets/capas/fitflow_plan_pro.jpg';
        break;
      case 'elite':
        planIcon = Icons.verified_outlined;
        coverAsset = 'assets/capas/fitflow_plan_elite.jpg';
        break;
      case 'white-label':
        planIcon = Icons.diamond_outlined;
        coverAsset = 'assets/capas/fitflow_plan_white_label.jpg';
        break;
    }

    const double coverHeight = 130;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.black.withValues(alpha: 0.45),
        border: Border.all(
          color: isActive
              ? Colors.greenAccent
              : isFocused
                  ? planColor
                  : planColor.withValues(alpha: 0.35),
          width: isActive || isFocused ? 1.8 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isActive
                ? Colors.greenAccent.withValues(alpha: 0.18)
                : planColor.withValues(alpha: isFocused ? 0.28 : 0.10),
            blurRadius: isFocused ? 20 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // ─── Imagem de capa no topo ───
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Image.asset(
                coverAsset,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(color: planColor.withValues(alpha: 0.12)),
              ),
            ),
            // ─── Gradiente sobreposto na capa (transição para o conteúdo escuro) ───
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.55),
                      Colors.black.withValues(alpha: 0.92),
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
            // ─── Tinta de cor do plano suave na capa ───
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      planColor.withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Ícone neon gigante de fundo
            Positioned(
              right: -24,
              bottom: 60,
              child: Icon(planIcon, size: 140, color: planColor.withValues(alpha: 0.07)),
            ),
            // Linha neon no topo
            Positioned(
              top: 0, left: 0, right: 0,
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    Colors.transparent,
                    planColor.withValues(alpha: 0.85),
                    Colors.transparent,
                  ]),
                ),
              ),
            ),
            // Conteúdo completo (abaixo da capa)
            Padding(
              padding: EdgeInsets.fromLTRB(16, coverHeight + 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── Cabeçalho: dot + nome + ATIVO badge ───
                  Row(
                    children: [
                      Container(
                        width: 8, height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: planColor,
                          boxShadow: [BoxShadow(color: planColor.withValues(alpha: 0.7), blurRadius: 8)],
                        ),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          plan['name'].toString().toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: planColor,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.6)),
                          ),
                          child: const Text(
                            'ATIVO',
                            style: TextStyle(color: Colors.greenAccent, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // ─── Preço ───
                  Text(
                    plan['priceLabel'].toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    plan['description'].toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 10,
                      height: 1.3,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ─── Divisor ───
                  Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        planColor.withValues(alpha: 0.4),
                        Colors.transparent,
                      ]),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // ─── Recursos ───
                  Expanded(
                    child: ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: (plan['features'] as List<dynamic>).length,
                      itemBuilder: (context, fi) {
                        final feature = (plan['features'] as List<dynamic>)[fi].toString();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 18, height: 18,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: planColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Icon(Icons.check, color: planColor, size: 11),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  feature,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    fontSize: 11,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 8),

                  // ─── Botão de ação ───
                  _buildCardActionButton(plan, planId, planColor, isActive, currentPlan, renewalAt),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardActionButton(Map<String, dynamic> plan, String planId, Color planColor, bool isActive, String currentPlan, int? renewalAt) {
    final order = ['gratuito', 'starter', 'growth', 'pro', 'elite'];
    final currentIdx = order.indexOf(currentPlan);
    final thisIdx = order.indexOf(planId);
    final isUpgrade = thisIdx > currentIdx;

    if (isActive) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.greenAccent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.4)),
        ),
        child: Column(
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_outline, color: Colors.greenAccent, size: 14),
                SizedBox(width: 6),
                Text(
                  'Plano Atual',
                  style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ],
            ),
            if (renewalAt != null) ...[
              const SizedBox(height: 3),
              Text(
                'Renova em: ${_formatDate(renewalAt)}',
                style: const TextStyle(color: Colors.white38, fontSize: 10),
              ),
            ],
          ],
        ),
      );
    }

    if (isUpgrade) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _openUpgradeSheet(initialSelectedPlanId: planId),
          style: ElevatedButton.styleFrom(
            backgroundColor: planColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 11),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 0,
          ),
          icon: const Icon(Icons.rocket_launch_outlined, size: 15),
          label: const Text(
            'Fazer Upgrade',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
      );
    }

    // Downgrade
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _openUpgradeSheet(initialSelectedPlanId: planId),
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white60,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
          padding: const EdgeInsets.symmetric(vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        icon: const Icon(Icons.swap_vert_rounded, size: 15),
        label: const Text('Fazer Downgrade', style: TextStyle(fontSize: 12)),
      ),
    );
  }


  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
    );
  }

  Widget _buildHistoryItem(Map<String, dynamic> p) {
    final status = (p['status'] ?? 'pending').toString();
    final isPending = status == 'pending';
    final amountCents = (p['amountCents'] as num?)?.toInt() ?? 0;
    final priceStr = 'R\$ ${(amountCents / 100).toStringAsFixed(2).replaceAll('.', ',')}';
    final title = (p['description'] ?? 'Plano ${(p['planName'] ?? 'pro').toString().toUpperCase()}').toString();
    final planName = (p['planName'] ?? 'pro').toString();

    final dateVal = p['paidAt'] ?? p['createdAt'] ?? p['updatedAt'];
    final dateStr = dateVal != null ? _formatDate((dateVal as num).toInt()) : '';

    final statusColor = _statusColor(status);
    final statusLabel = _statusLabel(status);

    final cardContent = Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isPending ? Icons.schedule : Icons.receipt_long,
            color: isPending ? const Color(0xFFFF9100) : Colors.white70,
            size: 20,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                dateStr.isEmpty ? priceStr : '$dateStr • $priceStr',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ],
          ),
        ),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (isPending) ...[
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_ios, color: Color(0xFFFF9100), size: 12),
              ],
            ],
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: isPending
            ? () {
                final pixData = {
                  'mercadopagoQrCodeBase64': p['mercadopagoQrCodeBase64'],
                  'mercadopagoQrCode': p['mercadopagoQrCode'],
                  'amountCents': amountCents,
                };
                _openUpgradeSheet(
                  initialPixData: pixData,
                  initialSubscriptionPaymentId: p['_id'] as String?,
                  initialSelectedPlanId: planName,
                );
              }
            : null,
        child: _glassCard(child: cardContent),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadPlan,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D00)),
              child: const Text('Tentar Novamente'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF161616),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: child,
    );
  }

  void _openUpgradeSheet({
    Map<String, dynamic>? initialPixData,
    String? initialSubscriptionPaymentId,
    String? initialSelectedPlanId,
  }) async {
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => PlanUpgradeBottomSheet(
        currentPlanName: _planData?['planName'] as String? ?? 'gratuito',
        initialPixData: initialPixData,
        initialSubscriptionPaymentId: initialSubscriptionPaymentId,
        initialSelectedPlanId: initialSelectedPlanId,
      ),
    );
    if (mounted) {
      _loadPlan();
    }
  }

  (Color, List<Color>) _planColors(String plan) {
    switch (plan) {
      case 'starter':
        return (const Color(0xFF64748B), [const Color(0xFF64748B), const Color(0xFF475569)]);
      case 'growth':
        return (const Color(0xFF0284C7), [const Color(0xFF0284C7), const Color(0xFF0EABF4)]);
      case 'pro':
        return (const Color(0xFF7C3AED), [const Color(0xFF7C3AED), const Color(0xFF4F46E5)]);
      case 'elite':
        return (const Color(0xFF059669), [const Color(0xFF059669), const Color(0xFF10B981)]);
      case 'white-label':
        return (const Color(0xFFFFD700), [const Color(0xFFFFD700), const Color(0xFFFF9100)]);
      default:
        return (const Color(0xFFFF6D00), [const Color(0xFFFF6D00), const Color(0xFFFF9100)]);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'active': return 'ATIVO';
      case 'trial': return 'TRIAL';
      case 'overdue': return 'VENCIDO';
      case 'cancelled': return 'CANCELADO';
      default: return status.toUpperCase();
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'active': return Colors.greenAccent;
      case 'trial': return const Color(0xFFFF9100);
      case 'overdue': return Colors.redAccent;
      default: return Colors.white38;
    }
  }

  String _formatDate(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}
