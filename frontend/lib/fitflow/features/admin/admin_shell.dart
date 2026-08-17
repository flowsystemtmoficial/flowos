import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/notifications/push_notification_service.dart';
import 'package:go_router/go_router.dart';
import 'admin_onboarding_page.dart';
import 'marketing_tutorials_page.dart';
import 'assisted_sale_bottom_sheet.dart';

class AdminShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;
  
  const AdminShell({
    super.key,
    required this.navigationShell,
  });

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  bool _isLoading = true;
  bool _onboardingCompleted = false;
  bool _eventsEnabled = false;
  bool _storeEnabled = false;

  @override
  void initState() {
    super.initState();
    _initializeData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = ref.read(authNotifierProvider.notifier);
      PushNotificationService.initialize(authProvider);
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _initializeData() async {
    if (mounted) {
      setState(() {
        _onboardingCompleted = true;
        _eventsEnabled = true;
        _storeEnabled = true;
        _isLoading = false;
      });
    }
  }

  Future<bool> _checkOnboardingStatusFuture() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      
      if (authProvider.currentUser != null) {
        final serverCompleted =
            authProvider.currentUser?['onboardingCompleted'] == true;
        
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('fightflow_admin_onboarding_completed', serverCompleted);
        
        return serverCompleted;
      }

      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('fightflow_admin_onboarding_completed') ?? false;
    } catch (e) {
      debugPrint('Error loading admin onboarding status: $e');
      return true; // Fallback
    }
  }

  Future<Map<String, bool>> _loadCTSettingsFuture() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token != null) {
        final result = await client.query('cts:getMyCT', {'token': token});
        if (result != null && result is Map) {
          return {
            'eventsEnabled': result['eventsEnabled'] == true,
            'storeEnabled': result['storeEnabled'] == true,
          };
        }
      }
    } catch (e) {
      debugPrint('Error loading CT settings: $e');
    }
    return {'eventsEnabled': false, 'storeEnabled': false};
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF000000),
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
          ),
        ),
      );
    }

    if (!_onboardingCompleted) {
      return AdminOnboardingPage(
        onCompleted: () {
          setState(() {
            _onboardingCompleted = true;
          });
        },
      );
    }

    final List<_AdminTab> tabs = [
      const _AdminTab(
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard,
        label: 'Painel',
      ),
      const _AdminTab(
        icon: Icons.storefront_outlined,
        activeIcon: Icons.storefront,
        label: 'Academia',
      ),
      const _AdminTab(
        icon: Icons.attach_money_outlined,
        activeIcon: Icons.attach_money,
        label: 'Financeiro',
      ),
      const _AdminTab(
        icon: Icons.person_outlined,
        activeIcon: Icons.person,
        label: 'Perfil',
      ),
    ];

    final int currentIndex = widget.navigationShell.currentIndex;
    final int half = tabs.length ~/ 2;
    final List<_AdminTab> leftTabs = tabs.sublist(0, half);
    final List<_AdminTab> rightTabs = tabs.sublist(half);

    final leftNavItems = leftTabs.asMap().entries.map((entry) {
      final tabIndex = entry.key;
      final tab = entry.value;
      return _buildNavItem(tabIndex, tab.icon, tab.activeIcon, tab.label, currentIndex);
    }).toList();

    final rightNavItems = rightTabs.asMap().entries.map((entry) {
      final tabIndex = entry.key;
      final actualIndex = half + tabIndex;
      final tab = entry.value;
      return _buildNavItem(actualIndex, tab.icon, tab.activeIcon, tab.label, currentIndex);
    }).toList();

    final isWebLayout = MediaQuery.of(context).size.width >= 800;

    if (isWebLayout) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        body: Row(
          children: [
            _buildWebRail(tabs, currentIndex),
            Expanded(
              child: widget.navigationShell,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBody: true,
      body: widget.navigationShell,
      bottomNavigationBar: Theme(
        data: Theme.of(context).copyWith(canvasColor: Colors.transparent),
        child: SafeArea(
          child: Container(
            height: 72,
            margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    ...leftNavItems,
                    _buildPlusActionItem(),
                    ...rightNavItems,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Sidebar de navegação para web/desktop.
  Widget _buildWebRail(List<_AdminTab> tabs, int currentIndex) {
    return Container(
      width: 220,
      decoration: const BoxDecoration(
        color: Color(0xFF09090B),
        border: Border(
          right: BorderSide(
            color: Color(0xFF1F2937),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Logo / marca
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              child: Row(
                children: [
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: Image.asset('assets/images/logo-atualizada.png', fit: BoxFit.contain),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'FIT FLOW',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.0,
                    ),
                  ),
                ],
              ),
            ),
            // Itens de navegação
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: tabs.length,
                separatorBuilder: (_, _) => const SizedBox(height: 4),
                itemBuilder: (context, index) {
                  return _buildWebRailItem(
                    index,
                    tabs[index].icon,
                    tabs[index].activeIcon,
                    tabs[index].label,
                    currentIndex,
                  );
                },
              ),
            ),
            // Botão "Criar"
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              child: TextButton(
                onPressed: () => _showAddMenu(context),
                style: ButtonStyle(
                  padding: WidgetStateProperty.all(const EdgeInsets.symmetric(vertical: 14)),
                  backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
                    if (states.contains(WidgetState.hovered)) {
                      return const Color(0xFF00F0FF);
                    }
                    return Colors.transparent;
                  }),
                  shape: WidgetStateProperty.all(RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFF00F0FF), width: 1),
                  )),
                  foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
                    if (states.contains(WidgetState.hovered)) {
                      return const Color(0xFF000000);
                    }
                    return const Color(0xFF00F0FF);
                  }),
                  overlayColor: WidgetStateProperty.all(Colors.transparent),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Criar novo',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWebRailItem(
    int index,
    IconData icon,
    IconData activeIcon,
    String label,
    int currentIndex,
  ) {
    final isSelected = currentIndex == index;
    return GestureDetector(
      onTap: () {
        widget.navigationShell.goBranch(
          index,
          initialLocation: index == widget.navigationShell.currentIndex,
        );
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF00F0FF).withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? const Color(0xFF00F0FF) : Colors.white38,
              size: 22,
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? const Color(0xFF00F0FF) : Colors.white54,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 14,
              ),
            ),
            if (isSelected) ...[
              const Spacer(),
              Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: Color(0xFF00F0FF),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlusActionItem() {
    return GestureDetector(
      onTap: () => _showAddMenu(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF00F0FF),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00F0FF).withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(Icons.add, color: Colors.black, size: 28),
      ),
    );
  }

  void _showAddMenu(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final allOptions = <_AddMenuItemData>[
              _AddMenuItemData(
                label: 'Compartilhar Portal',
                subtitle: 'Divulgar autoatendimento',
                icon: Icons.share_outlined,
                color: const Color(0xFF00F0FF),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/painel/compartilhar');
                },
              ),
              _AddMenuItemData(
                label: 'Chamada por Foto',
                subtitle: 'Fazer chamada facial',
                icon: Icons.face_retouching_natural,
                color: Colors.pinkAccent,
                onTap: () {
                  Navigator.pop(context);
                  _showClassSelectorForPhotoAttendance(context);
                },
              ),
              _AddMenuItemData(
                label: 'Novo Aluno',
                subtitle: 'Cadastrar membro',
                icon: Icons.person_add_alt_1_outlined,
                color: const Color(0xFFFF6D00),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/academia/membros/formulario', extra: null);
                },
              ),
              _AddMenuItemData(
                label: 'Novo Admin',
                subtitle: 'Adicionar administrador',
                icon: Icons.admin_panel_settings_outlined,
                color: Colors.deepOrangeAccent,
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/perfil/configuracoes/admins');
                },
              ),
              _AddMenuItemData(
                label: 'Nova Turma',
                subtitle: 'Gerenciar horários',
                icon: Icons.fitness_center_outlined,
                color: Colors.greenAccent,
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/academia/turmas/formulario', extra: null);
                },
              ),
              _AddMenuItemData(
                label: 'Nova Modalidade',
                subtitle: 'Criar estilo luta',
                icon: Icons.sports_martial_arts_outlined,
                color: Colors.amberAccent,
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/academia/turmas/modalidade/formulario');
                },
              ),
              _AddMenuItemData(
                label: 'Novo Plano',
                subtitle: 'Configurar mensalidade',
                icon: Icons.card_membership_outlined,
                color: Colors.blueAccent,
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/academia/planos/formulario', extra: null);
                },
              ),
              _AddMenuItemData(
                label: 'Novo Cupom',
                subtitle: 'Criar código desconto',
                icon: Icons.confirmation_number_outlined,
                color: Colors.purpleAccent,
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/academia/planos/cupons/formulario', extra: null);
                },
              ),
              if (_storeEnabled)
                _AddMenuItemData(
                  label: 'Venda Assistida',
                  subtitle: 'Vender produto',
                  icon: Icons.point_of_sale_outlined,
                  color: Colors.orangeAccent,
                  onTap: () {
                    Navigator.pop(context);
                    _showAssistedSale(context);
                  },
                ),
              if (_storeEnabled)
                _AddMenuItemData(
                  label: 'Novo Produto',
                  subtitle: 'Adicionar à loja',
                  icon: Icons.shopping_bag_outlined,
                  color: Colors.tealAccent,
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/admin/academia/loja/formulario', extra: null);
                  },
                ),
              if (_eventsEnabled)
                _AddMenuItemData(
                  label: 'Novo Evento',
                  subtitle: 'Criar graduação/torneio',
                  icon: Icons.event_outlined,
                  color: const Color(0xFFFF6D00),
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/admin/academia/eventos/formulario', extra: null);
                  },
                ),
              _AddMenuItemData(
                label: 'Novo Tutorial',
                subtitle: 'Vídeo autoatendimento',
                icon: Icons.play_circle_outline,
                color: Colors.deepPurpleAccent,
                onTap: () {
                  Navigator.pop(context);
                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (context) => TutorialFormDialog(
                      onSaved: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Tutorial criado com sucesso!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
              _AddMenuItemData(
                label: 'Novo Patrocinador',
                subtitle: 'Cadastrar apoiador',
                icon: Icons.handshake_outlined,
                color: Colors.cyanAccent,
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/academia/patrocinadores/formulario', extra: null);
                },
              ),
              _AddMenuItemData(
                label: 'Novo Plano de Apoio',
                subtitle: 'Configurar plano marketing',
                icon: Icons.monetization_on_outlined,
                color: Colors.limeAccent,
                onTap: () {
                  Navigator.pop(context);
                  context.push('/admin/academia/patrocinadores/plano', extra: null);
                },
              ),
            ];

            final query = searchQuery.trim().toLowerCase();
            final filteredOptions = query.isEmpty
                ? allOptions
                : allOptions.where((opt) {
                    final label = opt.label.toLowerCase();
                    final subtitle = opt.subtitle.toLowerCase();
                    return label.contains(query) || subtitle.contains(query);
                  }).toList();

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 40,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 560),
                    decoration: BoxDecoration(
                      color: const Color(0xFF09090B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Header
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 24, 16, 0),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'O que deseja criar?',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white38,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Campo de Busca
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                          child: TextField(
                            autofocus: true,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                            onChanged: (val) {
                              setDialogState(() {
                                searchQuery = val;
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Pesquisar (ex: Novo Admin, Aluno...)...',
                              hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.35),
                                fontSize: 13,
                              ),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: Colors.white.withValues(alpha: 0.5),
                                size: 20,
                              ),
                              suffixIcon: searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(
                                        Icons.close_rounded,
                                        color: Colors.white.withValues(alpha: 0.5),
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        setDialogState(() {
                                          searchQuery = '';
                                        });
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.06),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                  color: Color(0xFF00F0FF),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Grid / Lista filtrada
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                            child: filteredOptions.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 36,
                                      horizontal: 20,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.search_off_rounded,
                                          color: Colors.white
                                              .withValues(alpha: 0.3),
                                          size: 44,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Nenhuma opção encontrada',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.5),
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : GridView.builder(
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: MediaQuery.of(context).size.width >= 550 ? 3 : 2,
                                      mainAxisSpacing: 12,
                                      crossAxisSpacing: 12,
                                      childAspectRatio: MediaQuery.of(context).size.width >= 550 ? 1.4 : 1.05,
                                    ),
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: filteredOptions.length,
                                    itemBuilder: (context, index) {
                                      final opt = filteredOptions[index];
                                      return _buildMenuOption(
                                        context,
                                        label: opt.label,
                                        subtitle: opt.subtitle,
                                        icon: opt.icon,
                                        color: opt.color,
                                        onTap: opt.onTap,
                                      );
                                    },
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMenuOption(
    BuildContext context, {
    required String label,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF09090B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: color, size: 24),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    IconData icon,
    IconData activeIcon,
    String label,
    int currentIndex,
  ) {
    final isSelected = currentIndex == index;
    return GestureDetector(
      onTap: () {
        widget.navigationShell.goBranch(
          index,
          initialLocation: index == widget.navigationShell.currentIndex,
        );
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: isSelected ? 10 : 4,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF00F0FF).withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? const Color(0xFF00F0FF) : Colors.white38,
              size: 22,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? const Color(0xFF00F0FF) : Colors.white38,
              letterSpacing: 0.2,
            ),
            child: Text(label),
          ),
        ],
      ),
    );
  }

  Future<void> _showClassSelectorForPhotoAttendance(
    BuildContext context,
  ) async {
    unawaited(
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.5),
        builder: (context) {
          return _ClassSelectorBottomSheet();
        },
      ),
    );
  }

  Future<void> _showAssistedSale(BuildContext context) async {
    unawaited(
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.5),
        builder: (context) {
          return const AssistedSaleBottomSheet();
        },
      ),
    );
  }
}

