import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';

class FgaPermissionsManagementScreen extends ConsumerStatefulWidget {
  const FgaPermissionsManagementScreen({super.key});

  @override
  ConsumerState<FgaPermissionsManagementScreen> createState() => _FgaPermissionsManagementScreenState();
}

class _FgaPermissionsManagementScreenState extends ConsumerState<FgaPermissionsManagementScreen> {
  List<dynamic> _users = [];
  List<Map<String, dynamic>> _permissionsList = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      
      final authService = ref.read(authServiceProvider);
      
      // Busca todos os usuários
      final usersRes = await authService.getUsers(token: token);
      
      // Busca todas as permissões cadastradas no banco
      final permsRes = await authService.getFgaPermissions(token: token);

      setState(() {
        _users = usersRes;
        _permissionsList = permsRes;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  List<dynamic> get _filteredUsers {
    if (_searchQuery.isEmpty) return _users;
    final q = _searchQuery.toLowerCase();
    return _users.where((u) {
      final username = (u['username'] ?? '').toString().toLowerCase();
      final email = (u['email'] ?? '').toString().toLowerCase();
      return username.contains(q) || email.contains(q);
    }).toList();
  }

  Map<String, dynamic>? _getPermissionsForEmail(String email) {
    final cleanEmail = email.toLowerCase().trim();
    try {
      return _permissionsList.firstWhere(
        (p) => (p['email'] ?? '').toString().toLowerCase().trim() == cleanEmail,
      );
    } catch (_) {
      return null;
    }
  }

  void _showPermissionsDialog(dynamic user) {
    final email = user['email'] as String;
    final currentPerms = _getPermissionsForEmail(email);

    List<String> allowedProductIds = List<String>.from(currentPerms?['allowedProductIds'] ?? []);
    bool hasVpsMonitor = currentPerms?['hasVpsMonitor'] ?? false;
    bool hasMarketing = currentPerms?['hasMarketing'] ?? false;
    bool hasPlanning = currentPerms?['hasPlanning'] ?? true;
    bool hasFullAdmin = currentPerms?['hasFullAdmin'] ?? false;

    // Se não tiver permissão configurada, tenta obter o padrão estático para preencher os campos inicialmente
    if (currentPerms == null) {
      final staticPerms = getPermissions(email);
      allowedProductIds = List<String>.from(staticPerms.allowedProductIds);
      hasVpsMonitor = staticPerms.hasVpsMonitor;
      hasMarketing = staticPerms.hasMarketing;
      hasPlanning = staticPerms.hasPlanning;
      hasFullAdmin = staticPerms.hasFullAdmin;
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: AlertDialog(
                backgroundColor: const Color(0xFF0C0E17),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: Colors.white.withOpacity(0.08)),
                ),
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user['username'] ?? 'Configurar Permissões',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Produtos Permitidos',
                        style: TextStyle(color: Colors.purpleAccent, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        title: const Text('BarberFlow', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: allowedProductIds.contains('barberflow'),
                        activeColor: const Color(0xFF3B82F6),
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              allowedProductIds.add('barberflow');
                            } else {
                              allowedProductIds.remove('barberflow');
                            }
                          });
                        },
                      ),
                      CheckboxListTile(
                        title: const Text('GrillFlow', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: allowedProductIds.contains('grillflow'),
                        activeColor: const Color(0xFFEC4899),
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              allowedProductIds.add('grillflow');
                            } else {
                              allowedProductIds.remove('grillflow');
                            }
                          });
                        },
                      ),
                      CheckboxListTile(
                        title: const Text('Guardian (Sentinela)', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: allowedProductIds.contains('guardian'),
                        activeColor: const Color(0xFF10B981),
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              allowedProductIds.add('guardian');
                            } else {
                              allowedProductIds.remove('guardian');
                            }
                          });
                        },
                      ),
                      CheckboxListTile(
                        title: const Text('FitFlow', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: allowedProductIds.contains('fitflow'),
                        activeColor: const Color(0xFF00F0FF),
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              allowedProductIds.add('fitflow');
                            } else {
                              allowedProductIds.remove('fitflow');
                            }
                          });
                        },
                      ),
                      const Divider(color: Colors.white12, height: 24),
                      const Text(
                        'Acessos do CommandCenter',
                        style: TextStyle(color: Colors.purpleAccent, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        title: const Text('Monitor VPS', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: hasVpsMonitor,
                        activeColor: Colors.purpleAccent,
                        onChanged: (val) {
                          setDialogState(() {
                            hasVpsMonitor = val;
                          });
                        },
                      ),
                      SwitchListTile(
                        title: const Text('Módulo de Marketing', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: hasMarketing,
                        activeColor: Colors.purpleAccent,
                        onChanged: (val) {
                          setDialogState(() {
                            hasMarketing = val;
                          });
                        },
                      ),
                      SwitchListTile(
                        title: const Text('Planejamento FGA', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: hasPlanning,
                        activeColor: Colors.purpleAccent,
                        onChanged: (val) {
                          setDialogState(() {
                            hasPlanning = val;
                          });
                        },
                      ),
                      SwitchListTile(
                        title: const Text('Administrador Geral (FullAdmin)', style: TextStyle(color: Colors.white, fontSize: 14)),
                        value: hasFullAdmin,
                        activeColor: Colors.purpleAccent,
                        onChanged: (val) {
                          setDialogState(() {
                            hasFullAdmin = val;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purpleAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      Navigator.pop(context);
                      _savePermissions(
                        email: email,
                        allowedProductIds: allowedProductIds,
                        hasVpsMonitor: hasVpsMonitor,
                        hasMarketing: hasMarketing,
                        hasPlanning: hasPlanning,
                        hasFullAdmin: hasFullAdmin,
                      );
                    },
                    child: const Text('Salvar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _savePermissions({
    required String email,
    required List<String> allowedProductIds,
    required bool hasVpsMonitor,
    required bool hasMarketing,
    required bool hasPlanning,
    required bool hasFullAdmin,
  }) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      // Salva no banco de dados
      await authService.saveFgaPermissions(
        token: token,
        email: email,
        allowedProductIds: allowedProductIds,
        hasVpsMonitor: hasVpsMonitor,
        hasMarketing: hasMarketing,
        hasPlanning: hasPlanning,
        hasFullAdmin: hasFullAdmin,
      );

      // Atualiza o cache local em memória e persistido
      final updatedPerm = FgaUserPermissions(
        email: email,
        allowedProductIds: allowedProductIds,
        hasVpsMonitor: hasVpsMonitor,
        hasMarketing: hasMarketing,
        hasPlanning: hasPlanning,
        hasFullAdmin: hasFullAdmin,
      );
      FgaPermissionsManager.setPermissions(email, updatedPerm);
      await FgaPermissionsManager.saveToPrefs();

      // Recarrega do banco para sincronizar
      await _fetchData();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Permissões FGA updated com sucesso.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color themeColor = Colors.purpleAccent;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Permissões FGA',
          icon: Icons.security_rounded,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: themeColor))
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
                              'Erro ao carregar dados: $_errorMessage',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.redAccent, fontSize: 16),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: _fetchData,
                              style: ElevatedButton.styleFrom(backgroundColor: themeColor),
                              child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white)),
                            )
                          ],
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        // Campo de Busca
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                          child: TextField(
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Buscar por nome ou e-mail...',
                              hintStyle: const TextStyle(color: Colors.white30, fontSize: 14),
                              prefixIcon: const Icon(Icons.search, color: Colors.white30),
                              fillColor: Colors.white.withOpacity(0.04),
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(color: Colors.white.withOpacity(0.08)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: themeColor),
                              ),
                              contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onChanged: (val) {
                              setState(() {
                                _searchQuery = val;
                              });
                            },
                          ),
                        ),
                        // Lista de Usuários
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                            itemCount: _filteredUsers.length,
                            separatorBuilder: (context, index) => const Divider(color: Colors.white12, height: 1),
                            itemBuilder: (context, index) {
                              final user = _filteredUsers[index];
                              final email = user['email'] as String;
                              final perms = _getPermissionsForEmail(email);

                              final isConfigured = perms != null;
                              final allowedProducts = List<String>.from(perms?['allowedProductIds'] ?? (isConfigured ? [] : getPermissions(email).allowedProductIds));
                              final isFullAdmin = perms?['hasFullAdmin'] ?? (isConfigured ? false : getPermissions(email).hasFullAdmin);
                              final hasPlanning = perms?['hasPlanning'] ?? (isConfigured ? true : getPermissions(email).hasPlanning);

                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
                                leading: CircleAvatar(
                                  backgroundColor: isFullAdmin ? themeColor.withOpacity(0.2) : Colors.white.withOpacity(0.05),
                                  child: Icon(
                                    isFullAdmin ? Icons.admin_panel_settings : Icons.person,
                                    color: isFullAdmin ? themeColor : Colors.white70,
                                  ),
                                ),
                                title: Text(
                                  user['username'] ?? 'Sem username',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(email, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        if (allowedProducts.isEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.red.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: const Text('Nenhum Produto', style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                                          )
                                        else
                                          ...allowedProducts.map((prod) {
                                            Color pCol = Colors.blueAccent;
                                            String pLab = prod;
                                            if (prod == 'barberflow') { pCol = const Color(0xFF3B82F6); pLab = 'Barber'; }
                                            if (prod == 'grillflow') { pCol = const Color(0xFFEC4899); pLab = 'Grill'; }
                                            if (prod == 'guardian') { pCol = const Color(0xFF10B981); pLab = 'Guardian'; }
                                            if (prod == 'fitflow') { pCol = const Color(0xFF00F0FF); pLab = 'FitFlow'; }
                                            return Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: pCol.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                              child: Text(pLab, style: TextStyle(color: pCol, fontSize: 10, fontWeight: FontWeight.bold)),
                                            );
                                          }),
                                        if (isConfigured)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.amber.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: const Text('Customizado', style: TextStyle(color: Colors.amber, fontSize: 10, fontWeight: FontWeight.bold)),
                                          ),
                                        if (!hasPlanning)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.redAccent.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: const Text('Sem Planejamento', style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold)),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                trailing: const Icon(Icons.settings_suggest_rounded, color: Colors.white30, size: 22),
                                onTap: () => _showPermissionsDialog(user),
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
