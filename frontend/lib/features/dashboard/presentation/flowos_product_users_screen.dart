import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import 'agenda_os_plans_provider.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/utils/url_helper.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductUsersScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSProductUsersScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSProductUsersScreen> createState() => _FlowOSProductUsersScreenState();
}

class _FlowOSProductUsersScreenState extends ConsumerState<FlowOSProductUsersScreen> {
  List<dynamic> _users = [];
  Map<String, String> _userPlans = {}; // email -> plan string
  bool _isLoading = false;
  String? _errorMessage;

  String get _backendApp {
    return widget.productId == 'guardian' ? 'tracker' : widget.productId;
  }

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      
      final authService = ref.read(authServiceProvider);
      final result = await authService.getUsers(token: token, app: _backendApp);
      
      final Map<String, String> userPlans = {};
      for (var u in result) {
        final email = u['email'] as String?;
        if (email != null) {
          final planKey = 'agenda_os_active_plan_${email.toLowerCase().trim()}';
          final plan = prefs.getString(planKey) ?? 'AgendaOsPlan.allAccess';
          userPlans[email.toLowerCase().trim()] = plan;
        }
      }
      
      setState(() {
        _users = result;
        _userPlans = userPlans;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteUser(int id) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      
      final authService = ref.read(authServiceProvider);
      await authService.deleteUser(token: token, id: id);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Usuário excluído com sucesso!')),
        );
      }
      _fetchUsers();
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir usuário: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Map<String, String> _getRoleOptions() {
    if (widget.productId == 'barberflow') {
      return {
        'barber_admin': 'Administrador',
        'barber': 'Barbeiro',
        'barber_receptionist': 'Recepcionista',
      };
    } else if (widget.productId == 'grillflow') {
      return {
        'grill_admin': 'Administrador',
        'grill_garcom': 'Garçom',
        'grill_cozinheiro': 'Cozinheiro',
        'grill_caixa': 'Caixa',
      };
    } else {
      // guardian / tracker
      return {
        'tracker_admin': 'Administrador',
        'tracker_user': 'Usuário de Rastreamento',
      };
    }
  }

  String _getRoleLabel(String roleKey) {
    final roles = _getRoleOptions();
    return roles[roleKey] ?? roleKey;
  }

