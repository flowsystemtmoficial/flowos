import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/utils/email_validator.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'agenda_os_plans_provider.dart';

class FlowOSProductUserEditScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic> userData;

  const FlowOSProductUserEditScreen({
    super.key,
    required this.productId,
    required this.userData,
  });

  @override
  ConsumerState<FlowOSProductUserEditScreen> createState() => _FlowOSProductUserEditScreenState();
}

class _FlowOSProductUserEditScreenState extends ConsumerState<FlowOSProductUserEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final TextEditingController _usernameController;
  final _passwordController = TextEditingController();
  late final TextEditingController _orgSlugController;

  late String _selectedRole;
  String _selectedPlanStr = 'AgendaOsPlan.allAccess';
  late bool _isActive;
  final Map<String, String?> _extraAppSelections = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.userData['email']?.toString() ?? '');
    _usernameController = TextEditingController(text: widget.userData['username']?.toString() ?? '');
    _orgSlugController = TextEditingController(text: widget.userData['organization_slug']?.toString() ?? '');

    final roles = _getRoleOptions();
    final roleVal = widget.userData['role']?.toString() ?? '';
    _selectedRole = roles.containsKey(roleVal) ? roleVal : roles.keys.first;

    _isActive = widget.userData['active'] ?? true;

    // Acessos extras
    final currentExtra = (widget.userData['extra_apps'] as List<dynamic>?) ?? [];
    for (final ea in currentExtra) {
      final eaApp = ea['app'] as String?;
      final eaRole = ea['role'] as String?;
      if (eaApp != null) _extraAppSelections[eaApp] = eaRole;
    }

    _loadUserPlan();
  }

  Future<void> _loadUserPlan() async {
    if (widget.productId == 'barberflow') {
      try {
        final email = widget.userData['email']?.toString();
        if (email != null) {
          final prefs = await SharedPreferences.getInstance();
          final planKey = 'agenda_os_active_plan_${email.toLowerCase().trim()}';
          if (mounted) {
            setState(() {
              _selectedPlanStr = prefs.getString(planKey) ?? 'AgendaOsPlan.allAccess';
            });
          }
        }
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _orgSlugController.dispose();
    super.dispose();
  }

  Map<String, String> _getRoleOptions() {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    
    Map<String, String> baseOptions;
    if (widget.productId == 'barberflow') {
      baseOptions = {
        'barber_admin': 'Administrador',
        'barber': 'Barbeiro',
        'barber_receptionist': 'Recepcionista',
      };
    } else if (widget.productId == 'grillflow') {
      baseOptions = {
        'grill_admin': 'Administrador',
        'grill_garcom': 'Garçom',
        'grill_cozinheiro': 'Cozinheiro',
        'grill_caixa': 'Caixa',
      };
    } else if (widget.productId == 'fitflow') {
      baseOptions = {
        'fitflow_admin': 'Administrador',
        'fitflow_user': 'Aluno/Usuário',
      };
    } else if (widget.productId == 'all') {
      baseOptions = {
        'flowos_admin': 'Admin FlowOS',
        'barber_admin': 'Admin BarberFlow',
        'barber': 'Barbeiro',
        'barber_receptionist': 'Recepcionista',
        'grill_admin': 'Admin GrillFlow',
        'grill_garcom': 'Garçom',
        'grill_cozinheiro': 'Cozinheiro',
        'grill_caixa': 'Caixa',
        'fitflow_admin': 'Admin FitFlow',
        'fitflow_user': 'Aluno/Usuário FitFlow',
        'tracker_admin': 'Admin Guardian',
        'tracker_user': 'Usuário Guardian',
      };
    } else {
      // guardian / tracker
      baseOptions = {
        'tracker_admin': 'Administrador',
        'tracker_user': 'Usuário de Rastreamento',
      };
    }

    if (permissions.hasFullAdmin) return baseOptions;

    // Filter by allowed product IDs
    final filtered = <String, String>{};
    baseOptions.forEach((role, label) {
      bool isAllowed = false;
      for (final allowedProd in permissions.allowedProductIds) {
        if (allowedProd == 'barberflow' && role.startsWith('barber')) isAllowed = true;
        if (allowedProd == 'grillflow' && role.startsWith('grill')) isAllowed = true;
        if (allowedProd == 'fitflow' && role.startsWith('fitflow')) isAllowed = true;
        if (allowedProd == 'guardian' && role.startsWith('tracker')) isAllowed = true;
      }
      if (isAllowed) {
        filtered[role] = label;
      }
    });

    return filtered;
  }

  Color _getProductColor() {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    
    String effectiveProductId = widget.productId;
    if (widget.productId == 'all' && !permissions.hasFullAdmin && permissions.allowedProductIds.length == 1) {
      effectiveProductId = permissions.allowedProductIds.first;
    }

    switch (effectiveProductId) {
      case 'barberflow':
        return const Color(0xFF3B82F6);
      case 'grillflow':
        return const Color(0xFFEC4899);
      case 'fitflow':
        return const Color(0xFF00F0FF);
      case 'guardian':
      case 'tracker':
        return const Color(0xFF10B981);
      default:
        return const Color(0xFFA855F7);
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);
      final userId = widget.userData['id'] as int;

      // 1. Atualiza dados principais
      await authService.updateUser(
        token: token,
        id: userId,
        email: _emailController.text.trim(),
        username: _usernameController.text.trim(),
        role: _selectedRole,
        organizationSlug: _orgSlugController.text.trim().isEmpty ? null : _orgSlugController.text.trim(),
        active: _isActive,
        password: _passwordController.text.isEmpty ? null : _passwordController.text,
      );

      // 2. Plano (Barberflow)
      if (widget.productId == 'barberflow') {
        final planKey = 'agenda_os_active_plan_${_emailController.text.toLowerCase().trim()}';
        await prefs.setString(planKey, _selectedPlanStr);

        final currentUser = ref.read(currentUserProvider);
        if (currentUser != null && currentUser.email.toLowerCase().trim() == _emailController.text.toLowerCase().trim()) {
          final planVal = _selectedPlanStr == 'AgendaOsPlan.appointmentsOnly' 
              ? AgendaOsPlan.appointmentsOnly 
              : AgendaOsPlan.allAccess;
          ref.read(agendaOsPlanProvider.notifier).setPlan(planVal);
        }
      }

      // 3. Atualizar acessos extras
      final currentExtra = (widget.userData['extra_apps'] as List<dynamic>?) ?? [];
      final currentExtraApps = currentExtra.map((e) => e['app'] as String).toSet();
      final newExtraApps = _extraAppSelections.keys.toSet();

      for (final removedApp in currentExtraApps.difference(newExtraApps)) {
        await authService.removeExtraApp(
          token: token,
          userId: userId,
          app: removedApp,
        );
      }
      for (final addedApp in newExtraApps.difference(currentExtraApps)) {
        final roleForApp = _extraAppSelections[addedApp] ?? 'tracker_admin';
        await authService.addExtraApp(
          token: token,
          userId: userId,
          app: addedApp,
          role: roleForApp,
        );
      }

      // Retornar o mapa de dados atualizado para atualizar a tela de detalhes
      final updatedExtraApps = _extraAppSelections.entries.map((e) => {
        'app': e.key,
        'role': e.value,
      }).toList();

      final updatedMap = Map<String, dynamic>.from(widget.userData);
      updatedMap['email'] = _emailController.text.trim();
      updatedMap['username'] = _usernameController.text.trim();
      updatedMap['role'] = _selectedRole;
      updatedMap['organization_slug'] = _orgSlugController.text.trim().isEmpty ? null : _orgSlugController.text.trim();
      updatedMap['active'] = _isActive;
      updatedMap['extra_apps'] = updatedExtraApps;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Usuário atualizado com sucesso!')),
        );
        context.pop(updatedMap); // Retorna o mapa de dados atualizado
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar usuário: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final prodColor = _getProductColor();
    final roles = _getRoleOptions();
    
    final permissions = getPermissions(ref.watch(currentUserProvider)?.email);

    bool isAppAllowed(String app) {
      if (permissions.hasFullAdmin) return true;
      String checkKey = app;
      if (app == 'tracker') checkKey = 'guardian';
      if (app == 'flowos') checkKey = 'flowos_admin';
      return permissions.allowedProductIds.contains(checkKey);
    }

    final extraAppOptions = [
      {'app': 'barberflow', 'label': 'BarberFlow', 'icon': Icons.content_cut_rounded, 'color': const Color(0xFF3B82F6),
       'defaultRole': 'barber_admin'},
      {'app': 'grillflow',  'label': 'GrillFlow',  'icon': Icons.restaurant_rounded,   'color': const Color(0xFFEC4899),
       'defaultRole': 'grill_admin'},
      {'app': 'tracker',    'label': 'Guardian',   'icon': Icons.gps_fixed_rounded,     'color': const Color(0xFF10B981),
       'defaultRole': 'tracker_admin'},
      {'app': 'fitflow',    'label': 'FitFlow',    'icon': Icons.fitness_center_rounded,'color': const Color(0xFF00F0FF),
       'defaultRole': 'fitflow_admin'},
      {'app': 'alinhamento', 'label': 'Triforce', 'icon': Icons.auto_awesome_rounded, 'color': const Color(0xFF8B5CF6),
       'defaultRole': 'alinhamento_admin'},
      {'app': 'flowos',    'label': 'FGA OS',     'icon': Icons.hub_rounded,           'color': const Color(0xFFA855F7),
       'defaultRole': 'flowos_admin'},
    ];

    final allowedExtraAppOptions = extraAppOptions.where((opt) {
      final appName = opt['app'] as String;
      if (appName == widget.productId) return false;
      return isAppAllowed(appName);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF06070D),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => context.pop(),
        ),
        title: FlowAppBarTitle(
          title: 'Editar Usuário',
          icon: Icons.edit_outlined,
          gradientColors: [prodColor, prodColor.withOpacity(0.5)],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- FORMULÁRIO (GLASSMORPHISM) ---
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.02),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.5),
                    ),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _emailController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: 'E-mail',
                            labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                            prefixIcon: const Icon(Icons.email_outlined, color: FlowTheme.textSecondary),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.05),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: prodColor),
                            ),
                          ),
                            validator: (val) => validateEmail(
                              val,
                              emptyMessage: 'E-mail é obrigatório',
                            ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _usernameController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: 'Nome de Usuário',
                            labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                            prefixIcon: const Icon(Icons.person_outline, color: FlowTheme.textSecondary),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.05),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: prodColor),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) return 'Nome é obrigatório';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: 'Nova Senha (deixe em branco para manter)',
                            labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                            prefixIcon: const Icon(Icons.lock_outline, color: FlowTheme.textSecondary),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.05),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: prodColor),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: _selectedRole,
                          dropdownColor: const Color(0xFF16161C),
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: 'Nível de Acesso',
                            labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                            prefixIcon: const Icon(Icons.admin_panel_settings_outlined, color: FlowTheme.textSecondary),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.05),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: prodColor),
                            ),
                          ),
                          items: roles.entries.map((e) {
                            return DropdownMenuItem<String>(
                              value: e.key,
                              child: Text(e.value),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedRole = val;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        if (widget.productId != 'guardian' && widget.productId != 'tracker')
                          TextFormField(
                            controller: _orgSlugController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Slug da Organização (ex: barbearia-do-bairro)',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.business, color: FlowTheme.textSecondary),
                              filled: true,
                              fillColor: Colors.white.withOpacity(0.05),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: prodColor),
                              ),
                            ),
                          ),
                        if (widget.productId == 'barberflow') ...[
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            value: _selectedPlanStr,
                            dropdownColor: const Color(0xFF16161C),
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Plano do Usuário (Agenda OS)',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.stars, color: FlowTheme.textSecondary),
                              filled: true,
                              fillColor: Colors.white.withOpacity(0.05),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: prodColor),
                              ),
                            ),
                            items: const [
                              DropdownMenuItem<String>(
                                value: 'AgendaOsPlan.appointmentsOnly',
                                child: Text('Plano Básico (Apenas Agendamentos)'),
                              ),
                              DropdownMenuItem<String>(
                                value: 'AgendaOsPlan.allAccess',
                                child: Text('Plano Premium (Acesso Total)'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedPlanStr = val;
                                });
                              }
                            },
                          ),
                        ],
                        const SizedBox(height: 16),
                        SwitchListTile(
                          title: const Text('Status da Conta Ativa', style: TextStyle(color: Colors.white, fontSize: 15)),
                          subtitle: const Text('Se inativo, o usuário não conseguirá logar.', style: TextStyle(color: FlowTheme.textSecondary, fontSize: 12)),
                          value: _isActive,
                          activeColor: prodColor,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (val) {
                            setState(() {
                              _isActive = val;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // --- ACESSOS EXTRAS ---
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.02),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withOpacity(0.06), width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.extension_rounded, color: prodColor, size: 18),
                            const SizedBox(width: 8),
                            const Text(
                              'Acessos Extras',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Permite que este usuário acesse outros produtos do ecossistema utilizando a mesma senha.',
                          style: TextStyle(color: FlowTheme.textSecondary, fontSize: 12),
                        ),
                        const SizedBox(height: 16),
                        ...allowedExtraAppOptions.map((opt) {
                          final appName = opt['app'] as String;
                          final label = opt['label'] as String;
                          final icon = opt['icon'] as IconData;
                          final appColor = opt['color'] as Color;
                          final isSelected = _extraAppSelections.containsKey(appName);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: CheckboxListTile(
                              title: Row(
                                  children: [
                                    Icon(icon, color: isSelected ? appColor : Colors.white24, size: 18),
                                    const SizedBox(width: 10),
                                    Text(label, style: TextStyle(color: isSelected ? Colors.white : Colors.white60, fontSize: 14, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                                  ],
                                ),
                              value: isSelected,
                              activeColor: appColor,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (val) {
                                setState(() {
                                  if (val == true) {
                                    _extraAppSelections[appName] = opt['defaultRole'] as String;
                                  } else {
                                    _extraAppSelections.remove(appName);
                                  }
                                });
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // --- BOTÕES DE AÇÃO ---
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => context.pop(),
                    child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 16),
                  TouchScaleEffect(
                    onTap: _isSaving ? null : _handleSave,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      decoration: BoxDecoration(
                        color: prodColor,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: prodColor.withOpacity(0.3),
                            blurRadius: 10,
                            spreadRadius: 1,
                          )
                        ],
                      ),
                      child: _isSaving
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                          : const Text(
                              'Salvar Alterações',
                              style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
