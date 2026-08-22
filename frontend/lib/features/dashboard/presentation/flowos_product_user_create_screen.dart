import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'agenda_os_plans_provider.dart';

class FlowOSProductUserCreateScreen extends ConsumerStatefulWidget {
  final String productId;

  const FlowOSProductUserCreateScreen({
    super.key,
    required this.productId,
  });

  @override
  ConsumerState<FlowOSProductUserCreateScreen> createState() => _FlowOSProductUserCreateScreenState();
}

class _FlowOSProductUserCreateScreenState extends ConsumerState<FlowOSProductUserCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _orgSlugController = TextEditingController();
  final _orgNameController = TextEditingController();

  // Campos do cliente (só para guardian/tracker)
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  // Campos do veículo (só para guardian/tracker)
  final _plateController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _yearController = TextEditingController(text: DateTime.now().year.toString());
  final _colorController = TextEditingController();

  String? _selectedProductId;
  String _selectedRole = '';
  String _selectedPlanStr = 'AgendaOsPlan.allAccess';
  String? _vehicleImageUrl;
  bool _isUploadingImage = false;
  bool _isSaving = false;
  int _currentStep = 0;

  // Campos do rastreador (só para guardian/tracker)
  final _imeiController = TextEditingController();
  final _simController = TextEditingController();
  final _trackerModelController = TextEditingController(text: 'J16');

  // Campos do FitFlow
  bool _criarOrgFitflow = false;
  String _selectedSegment = 'academia';

  static const Map<String, String> _productLabels = {
    'flowos': 'FlowOS (Administração Geral)',
    'barberflow': 'BarberFlow',
    'grillflow': 'GrillFlow',
    'fitflow': 'FitFlow',
    'guardian': 'Guardian (Rastreamento)',
  };

  @override
  void initState() {
    super.initState();
    final productOpts = _getProductOptions();
    if (widget.productId != 'all' && productOpts.containsKey(widget.productId)) {
      _selectedProductId = widget.productId;
    } else if (productOpts.length == 1) {
      _selectedProductId = productOpts.keys.first;
    } else {
      _selectedProductId = productOpts.keys.first;
    }
    final roles = _getRoleOptionsFor(_selectedProductId!);
    _selectedRole = roles.keys.first;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _orgSlugController.dispose();
    _orgNameController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _plateController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _colorController.dispose();
    _imeiController.dispose();
    _simController.dispose();
    _trackerModelController.dispose();
    super.dispose();
  }

  Map<String, Map<String, String>> get _roleCatalog => {
        'flowos': {
          'flowos_admin': 'Admin FlowOS',
        },
        'barberflow': {
          'barber_admin': 'Administrador',
          'barber': 'Barbeiro',
          'barber_receptionist': 'Recepcionista',
        },
        'grillflow': {
          'grill_admin': 'Administrador',
          'grill_garcom': 'Garçom',
          'grill_cozinheiro': 'Cozinheiro',
          'grill_caixa': 'Caixa',
        },
        'fitflow': {
          'fitflow_admin': 'Administrador',
          'fitflow_user': 'Aluno/Usuário',
        },
        'guardian': {
          'tracker_admin': 'Administrador',
          'tracker_user': 'Usuário de Rastreamento',
        },
      };

  Map<String, String> _getProductOptions() {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);

    final all = <String, String>{};
    if (permissions.hasFullAdmin) {
      all['flowos'] = _productLabels['flowos']!;
    }

    final candidates = <String>['barberflow', 'grillflow', 'fitflow', 'guardian'];
    for (final p in candidates) {
      final allowed = permissions.hasFullAdmin || permissions.allowedProductIds.contains(p);
      final matches = widget.productId == 'all' ||
          widget.productId == p ||
          (p == 'guardian' && (widget.productId == 'tracker'));
      if (allowed && matches) {
        all[p] = _productLabels[p]!;
      }
    }

    return all;
  }

  Map<String, String> _getRoleOptionsFor(String productId) {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    final baseOptions = _roleCatalog[productId] ?? <String, String>{};

    if (permissions.hasFullAdmin) return baseOptions;

    final filtered = <String, String>{};
    baseOptions.forEach((role, label) {
      bool isAllowed = false;
      for (final allowedProd in permissions.allowedProductIds) {
        if (allowedProd == 'barberflow' && role.startsWith('barber')) isAllowed = true;
        if (allowedProd == 'grillflow' && role.startsWith('grill')) isAllowed = true;
        if (allowedProd == 'fitflow' && role.startsWith('fitflow')) isAllowed = true;
        if (allowedProd == 'guardian' && role.startsWith('tracker')) isAllowed = true;
      }
      if (isAllowed) filtered[role] = label;
    });

    return filtered;
  }

  Color _getProductColor() {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    
    String effectiveProductId = _selectedProductId ?? widget.productId;
    if (effectiveProductId == 'all' && !permissions.hasFullAdmin && permissions.allowedProductIds.length == 1) {
      effectiveProductId = permissions.allowedProductIds.first;
    }

    switch (effectiveProductId) {
      case 'flowos':
        return const Color(0xFFA855F7);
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
    if (_selectedProductId == null || _selectedProductId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione um produto'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    if (_selectedRole.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione um nível de acesso'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      // 1. Se for FitFlow e estiver configurado para criar organização
      if (_selectedProductId == 'fitflow' && _criarOrgFitflow) {
        final convex = ref.read(convexClientProvider);
        await convex.mutation('organizations:create', {
          'name': _orgNameController.text.trim(),
          'slug': _orgSlugController.text.trim().toLowerCase(),
          'businessType': _selectedSegment,
        });
      }

      // 2. Cria o usuário centralizado
      await authService.createUser(
        token: token,
        email: _emailController.text.trim(),
        password: _passwordController.text,
        role: _selectedRole,
        username: _usernameController.text.trim(),
        organizationSlug: _orgSlugController.text.trim().isEmpty ? null : _orgSlugController.text.trim(),
      );

      // 2. Se for BarberFlow, salva o plano ativo
      if (_selectedProductId == 'barberflow') {
        final planKey = 'agenda_os_active_plan_${_emailController.text.toLowerCase().trim()}';
        await prefs.setString(planKey, _selectedPlanStr);
      }

      // 3. Se for Guardian/Tracker, salva o fluxo completo do sentinela
      if (_selectedProductId == 'guardian' || _selectedRole.startsWith('tracker')) {
        final convex = ref.read(convexClientProvider);
        
        // Cria o cliente no Convex
        final newClientId = await convex.mutation('gt_clients:create', {
          'name': _nameController.text.trim().isNotEmpty
              ? _nameController.text.trim()
              : _usernameController.text.trim(),
          'email': _emailController.text.trim(),
          'document': '',
          'phone': _phoneController.text.trim(),
          'notes': 'Criado via painel FlowOS',
        });

        if (newClientId != null) {
          // Cria o veículo vinculado ao cliente
          final newVehicleId = await convex.mutation('gt_vehicles:create', {
            'plate': _plateController.text.trim().toUpperCase(),
            'brand': _brandController.text.trim(),
            'model': _modelController.text.trim(),
            'year': int.tryParse(_yearController.text.trim()) ?? DateTime.now().year,
            'vehicleType': 'motorcycle',
            'clientId': newClientId,
            'color': _colorController.text.trim(),
            'imageUrl': _vehicleImageUrl,
          });

          if (newVehicleId != null) {
            // Cria o rastreador vinculado ao veículo
            await convex.mutation('gt_trackers:create', {
              'imei': _imeiController.text.trim(),
              'simCard': _simController.text.trim(),
              'model': _trackerModelController.text.trim().isEmpty ? 'J16' : _trackerModelController.text.trim(),
              'vehicleId': newVehicleId,
            });
          }
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Usuário cadastrado com sucesso!')),
        );
        context.pop(true); // Retorna verdadeiro para atualizar a lista
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao cadastrar usuário: $e'), backgroundColor: Colors.redAccent),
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
    final productOptions = _getProductOptions();
    final roles = _selectedProductId != null ? _getRoleOptionsFor(_selectedProductId!) : <String, String>{};
    final showProductDropdown = productOptions.length > 1;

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
          title: 'Novo Usuário',
          icon: Icons.person_add_outlined,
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
                        if (_selectedProductId == 'guardian') ...[
                          _buildStepsIndicator(prodColor),
                        ],
                        if (_selectedProductId == 'guardian' && _currentStep == 0) ...[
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
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'E-mail é obrigatório';
                              if (!val.contains('@')) return 'E-mail inválido';
                              return null;
                            },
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
                              labelText: 'Senha de Acesso',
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
                            validator: (val) {
                              if (val == null || val.isEmpty) return 'Senha é obrigatória';
                              if (val.length < 6) return 'Mínimo de 6 caracteres';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _nameController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Nome Completo',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.badge_outlined, color: FlowTheme.textSecondary),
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
                              if (val == null || val.trim().isEmpty) {
                                return 'Nome Completo é obrigatório';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _phoneController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Telefone',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.phone_outlined, color: FlowTheme.textSecondary),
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
                            keyboardType: TextInputType.phone,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Telefone é obrigatório';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          if (showProductDropdown) ...[
                            DropdownButtonFormField<String>(
                              value: _selectedProductId,
                              dropdownColor: const Color(0xFF16161C),
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Produto',
                                labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                                prefixIcon: const Icon(Icons.widgets_outlined, color: FlowTheme.textSecondary),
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
                              items: productOptions.entries.map((e) {
                                return DropdownMenuItem<String>(
                                  value: e.key,
                                  child: Text(e.value),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  final newRoles = _getRoleOptionsFor(val);
                                  setState(() {
                                    _selectedProductId = val;
                                    _selectedRole = newRoles.keys.isNotEmpty ? newRoles.keys.first : '';
                                    _currentStep = 0;
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: 16),
                          ],
                          DropdownButtonFormField<String>(
                            value: roles.containsKey(_selectedRole) ? _selectedRole : (roles.keys.isNotEmpty ? roles.keys.first : null),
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
                        ] else if (_selectedProductId == 'guardian' && _currentStep == 1) ...[
                          Center(
                            child: Stack(
                              children: [
                                Container(
                                  width: 120,
                                  height: 120,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.02),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: prodColor.withOpacity(0.3),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: _isUploadingImage
                                        ? Center(
                                            child: CircularProgressIndicator(color: prodColor),
                                          )
                                        : _vehicleImageUrl != null && _vehicleImageUrl!.isNotEmpty
                                            ? Image.network(
                                                _vehicleImageUrl!,
                                                fit: BoxFit.contain,
                                                errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, color: FlowTheme.textSecondary),
                                              )
                                            : const Center(
                                                child: Icon(Icons.motorcycle_rounded, color: FlowTheme.textSecondary, size: 40),
                                              ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Material(
                                    color: prodColor,
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      onTap: _isUploadingImage
                                          ? null
                                          : () async {
                                              setState(() {
                                                _isUploadingImage = true;
                                              });
                                              try {
                                                final picker = ImagePicker();
                                                final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                                                if (image == null) {
                                                  setState(() {
                                                    _isUploadingImage = false;
                                                  });
                                                  return;
                                                }
                                                final bytes = await image.readAsBytes();
                                                final prefs = await SharedPreferences.getInstance();
                                                final token = prefs.getString('auth_jwt_token') ?? '';
                                                final authService = ref.read(authServiceProvider);
                                                final uploadedUrl = await authService.uploadFile(
                                                  token: token,
                                                  fileBytes: bytes,
                                                  filename: image.name,
                                                );
                                                setState(() {
                                                  _vehicleImageUrl = uploadedUrl;
                                                  _isUploadingImage = false;
                                                });
                                              } catch (e) {
                                                setState(() {
                                                  _isUploadingImage = false;
                                                });
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(content: Text('Erro ao carregar imagem: $e'), backgroundColor: Colors.redAccent),
                                                  );
                                                }
                                              }
                                            },
                                      customBorder: const CircleBorder(),
                                      child: const Padding(
                                        padding: EdgeInsets.all(8.0),
                                        child: Icon(Icons.camera_alt_rounded, size: 18, color: Colors.black),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _plateController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Placa (ex: ABC1D23)',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.pin, color: FlowTheme.textSecondary),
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
                            textCapitalization: TextCapitalization.characters,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Placa é obrigatória';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _brandController,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    labelText: 'Marca (ex: Honda)',
                                    labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                                    prefixIcon: const Icon(Icons.branding_watermark, color: FlowTheme.textSecondary),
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
                                    if (val == null || val.trim().isEmpty) {
                                      return 'Obrigatório';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _modelController,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    labelText: 'Modelo (ex: CG 160)',
                                    labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                                    prefixIcon: const Icon(Icons.motorcycle, color: FlowTheme.textSecondary),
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
                                    if (val == null || val.trim().isEmpty) {
                                      return 'Obrigatório';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _yearController,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    labelText: 'Ano',
                                    labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                                    prefixIcon: const Icon(Icons.calendar_today, color: FlowTheme.textSecondary),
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
                                  keyboardType: TextInputType.number,
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty) return 'Obrigatório';
                                    if (int.tryParse(val) == null) return 'Ano inválido';
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _colorController,
                                  style: const TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    labelText: 'Cor',
                                    labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                                    prefixIcon: const Icon(Icons.palette, color: FlowTheme.textSecondary),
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
                              ),
                            ],
                          ),
                        ] else if (_selectedProductId == 'guardian' && _currentStep == 2) ...[
                          TextFormField(
                            controller: _imeiController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'IMEI do Rastreador',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.fingerprint, color: FlowTheme.textSecondary),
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
                            keyboardType: TextInputType.number,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'IMEI é obrigatório';
                              }
                              if (val.length < 15) {
                                return 'IMEI deve ter pelo menos 15 dígitos';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _simController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Número do SIM Card (ex: 5511999998888)',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.sim_card_outlined, color: FlowTheme.textSecondary),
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
                            keyboardType: TextInputType.phone,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Número do SIM é obrigatório';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            value: _trackerModelController.text.isNotEmpty ? _trackerModelController.text : 'J16',
                            dropdownColor: const Color(0xFF16161C),
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Modelo do Equipamento',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.settings_input_component_outlined, color: FlowTheme.textSecondary),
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
                                value: 'J16',
                                child: Text('J16 (Padrão)'),
                              ),
                              DropdownMenuItem<String>(
                                value: 'J14',
                                child: Text('J14'),
                              ),
                              DropdownMenuItem<String>(
                                value: 'J15',
                                child: Text('J15'),
                              ),
                              DropdownMenuItem<String>(
                                value: 'GT06',
                                child: Text('GT06'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _trackerModelController.text = val;
                                });
                              }
                            },
                          ),
                        ] else ...[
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
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) return 'E-mail é obrigatório';
                              if (!val.contains('@')) return 'E-mail inválido';
                              return null;
                            },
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
                              labelText: 'Senha de Acesso',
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
                            validator: (val) {
                              if (val == null || val.isEmpty) return 'Senha é obrigatória';
                              if (val.length < 6) return 'Mínimo de 6 caracteres';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          if (showProductDropdown) ...[
                            DropdownButtonFormField<String>(
                              value: _selectedProductId,
                              dropdownColor: const Color(0xFF16161C),
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Produto',
                                labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                                prefixIcon: const Icon(Icons.widgets_outlined, color: FlowTheme.textSecondary),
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
                              items: productOptions.entries.map((e) {
                                return DropdownMenuItem<String>(
                                  value: e.key,
                                  child: Text(e.value),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  final newRoles = _getRoleOptionsFor(val);
                                  setState(() {
                                    _selectedProductId = val;
                                    _selectedRole = newRoles.keys.isNotEmpty ? newRoles.keys.first : '';
                                    _currentStep = 0;
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: 16),
                          ],
                          DropdownButtonFormField<String>(
                            value: roles.containsKey(_selectedRole) ? _selectedRole : (roles.keys.isNotEmpty ? roles.keys.first : null),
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
                          if (_selectedProductId == 'fitflow') ...[
                            SwitchListTile(
                              title: const Text(
                                'Criar Nova Organização',
                                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              subtitle: const Text(
                                'Cria a organização correspondente no banco de dados do FitFlow',
                                style: TextStyle(color: FlowTheme.textSecondary, fontSize: 12),
                              ),
                              value: _criarOrgFitflow,
                              activeColor: prodColor,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (val) {
                                setState(() {
                                  _criarOrgFitflow = val;
                                });
                              },
                            ),
                            const SizedBox(height: 16),
                            if (_criarOrgFitflow) ...[
                              TextFormField(
                                controller: _orgNameController,
                                style: const TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  labelText: 'Nome da Organização (ex: CT Fight & Fitness)',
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
                                validator: (val) {
                                  if (_criarOrgFitflow && (val == null || val.trim().isEmpty)) {
                                    return 'Nome da organização é obrigatório';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                            ],
                          ],
                          TextFormField(
                            controller: _orgSlugController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Slug da Organização (ex: barbearia-do-bairro)',
                              labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                              prefixIcon: const Icon(Icons.link, color: FlowTheme.textSecondary),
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
                              if (val == null || val.trim().isEmpty) {
                                return 'Slug da organização é obrigatório';
                              }
                              return null;
                            },
                          ),
                          if (_selectedProductId == 'fitflow' && _criarOrgFitflow) ...[
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              value: _selectedSegment,
                              dropdownColor: const Color(0xFF16161C),
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Segmento do FitFlow',
                                labelStyle: const TextStyle(color: FlowTheme.textSecondary),
                                prefixIcon: const Icon(Icons.fitness_center_outlined, color: FlowTheme.textSecondary),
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
                                  value: 'academia',
                                  child: Text('Musculação / Academia'),
                                ),
                                DropdownMenuItem<String>(
                                  value: 'martial_arts',
                                  child: Text('Artes Marciais / CT'),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _selectedSegment = val;
                                  });
                                }
                              },
                            ),
                          ],
                          if (_selectedProductId == 'barberflow') ...[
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
                        ],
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
                  if (_selectedProductId == 'guardian' && _currentStep > 0) ...[
                    TextButton(
                      onPressed: _isSaving ? null : () => setState(() => _currentStep--),
                      child: const Text('Voltar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 16),
                  ],
                  TextButton(
                    onPressed: _isSaving ? null : () => context.pop(),
                    child: const Text('Cancelar', style: TextStyle(color: FlowTheme.textSecondary, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 16),
                  TouchScaleEffect(
                    onTap: _isSaving ? null : _handleStepNavigation,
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
                          : Text(
                              _getButtonLabel(),
                              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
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

  // --- WIDGET INDICADOR DE PROGRESSO DO CADASTRO EM ETAPAS (WIZARD) ---
  Widget _buildStepsIndicator(Color activeColor) {
    if (_selectedProductId != 'guardian') return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.015),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.04), width: 1.2),
      ),
      child: Row(
        children: [
          _buildStepItem(0, 'Usuário', Icons.person_outline, activeColor),
          _buildStepDivider(0, activeColor),
          _buildStepItem(1, 'Veículo', Icons.motorcycle_rounded, activeColor),
          _buildStepDivider(1, activeColor),
          _buildStepItem(2, 'Rastreador', Icons.router_outlined, activeColor),
        ],
      ),
    );
  }

  Widget _buildStepItem(int step, String title, IconData icon, Color activeColor) {
    final isSelected = _currentStep == step;
    final isCompleted = _currentStep > step;
    
    final color = isSelected 
        ? activeColor 
        : (isCompleted ? activeColor.withOpacity(0.7) : FlowTheme.textSecondary.withOpacity(0.6));

    return Expanded(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected ? activeColor.withOpacity(0.12) : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                color: color,
                width: isSelected ? 2.2 : 1.2,
              ),
            ),
            child: Icon(
              isCompleted ? Icons.check : icon,
              color: color,
              size: 16,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: color,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepDivider(int step, Color activeColor) {
    final isCompleted = _currentStep > step;
    return Container(
      width: 32,
      height: 1.5,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: isCompleted ? activeColor.withOpacity(0.7) : Colors.white10,
    );
  }

  String _getButtonLabel() {
    if (_selectedProductId != 'guardian') return 'Cadastrar Usuário';
    if (_currentStep == 0) return 'Próximo: Veículo';
    if (_currentStep == 1) return 'Próximo: Rastreador';
    return 'Concluir Cadastro';
  }

  void _handleStepNavigation() {
    if (_selectedProductId != 'guardian') {
      _handleSave();
      return;
    }

    if (_currentStep == 0) {
      if (_formKey.currentState!.validate()) {
        setState(() => _currentStep = 1);
      }
    } else if (_currentStep == 1) {
      if (_formKey.currentState!.validate()) {
        setState(() => _currentStep = 2);
      }
    } else {
      _handleSave();
    }
  }
}