  void _confirmDeleteUser(int id, String email) {
    showDialog(
      context: context,
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: AlertDialog(
            backgroundColor: const Color(0xFF16161C),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Colors.white10),
            ),
            title: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 28),
                SizedBox(width: 10),
                Text('Confirmar Exclusão', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Text(
              'Tem certeza de que deseja excluir permanentemente o usuário "$email"? Esta ação também removerá os dados vinculados deste usuário nas tabelas específicas do aplicativo.',
              style: const TextStyle(color: textSecondary, fontSize: 14, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar', style: TextStyle(color: textSecondary)),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _deleteUser(id);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showUserFormDialog({Map<String, dynamic>? user}) async {
    final isEdit = user != null;
    
    String selectedPlanStr = 'AgendaOsPlan.allAccess';
    if (widget.productId == 'barberflow') {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (isEdit && user['email'] != null) {
          final planKey = 'agenda_os_active_plan_${user['email'].toString().toLowerCase().trim()}';
          selectedPlanStr = prefs.getString(planKey) ?? 'AgendaOsPlan.allAccess';
        }
      } catch (_) {}
    }

    final formKey = GlobalKey<FormState>();
    final emailController = TextEditingController(text: isEdit ? user['email'] : '');
    final usernameController = TextEditingController(text: isEdit ? user['username'] : '');
    final passwordController = TextEditingController();
    final orgSlugController = TextEditingController(text: isEdit ? user['organization_slug'] : '');
    
    final roles = _getRoleOptions();
    String selectedRole = isEdit && roles.containsKey(user['role'])
        ? user['role']
        : roles.keys.first;

    bool isActive = isEdit ? (user['active'] ?? true) : true;
    bool isSaving = false;

    final plateController = TextEditingController();
    final brandController = TextEditingController();
    final modelController = TextEditingController();
    final yearController = TextEditingController(text: DateTime.now().year.toString());
    final colorController = TextEditingController();
    bool cadastrarMoto = false;
    String? vehicleImageUrl;
    bool isUploadingImage = false;

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final Color prodColor = widget.productData?['color'] ?? Colors.blueAccent;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: AlertDialog(
                backgroundColor: const Color(0xFF16161C),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: prodColor.withValues(alpha: 0.2)),
                ),
                title: Row(
                  children: [
                    Icon(isEdit ? Icons.edit : Icons.person_add, color: prodColor, size: 28),
                    const SizedBox(width: 10),
                    Text(
                      isEdit ? 'Editar Usuário' : 'Novo Usuário',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                content: SizedBox(
                  width: 500,
                  child: SingleChildScrollView(
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          // Username field
                          TextFormField(
                            controller: usernameController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Nome de Usuário (Username)',
                              labelStyle: const TextStyle(color: textSecondary),
                              prefixIcon: const Icon(Icons.account_circle, color: textSecondary),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: prodColor),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.redAccent),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.redAccent),
                              ),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Nome de usuário é obrigatório';
                              }
                              if (val.trim().contains(' ')) {
                                return 'Não deve conter espaços';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          // Email field
                          TextFormField(
                            controller: emailController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'E-mail',
                              labelStyle: const TextStyle(color: textSecondary),
                              prefixIcon: const Icon(Icons.email, color: textSecondary),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: prodColor),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.redAccent),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.redAccent),
                              ),
                            ),
                            keyboardType: TextInputType.emailAddress,
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'E-mail é obrigatório';
                              }
                              if (!val.contains('@') || !val.contains('.')) {
                                return 'Insira um e-mail válido';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          // Password field
                          TextFormField(
                            controller: passwordController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: isEdit ? 'Nova Senha (deixe em branco para manter)' : 'Senha',
                              labelStyle: const TextStyle(color: textSecondary),
                              prefixIcon: const Icon(Icons.lock, color: textSecondary),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: prodColor),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.redAccent),
                              ),
                              focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.redAccent),
                              ),
                            ),
                            obscureText: true,
                            validator: (val) {
                              if (!isEdit && (val == null || val.trim().isEmpty)) {
                                return 'Senha é obrigatória para novas contas';
                              }
                              if (val != null && val.isNotEmpty && val.length < 6) {
                                return 'A senha deve ter no mínimo 6 caracteres';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          // Role Select field
                          DropdownButtonFormField<String>(
                            value: selectedRole,
                            dropdownColor: const Color(0xFF16161C),
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Função (Role)',
                              labelStyle: const TextStyle(color: textSecondary),
                              prefixIcon: const Icon(Icons.admin_panel_settings, color: textSecondary),
                              filled: true,
                              fillColor: Colors.white.withValues(alpha: 0.05),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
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
                                setDialogState(() {
                                  selectedRole = val;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                          // Organization Slug (if barberflow or grillflow)
                          if (widget.productId != 'guardian')
                            TextFormField(
                              controller: orgSlugController,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Slug da Organização (ex: barbearia-do-bairro)',
                                labelStyle: const TextStyle(color: textSecondary),
                                prefixIcon: const Icon(Icons.business, color: textSecondary),
                                filled: true,
                                fillColor: Colors.white.withValues(alpha: 0.05),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: prodColor),
                                ),
                              ),
                            ),
                          // Plano do Usuário (somente se for barberflow/Agenda OS)
                          if (widget.productId == 'barberflow') ...[
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              value: selectedPlanStr,
                              dropdownColor: const Color(0xFF16161C),
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Plano do Usuário (Agenda OS)',
                                labelStyle: const TextStyle(color: textSecondary),
                                prefixIcon: const Icon(Icons.stars, color: textSecondary),
                                filled: true,
                                fillColor: Colors.white.withValues(alpha: 0.05),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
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
                                  setDialogState(() {
                                    selectedPlanStr = val;
                                  });
                                }
                              },
                            ),
                          ],
                          // Switch for Active (edit only)
                          if (isEdit) ...[
                            const SizedBox(height: 16),
                            SwitchListTile(
                              title: const Text('Status da Conta Ativa', style: TextStyle(color: Colors.white, fontSize: 15)),
                              subtitle: const Text('Se inativo, o usuário não conseguirá logar.', style: TextStyle(color: textSecondary, fontSize: 12)),
                              value: isActive,
                              activeColor: prodColor,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (val) {
                                setDialogState(() {
                                  isActive = val;
                                });
                              },
                            ),
                          ],
                          if (widget.productId == 'guardian' && !isEdit) ...[
                            const SizedBox(height: 16),
                            SwitchListTile(
                              title: const Text('Cadastrar Moto', style: TextStyle(color: Colors.white, fontSize: 15)),
                              subtitle: const Text('Cadastra e vincula uma moto a este usuário', style: TextStyle(color: textSecondary, fontSize: 12)),
                              value: cadastrarMoto,
                              activeColor: prodColor,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (val) {
                                setDialogState(() {
                                  cadastrarMoto = val;
                                });
                              },
                            ),
                            if (cadastrarMoto) ...[
                              const SizedBox(height: 16),
                              const Divider(color: Colors.white10, height: 1),
                              const SizedBox(height: 16),
                              const Text(
                                'Dados da Moto',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                              const SizedBox(height: 12),
                              Center(
                                child: Stack(
                                  children: [
                                    Container(
                                      width: 140,
                                      height: 100,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0B0C10),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: prodColor.withValues(alpha: 0.3),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(14),
                                        child: isUploadingImage
                                            ? const Center(
                                                child: CircularProgressIndicator(
                                                  color: Color(0xFF00E5FF),
                                                ),
                                              )
                                            : vehicleImageUrl != null && vehicleImageUrl!.isNotEmpty
                                                ? Image.network(
                                                    vehicleImageUrl!,
                                                    fit: BoxFit.contain,
                                                    errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, color: textSecondary),
                                                  )
                                                : const Center(
                                                    child: Icon(Icons.motorcycle_rounded, color: textSecondary, size: 40),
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
                                          onTap: isUploadingImage
                                              ? null
                                              : () async {
                                                  setDialogState(() {
                                                    isUploadingImage = true;
                                                  });
                                                  try {
                                                    final picker = ImagePicker();
                                                    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                                                    if (image == null) {
                                                      setDialogState(() {
                                                        isUploadingImage = false;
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
                                                    setDialogState(() {
                                                      vehicleImageUrl = uploadedUrl;
                                                      isUploadingImage = false;
                                                    });
                                                  } catch (e) {
                                                    setDialogState(() {
                                                      isUploadingImage = false;
                                                    });
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(context).showSnackBar(
                                                        SnackBar(
                                                          content: Text('Erro ao carregar imagem: $e'),
                                                          backgroundColor: Colors.redAccent,
                                                        ),
                                                      );
                                                    }
                                                  }
                                                },
                                          customBorder: const CircleBorder(),
                                          child: const Padding(
                                            padding: EdgeInsets.all(8.0),
                                            child: Icon(
                                              Icons.camera_alt_rounded,
                                              size: 18,
                                              color: Colors.black,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              // Placa
                              TextFormField(
                                controller: plateController,
                                style: const TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  labelText: 'Placa (ex: ABC1D23)',
                                  labelStyle: const TextStyle(color: textSecondary),
                                  prefixIcon: const Icon(Icons.pin, color: textSecondary),
                                  filled: true,
                                  fillColor: Colors.white.withValues(alpha: 0.05),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(color: prodColor),
                                  ),
                                  errorBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Colors.redAccent),
                                  ),
                                  focusedErrorBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(color: Colors.redAccent),
                                  ),
                                ),
                                textCapitalization: TextCapitalization.characters,
                                validator: (val) {
                                  if (cadastrarMoto && (val == null || val.trim().isEmpty)) {
                                    return 'A placa é obrigatória';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              // Marca e Modelo
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: brandController,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: InputDecoration(
                                        labelText: 'Marca (ex: Honda)',
                                        labelStyle: const TextStyle(color: textSecondary),
                                        prefixIcon: const Icon(Icons.branding_watermark, color: textSecondary),
                                        filled: true,
                                        fillColor: Colors.white.withValues(alpha: 0.05),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(color: prodColor),
                                        ),
                                        errorBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Colors.redAccent),
                                        ),
                                        focusedErrorBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Colors.redAccent),
                                        ),
                                      ),
                                      validator: (val) {
                                        if (cadastrarMoto && (val == null || val.trim().isEmpty)) {
                                          return 'Obrigatório';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: modelController,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: InputDecoration(
                                        labelText: 'Modelo (ex: CG 160)',
                                        labelStyle: const TextStyle(color: textSecondary),
                                        prefixIcon: const Icon(Icons.motorcycle, color: textSecondary),
                                        filled: true,
                                        fillColor: Colors.white.withValues(alpha: 0.05),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(color: prodColor),
                                        ),
                                        errorBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Colors.redAccent),
                                        ),
                                        focusedErrorBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Colors.redAccent),
                                        ),
                                      ),
                                      validator: (val) {
                                        if (cadastrarMoto && (val == null || val.trim().isEmpty)) {
                                          return 'Obrigatório';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              // Ano e Cor
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: yearController,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: InputDecoration(
                                        labelText: 'Ano',
                                        labelStyle: const TextStyle(color: textSecondary),
                                        prefixIcon: const Icon(Icons.calendar_today, color: textSecondary),
                                        filled: true,
                                        fillColor: Colors.white.withValues(alpha: 0.05),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(color: prodColor),
                                        ),
                                        errorBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Colors.redAccent),
                                        ),
                                        focusedErrorBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: const BorderSide(color: Colors.redAccent),
                                        ),
                                      ),
                                      keyboardType: TextInputType.number,
                                      validator: (val) {
                                        if (cadastrarMoto) {
                                          if (val == null || val.trim().isEmpty) {
                                            return 'Obrigatório';
                                          }
                                          if (int.tryParse(val) == null) {
                                            return 'Ano inválido';
                                          }
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: colorController,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: InputDecoration(
                                        labelText: 'Cor',
                                        labelStyle: const TextStyle(color: textSecondary),
                                        prefixIcon: const Icon(Icons.palette, color: textSecondary),
                                        filled: true,
                                        fillColor: Colors.white.withValues(alpha: 0.05),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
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
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: isSaving ? null : () => Navigator.pop(context),
                    child: const Text('Cancelar', style: TextStyle(color: textSecondary)),
                  ),
                  ElevatedButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            if (formKey.currentState?.validate() ?? false) {
                              setDialogState(() {
                                isSaving = true;
                              });

                              try {
                                final prefs = await SharedPreferences.getInstance();
                                final token = prefs.getString('auth_jwt_token') ?? '';
                                final authService = ref.read(authServiceProvider);

                                if (isEdit) {
                                  await authService.updateUser(
                                    token: token,
                                    id: user['id'],
                                    email: emailController.text,
                                    username: usernameController.text,
                                    role: selectedRole,
                                    organizationSlug: orgSlugController.text.trim().isEmpty ? null : orgSlugController.text.trim(),
                                    active: isActive,
                                    password: passwordController.text.isEmpty ? null : passwordController.text,
                                  );

                                  if (widget.productId == 'barberflow') {
                                    final prefs = await SharedPreferences.getInstance();
                                    final planKey = 'agenda_os_active_plan_${emailController.text.toLowerCase().trim()}';
                                    await prefs.setString(planKey, selectedPlanStr);

                                    // Atualiza o provider localmente se o usuário editado for o logado
                                    final currentUser = ref.read(currentUserProvider);
                                    if (currentUser != null && currentUser.email.toLowerCase().trim() == emailController.text.toLowerCase().trim()) {
                                      final planVal = selectedPlanStr == 'AgendaOsPlan.appointmentsOnly' 
                                          ? AgendaOsPlan.appointmentsOnly 
                                          : AgendaOsPlan.allAccess;
                                      ref.read(agendaOsPlanProvider.notifier).setPlan(planVal);
                                    }
                                  }
                                } else {
                                  await authService.createUser(
                                    token: token,
                                    email: emailController.text,
                                    password: passwordController.text,
                                    role: selectedRole,
                                    username: usernameController.text,
                                    organizationSlug: orgSlugController.text.trim().isEmpty ? null : orgSlugController.text.trim(),
                                  );

                                  if (widget.productId == 'barberflow') {
                                    final prefs = await SharedPreferences.getInstance();
                                    final planKey = 'agenda_os_active_plan_${emailController.text.toLowerCase().trim()}';
                                    await prefs.setString(planKey, selectedPlanStr);
                                  }
                                }

                                  if (widget.productId == 'guardian' && cadastrarMoto) {
                                    final convex = ref.read(convexClientProvider);
                                    
                                    // 1. Cria o cliente no Convex
                                    final newClientId = await convex.mutation('gt_clients:create', {
                                      'name': usernameController.text.trim(),
                                      'email': emailController.text.trim(),
                                      'document': '',
                                      'phone': '',
                                      'notes': 'Criado via painel FlowOS junto com o veículo',
                                    });

                                    if (newClientId != null) {
                                      // 2. Cria o veículo e vincula ao cliente
                                      await convex.mutation('gt_vehicles:create', {
                                        'plate': plateController.text.trim().toUpperCase(),
                                        'brand': brandController.text.trim(),
                                        'model': modelController.text.trim(),
                                        'year': int.tryParse(yearController.text.trim()) ?? DateTime.now().year,
                                        'vehicleType': 'motorcycle',
                                        'clientId': newClientId,
                                        'color': colorController.text.trim(),
                                        'imageUrl': vehicleImageUrl,
                                      });
                                    }
                                  }
                                

                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isEdit
                                            ? 'Usuário atualizado com sucesso!'
                                            : 'Usuário cadastrado com sucesso!',
                                      ),
                                    ),
                                  );
                                  Navigator.pop(context);
                                }
                                _fetchUsers();
                              } catch (e) {
                                setDialogState(() {
                                  isSaving = false;
                                });
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Erro ao salvar: $e'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: prodColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            isEdit ? 'Salvar' : 'Cadastrar',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String productName = widget.productData?['name'] ?? 'Produto';
    final Color color = widget.productData?['color'] ?? Colors.blueAccent;
    final IconData icon = widget.productData?['icon'] ?? Icons.apps;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Usuários — $productName',
          icon: Icons.people_alt_rounded,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.person_add, color: color),
              onPressed: () => _showUserFormDialog(),
              tooltip: 'Adicionar Usuário',
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : _errorMessage != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                            const SizedBox(height: 16),
                            Text(
                              'Erro ao carregar usuários: $_errorMessage',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.redAccent, fontSize: 16),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _fetchUsers,
                              style: ElevatedButton.styleFrom(backgroundColor: color),
                              child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white)),
                            )
                          ],
                        ),
                      ),
                    )
                  : _users.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.people_outline, size: 64, color: color.withValues(alpha: 0.4)),
                              const SizedBox(height: 16),
                              const Text(
                                'Nenhum usuário cadastrado neste app.',
                                style: TextStyle(color: textSecondary, fontSize: 16),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: () => _showUserFormDialog(),
                                style: ElevatedButton.styleFrom(backgroundColor: color),
                                child: const Text('Cadastrar Primeiro Usuário', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: surfaceColor.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(icon, color: color, size: 24),
                                        const SizedBox(width: 10),
                                        Text(
                                          'Gerenciamento de Contas ($productName)',
                                          style: const TextStyle(
                                            color: textPrimary,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Abaixo estão listadas todas as credenciais de login associadas a este aplicativo no banco de dados central.',
                                      style: TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
                                    ),
                                    const SizedBox(height: 24),
                                    
                                    ListView.separated(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      itemCount: _users.length,
                                      separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
                                      itemBuilder: (context, index) {
                                        final user = _users[index];
                                        final isActive = user['active'] ?? true;
                                        final isFlowOsAdmin = user['role'] == 'flowos_admin';

                                        return Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 12.0),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 48,
                                                height: 48,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: color.withValues(alpha: 0.3),
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: ClipOval(
                                                  child: user['photo_url'] != null && user['photo_url'].toString().isNotEmpty
                                                      ? Image.network(
                                                          normalizeUrl(user['photo_url']),
                                                          fit: BoxFit.cover,
                                                          errorBuilder: (context, error, stackTrace) => _buildFallbackAvatar(user['username'], color, isFlowOsAdmin),
                                                        )
                                                      : _buildFallbackAvatar(user['username'], color, isFlowOsAdmin),
                                                ),
                                              ),
                                              const SizedBox(width: 16),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Text(
                                                          user['username'] ?? 'sem username',
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: 15,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: isActive 
                                                                ? Colors.green.withValues(alpha: 0.15)
                                                                : Colors.redAccent.withValues(alpha: 0.15),
                                                            borderRadius: BorderRadius.circular(6),
                                                          ),
                                                          child: Text(
                                                            isActive ? 'Ativo' : 'Inativo',
                                                            style: TextStyle(
                                                              color: isActive ? Colors.green : Colors.redAccent,
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      user['email'] ?? '',
                                                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Wrap(
                                                      spacing: 8,
                                                      runSpacing: 4,
                                                      children: [
                                                        Text(
                                                          'Função: ${_getRoleLabel(user['role'] ?? '')}',
                                                          style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 12, fontWeight: FontWeight.w600),
                                                        ),
                                                        if (user['organization_slug'] != null)
                                                          Text(
                                                            '•  Org: ${user['organization_slug']}',
                                                            style: const TextStyle(color: textSecondary, fontSize: 12),
                                                          ),
                                                        if (widget.productId == 'barberflow') ...[
                                                          (() {
                                                            final email = user['email'] as String? ?? '';
                                                            final planStr = _userPlans[email.toLowerCase().trim()] ?? 'AgendaOsPlan.allAccess';
                                                            final isBasicPlan = planStr == 'AgendaOsPlan.appointmentsOnly';
                                                            return Text(
                                                              '•  Plano: ${isBasicPlan ? "Básico" : "Premium"}',
                                                              style: TextStyle(
                                                                color: isBasicPlan ? const Color(0xFF3B82F6) : const Color(0xFFA855F7),
                                                                fontSize: 12,
                                                                fontWeight: FontWeight.bold,
                                                              ),
                                                            );
                                                          })(),
                                                        ],
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  IconButton(
                                                    icon: const Icon(Icons.visibility_outlined, color: textSecondary, size: 20),
                                                    onPressed: () {
                                                      context.pushNamed(
                                                        'admin_product_user_detail',
                                                        pathParameters: {
                                                          'id': widget.productId,
                                                          'userId': user['id'].toString(),
                                                        },
                                                        extra: user,
                                                      );
                                                    },
                                                    tooltip: 'Ver Detalhes',
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(Icons.edit_outlined, color: textSecondary, size: 20),
                                                    onPressed: () => _showUserFormDialog(user: user),
                                                    tooltip: 'Editar Usuário',
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                                    onPressed: () => _confirmDeleteUser(user['id'], user['email']),
                                                    tooltip: 'Excluir Usuário',
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        );
                                      },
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

  Widget _buildFallbackAvatar(String? username, Color color, bool isFlowOsAdmin) {
    final String initial = (username != null && username.isNotEmpty)
        ? username[0].toUpperCase()
        : '?';
    return Container(
      color: color.withValues(alpha: 0.1),
      alignment: Alignment.center,
      child: isFlowOsAdmin
          ? Icon(Icons.admin_panel_settings, color: color, size: 24)
          : Text(
              initial,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
    );
  }
}
