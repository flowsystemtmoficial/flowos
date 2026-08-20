import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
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
  bool _isLoading = false;
  String? _errorMessage;
  String _selectedFilter = 'all'; // 'all' | 'barberflow' | 'grillflow' | 'guardian' | 'flowos_admin'

  String? get _backendApp {
    if (widget.productId == 'all') return null;
    return widget.productId == 'guardian' ? 'tracker' : widget.productId;
  }

  bool _userMatchesProduct(dynamic u, String filter) {
    final role = (u['role'] ?? '') as String;
    final extraApps = (u['extra_apps'] as List<dynamic>?) ?? [];

    bool primaryMatches = false;
    switch (filter) {
      case 'barberflow':
        primaryMatches = role.startsWith('barber');
        break;
      case 'grillflow':
        primaryMatches = role.startsWith('grill');
        break;
      case 'guardian':
        primaryMatches = role.startsWith('tracker');
        break;
      case 'fitflow':
        primaryMatches = role.startsWith('fitflow');
        break;
      case 'flowos_admin':
        primaryMatches = role == 'flowos_admin';
        break;
      default:
        return true;
    }
    if (primaryMatches) return true;

    return extraApps.any((ea) {
      final eaApp = (ea['app'] ?? '') as String;
      switch (filter) {
        case 'barberflow': return eaApp == 'barberflow';
        case 'grillflow':  return eaApp == 'grillflow';
        case 'guardian':   return eaApp == 'tracker';
        case 'fitflow':    return eaApp == 'fitflow';
        case 'flowos_admin': return eaApp == 'flowos';
        default: return false;
      }
    });
  }

  Iterable<dynamic> _getBaseList(FgaUserPermissions permissions) {
    Iterable<dynamic> baseList = _users;
    if (!permissions.hasFullAdmin) {
      baseList = _users.where((u) => permissions.allowedProductIds.any((prodId) => _userMatchesProduct(u, prodId)));
      
      // Oculta administradores globais (como o Gabriel) da visualização de admins restritos
      baseList = baseList.where((u) {
        final uEmail = (u['email'] ?? '').toString().toLowerCase().trim();
        final uRole = (u['role'] ?? '').toString().toLowerCase().trim();
        final isGlobalAdmin = uRole == 'flowos_admin' || 
                              uEmail == 'gabriel@flowos.com' ||
                              uEmail == 'admin@flowos.com' ||
                              uEmail == 'suporte@flowos.com' ||
                              uEmail.contains('gabriel');
        return !isGlobalAdmin;
      });
    }
    return baseList;
  }

  // Retorna os usuários filtrados pelo produto selecionado
  // Considera tanto o app primário quanto os acessos extras (extra_apps)
  List<dynamic> get _filteredUsers {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    final baseList = _getBaseList(permissions);

    if (widget.productId != 'all') {
      return baseList.toList();
    }
    
    if (_selectedFilter == 'all') {
      return baseList.toList();
    }

    return baseList.where((u) => _userMatchesProduct(u, _selectedFilter)).toList();
  }

  // Definição dos filtros disponíveis
  static const _filters = [
    {'key': 'all', 'label': 'Todos', 'icon': Icons.people_alt_rounded, 'color': Color(0xFFA855F7)},
    {'key': 'barberflow', 'label': 'BarberFlow', 'icon': Icons.content_cut_rounded, 'color': Color(0xFF3B82F6)},
    {'key': 'grillflow', 'label': 'GrillFlow', 'icon': Icons.restaurant_rounded, 'color': Color(0xFFEC4899)},
    {'key': 'guardian', 'label': 'Guardian', 'icon': Icons.gps_fixed_rounded, 'color': Color(0xFF10B981)},
    {'key': 'fitflow', 'label': 'FitFlow', 'icon': Icons.fitness_center_rounded, 'color': Color(0xFF00F0FF)},
    {'key': 'flowos_admin', 'label': 'Admin', 'icon': Icons.admin_panel_settings_rounded, 'color': Color(0xFFF59E0B)},
  ];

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
      setState(() {
        _users = result;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }








  @override
  Widget build(BuildContext context) {
    final Color color = widget.productData?['color'] ?? Colors.blueAccent;
    final IconData icon = widget.productData?['icon'] ?? Icons.apps;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Usuários',
          icon: Icons.people_alt_rounded,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          actions: [
            if (ref.watch(currentUserProvider)?.email.toLowerCase().contains('gabriel') == true ||
                ref.watch(currentUserProvider)?.email == 'admin@flowos.com') ...[
              IconButton(
                icon: const Icon(Icons.security_rounded, color: Colors.purpleAccent),
                onPressed: () {
                  context.push('/admin/fga-permissions');
                },
                tooltip: 'Permissões FGA',
              ),
              const SizedBox(width: 8),
            ],
            IconButton(
              icon: Icon(Icons.person_add, color: color),
              onPressed: () async {
                final res = await context.pushNamed(
                  'admin_product_user_create',
                  pathParameters: {'id': widget.productId},
                );
                if (res == true) {
                  _fetchUsers();
                }
              },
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
                                onPressed: () async {
                                 final res = await context.pushNamed(
                                   'admin_product_user_create',
                                   pathParameters: {'id': widget.productId},
                                 );
                                 if (res == true) {
                                   _fetchUsers();
                                 }
                               },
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
                              // Chips de filtro por produto (apenas no modo 'all')
                              if (widget.productId == 'all') ...[
                                () {
                                  final permissions = getPermissions(ref.watch(currentUserProvider)?.email);
                                  final allowedFilters = _filters.where((f) {
                                    final key = f['key'] as String;
                                    if (key == 'all') return true;
                                    if (permissions.hasFullAdmin) return true;
                                    return permissions.allowedProductIds.contains(key);
                                  }).toList();

                                  return SizedBox(
                                    height: 42,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: allowedFilters.length,
                                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                                      itemBuilder: (context, i) {
                                        final f = allowedFilters[i];
                                        final key = f['key'] as String;
                                        final label = f['label'] as String;
                                        final fIcon = f['icon'] as IconData;
                                        final fColor = f['color'] as Color;
                                        final isSelected = _selectedFilter == key;

                                        // Contagem de usuários por filtro
                                        final baseList = _getBaseList(permissions);

                                        int count;
                                        if (key == 'all') {
                                          count = baseList.length;
                                        } else {
                                          count = baseList.where((u) => _userMatchesProduct(u, key)).length;
                                        }

                                        return GestureDetector(
                                          onTap: () => setState(() => _selectedFilter = key),
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 200),
                                            curve: Curves.easeOut,
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? fColor.withValues(alpha: 0.15)
                                                  : Colors.white.withValues(alpha: 0.04),
                                              borderRadius: BorderRadius.circular(50),
                                              border: Border.all(
                                                color: isSelected
                                                    ? fColor.withValues(alpha: 0.6)
                                                    : Colors.white.withValues(alpha: 0.08),
                                                width: isSelected ? 1.5 : 1.0,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(fIcon, size: 14, color: isSelected ? fColor : Colors.white54),
                                                const SizedBox(width: 6),
                                                Text(
                                                  label,
                                                  style: TextStyle(
                                                    color: isSelected ? fColor : Colors.white54,
                                                    fontSize: 12.5,
                                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: isSelected
                                                        ? fColor.withValues(alpha: 0.25)
                                                        : Colors.white.withValues(alpha: 0.08),
                                                    borderRadius: BorderRadius.circular(20),
                                                  ),
                                                  child: Text(
                                                    '$count',
                                                    style: TextStyle(
                                                      color: isSelected ? fColor : Colors.white38,
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  );
                                }(),
                                const SizedBox(height: 20),
                              ],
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
                                        Expanded(
                                          child: Text(
                                            'Gerenciamento de Contas',
                                            style: const TextStyle(
                                              color: textPrimary,
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        if (widget.productId == 'all' && _selectedFilter != 'all')
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: color.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              '${_filteredUsers.length} resultado${_filteredUsers.length != 1 ? 's' : ''}',
                                              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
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

                                    if (_filteredUsers.isEmpty)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 32),
                                        child: Center(
                                          child: Column(
                                            children: [
                                              Icon(Icons.search_off_rounded, size: 48, color: color.withValues(alpha: 0.3)),
                                              const SizedBox(height: 12),
                                              Text(
                                                'Nenhum usuário encontrado para este filtro.',
                                                style: const TextStyle(color: textSecondary, fontSize: 14),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                    else
                                    ListView.separated(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      itemCount: _filteredUsers.length,
                                      separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
                                      itemBuilder: (context, index) {
                                        final user = _filteredUsers[index];
                                        final isFlowOsAdmin = user['role'] == 'flowos_admin';

                                        return InkWell(
                                          borderRadius: BorderRadius.circular(12),
                                          onTap: () async {
                                            final res = await context.pushNamed(
                                              'admin_product_user_detail',
                                              pathParameters: {
                                                'id': widget.productId,
                                                'userId': user['id'].toString(),
                                              },
                                              extra: user,
                                            );
                                            if (res == true) {
                                              _fetchUsers();
                                            }
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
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
                                                      Text(
                                                        user['username'] ?? 'sem username',
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 15,
                                                        ),
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        user['email'] ?? '',
                                                        style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const Icon(
                                                  Icons.chevron_right_rounded,
                                                  color: Colors.white30,
                                                  size: 20,
                                                ),
                                              ],
                                            ),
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