class _ClassSelectorBottomSheet extends ConsumerStatefulWidget {
  @override
  ConsumerState<_ClassSelectorBottomSheet> createState() =>
      _ClassSelectorBottomSheetState();
}

class _ClassSelectorBottomSheetState extends ConsumerState<_ClassSelectorBottomSheet> {
  bool _loading = true;
  List<dynamic> _classes = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchClasses();
  }

  Future<void> _fetchClasses() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final result = await client.query('categories:listByToken', {
        'token': token,
      });

      if (mounted) {
        setState(() {
          _classes = result ?? [];
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(32),
        topRight: Radius.circular(32),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: const Color(0xFF161616).withValues(alpha: 0.95),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(32),
              topRight: Radius.circular(32),
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Selecione a Turma para Chamada',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFFFF6D00),
                      ),
                    ),
                  ),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent),
                    textAlign: TextAlign.center,
                  ),
                )
              else if (_classes.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Text(
                    'Nenhuma turma cadastrada no momento.',
                    style: TextStyle(color: Colors.white54),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.5,
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _classes.length,
                    itemBuilder: (context, index) {
                      final category = _classes[index];
                      final name = category['name'] ?? 'Turma';
                      final time = category['time'] ?? 'Sem Horário';
                      final teacher = category['teacher'] ?? 'Sem Instrutor';

                      return Card(
                        color: Colors.white.withValues(alpha: 0.02),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.05),
                          ),
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        child: Material(color: Colors.transparent, child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFFF6D00,
                              ).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.face_retouching_natural,
                              color: Color(0xFFFF6D00),
                            ),
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '$time • $teacher',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                            color: Colors.white38,
                          ),
                          onTap: () {
                            Navigator.pop(context); // close modal
                            context.push('/admin/academia/turmas/chamada-foto', extra: category);
                          },
                        )),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminTab {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _AdminTab({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

class _AddMenuItemData {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _AddMenuItemData({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

