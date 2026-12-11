import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import 'aln_page_widgets.dart';
import 'triforce_agenda_user_detail_screen.dart';

/// Tela dedicada para gestão e visualização de usuários e estabelecimentos do Agenda OS (BarberFlow) dentro do Triforce Operação.
class TriforceAgendaUsersScreen extends ConsumerStatefulWidget {
  const TriforceAgendaUsersScreen({super.key});

  @override
  ConsumerState<TriforceAgendaUsersScreen> createState() =>
      _TriforceAgendaUsersScreenState();
}

class _TriforceAgendaUsersScreenState
    extends ConsumerState<TriforceAgendaUsersScreen> {
  static const Color _accentColor = Color(0xFF8B5CF6);

  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _error;
  Timer? _autoRefreshTimer;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _organizations = [];

  // Filtros
  final _searchCtrl = TextEditingController();
  String _selectedRole = 'all'; // 'all' | 'admin' | 'barber' | 'receptionist'
  String _selectedStatus = 'all'; // 'all' | 'active' | 'inactive'
  String? _selectedOrgSlug;

  @override
  void initState() {
    super.initState();
    _loadData();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _loadData(silent: true),
    );
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);
      final convex = ref.read(convexClientProvider);

      // 1. Carregar organizações do Agenda OS (BarberFlow)
      final orgs = <Map<String, dynamic>>[];
      final orgBySlug = <String, Map<String, dynamic>>{};
      try {
        final orgsResult = await convex.query('barber:listOrganizations', {});
        if (orgsResult is List) {
          for (final o in orgsResult) {
            if (o is Map) {
              final map = Map<String, dynamic>.from(o);
              orgs.add(map);
              final slug = '${map['slug'] ?? ''}'.trim().toLowerCase();
              if (slug.isNotEmpty) {
                orgBySlug[slug] = map;
              }
            }
          }
        }
      } catch (e) {
        debugPrint('[AgendaOS Users] Aviso ao buscar barber:listOrganizations: $e');
      }

      // 2. Carregar usuários do Agenda OS (app = 'barberflow')
      final usersMap = <String, Map<String, dynamic>>{};

      void addUserEntry(dynamic rawUser) {
        if (rawUser is! Map) return;
        final u = Map<String, dynamic>.from(rawUser);
        final email = '${u['email'] ?? ''}'.trim().toLowerCase();
        if (email.isEmpty || usersMap.containsKey(email)) return;

        final role = '${u['role'] ?? ''}'.trim().toLowerCase();
        final slug = '${u['organization_slug'] ?? ''}'.trim().toLowerCase();
        final org = orgBySlug[slug];
        final orgName = org != null
            ? '${org['name'] ?? org['appName'] ?? slug}'
            : (slug.isNotEmpty ? slug.toUpperCase() : 'Sem estabelecimento');

        usersMap[email] = {
          'id': u['id'],
          'username': u['username'] ?? u['name'] ?? email.split('@')[0],
          'name': u['username'] ?? u['name'] ?? email.split('@')[0],
          'email': u['email'] ?? email,
          'role': role.isNotEmpty ? role : 'barber',
          'organizationSlug': slug,
          'organizationName': orgName,
          'organization': org,
          'active': u['active'] != false,
          'createdAt': u['created_at'],
          'lastLoginAt': u['last_login_at'],
          'photoUrl': u['photo_url'],
          'extra_apps': u['extra_apps'] ?? [],
          'raw': u,
        };
      }

      try {
        final authUsers =
            await authService.getUsers(token: token, app: 'barberflow');
        for (final u in authUsers) {
          addUserEntry(u);
        }
      } catch (e) {
        debugPrint('[AgendaOS Users] Aviso ao buscar getUsers(barberflow): $e');
      }

      // Fallback caso o endpoint filtrado retorne poucos registros
      if (usersMap.length < 10) {
        try {
          final allAuth = await authService.getUsers(token: token);
          for (final u in allAuth) {
            if (u is! Map) continue;
            final app = '${u['app'] ?? ''}'.trim().toLowerCase();
            final role = '${u['role'] ?? ''}'.trim().toLowerCase();
            final extraApps = (u['extra_apps'] as List? ?? [])
                .map((e) => e is Map ? '${e['app'] ?? ''}'.toLowerCase() : '$e'.toLowerCase())
                .toList();

            final isBarber = app == 'barberflow' ||
                app == 'barber' ||
                role.startsWith('barber') ||
                extraApps.contains('barberflow');

            if (isBarber) {
              addUserEntry(u);
            }
          }
        } catch (e) {
          debugPrint('[AgendaOS Users] Aviso no fallback getUsers: $e');
        }
      }

      if (mounted) {
        setState(() {
          _users = usersMap.values.toList();
          _organizations = orgs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _error = 'Erro ao carregar usuários do Agenda OS: $e';
          _isLoading = false;
        });
      }
    } finally {
      _isRefreshing = false;
    }
  }

  List<Map<String, dynamic>> _getFilteredUsers() {
    final query = _searchCtrl.text.trim().toLowerCase();

    return _users.where((u) {
      final role = '${u['role'] ?? ''}'.toLowerCase();
      final isActive = u['active'] != false;
      final orgSlug = '${u['organizationSlug'] ?? ''}'.toLowerCase();

      if (_selectedRole != 'all') {
        if (_selectedRole == 'admin' &&
            role != 'barber_admin' &&
            role != 'flowos_admin' &&
            role != 'admin') {
          return false;
        }
        if (_selectedRole == 'barber' && role != 'barber') {
          return false;
        }
        if (_selectedRole == 'receptionist' &&
            role != 'barber_receptionist') {
          return false;
        }
      }

      if (_selectedStatus == 'active' && !isActive) return false;
      if (_selectedStatus == 'inactive' && isActive) return false;

      if (_selectedOrgSlug != null &&
          _selectedOrgSlug!.isNotEmpty &&
          orgSlug != _selectedOrgSlug!.toLowerCase()) {
        return false;
      }

      if (query.isNotEmpty) {
        final name = '${u['name'] ?? ''}'.toLowerCase();
        final email = '${u['email'] ?? ''}'.toLowerCase();
        final orgName = '${u['organizationName'] ?? ''}'.toLowerCase();
        return name.contains(query) ||
            email.contains(query) ||
            orgName.contains(query) ||
            orgSlug.contains(query) ||
            role.contains(query);
      }

      return true;
    }).toList();
  }

  Future<void> _toggleUserActive(Map<String, dynamic> user) async {
    final userId = user['id'] is int
        ? user['id'] as int
        : int.tryParse('${user['id']}') ?? 0;
    if (userId == 0) return;

    final newActive = !(user['active'] != false);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      await authService.updateUser(
        token: token,
        id: userId,
        email: '${user['email'] ?? ''}',
        username: '${user['username'] ?? user['name'] ?? ''}',
        role: '${user['role'] ?? 'barber'}',
        organizationSlug: '${user['organizationSlug'] ?? ''}'.isNotEmpty
            ? '${user['organizationSlug']}'
            : null,
        active: newActive,
      );

      if (mounted) {
        setState(() {
          user['active'] = newActive;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newActive ? 'Usuário ativado com sucesso!' : 'Usuário desativado.',
            ),
            backgroundColor:
                newActive ? const Color(0xFF00E676) : Colors.orangeAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar status: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado!'),
        backgroundColor: _accentColor,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _roleLabel(String role) {
    switch (role.toLowerCase()) {
      case 'barber_admin':
        return 'ADMIN';
      case 'flowos_admin':
        return 'SUPER ADMIN';
      case 'barber_receptionist':
        return 'RECEPÇÃO';
      case 'barber':
      default:
        return 'PROFISSIONAL';
    }
  }

  Color _roleColor(String role) {
    switch (role.toLowerCase()) {
      case 'barber_admin':
      case 'flowos_admin':
        return _accentColor;
      case 'barber_receptionist':
        return const Color(0xFF00E5FF);
      case 'barber':
      default:
        return const Color(0xFF3B82F6);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final filteredUsers = _getFilteredUsers();
    final totalUsers = _users.length;
    final activeUsers = _users.where((u) => u['active'] != false).length;
    final inactiveUsers = totalUsers - activeUsers;
    final totalOrgs = _organizations.length;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF14161D) : Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _accentColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: _accentColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Agenda OS • Usuários',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  Text(
                    'Gestão operacional de contas e estabelecimentos',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: _accentColor),
            tooltip: 'Atualizar usuários',
            onPressed: _loadData,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(_accentColor),
              ),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.redAccent,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Erro ao carregar usuários do Agenda OS',
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _loadData,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accentColor,
                        ),
                        child: const Text(
                          'Tentar novamente',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildKpiRow(
                        isDark,
                        totalUsers,
                        activeUsers,
                        inactiveUsers,
                        totalOrgs,
                      ),
                      const SizedBox(height: 20),
                      _buildFilters(isDark),
                      const SizedBox(height: 16),
                      if (filteredUsers.isEmpty)
                        _buildEmptyState(isDark)
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filteredUsers.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) =>
                              _buildUserCard(filteredUsers[index], isDark),
                        ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildKpiRow(
    bool isDark,
    int total,
    int active,
    int inactive,
    int orgsCount,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;
        final cardWidth = isWide
            ? (constraints.maxWidth - 36) / 4
            : (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildKpiCard(
              'Total de Usuários',
              total.toString(),
              Icons.people_alt_rounded,
              _accentColor,
              cardWidth,
              isDark,
            ),
            _buildKpiCard(
              'Usuários Ativos',
              active.toString(),
              Icons.check_circle_rounded,
              const Color(0xFF00E676),
              cardWidth,
              isDark,
            ),
            _buildKpiCard(
              'Inativos / Bloq.',
              inactive.toString(),
              Icons.pause_circle_filled_rounded,
              Colors.orangeAccent,
              cardWidth,
              isDark,
            ),
            _buildKpiCard(
              'Estabelecimentos',
              orgsCount.toString(),
              Icons.storefront_rounded,
              const Color(0xFF00E5FF),
              cardWidth,
              isDark,
            ),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(
    String label,
    String value,
    IconData icon,
    Color color,
    double width,
    bool isDark,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black12,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText:
                  'Buscar por nome, e-mail, cargo ou estabelecimento...',
              hintStyle: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white38 : Colors.black38,
              ),
              prefixIcon:
                  const Icon(Icons.search, size: 20, color: _accentColor),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => _searchCtrl.clear(),
                    )
                  : null,
              isDense: true,
              border: InputBorder.none,
            ),
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _buildDropdownFilter(
                isDark: isDark,
                value: _selectedRole,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Cargo: Todos')),
                  DropdownMenuItem(value: 'admin', child: Text('Admins')),
                  DropdownMenuItem(
                      value: 'barber', child: Text('Profissionais')),
                  DropdownMenuItem(
                      value: 'receptionist', child: Text('Recepção')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _selectedRole = val);
                },
              ),
              _buildDropdownFilter(
                isDark: isDark,
                value: _selectedStatus,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Status: Todos')),
                  DropdownMenuItem(value: 'active', child: Text('Ativos')),
                  DropdownMenuItem(value: 'inactive', child: Text('Inativos')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _selectedStatus = val);
                },
              ),
              if (_organizations.isNotEmpty)
                _buildDropdownFilter(
                  isDark: isDark,
                  value: _selectedOrgSlug ?? '__all__',
                  items: [
                    const DropdownMenuItem(
                      value: '__all__',
                      child: Text('Estabelecimento: Todos'),
                    ),
                    ..._organizations.map((org) {
                      final slug = '${org['slug'] ?? ''}'.trim();
                      final name = '${org['name'] ?? slug}'.trim();
                      return DropdownMenuItem(
                        value: slug,
                        child: Text(name, overflow: TextOverflow.ellipsis),
                      );
                    }),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _selectedOrgSlug =
                          (val == null || val == '__all__') ? null : val;
                    });
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownFilter({
    required bool isDark,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F1115) : const Color(0xFFF1F3F5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          dropdownColor: isDark ? const Color(0xFF14161D) : Colors.white,
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.white : Colors.black87,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user, bool isDark) {
    final name = '${user['name'] ?? 'Usuário'}';
    final email = '${user['email'] ?? 'Sem e-mail'}';
    final role = '${user['role'] ?? 'barber'}';
    final orgName = '${user['organizationName'] ?? 'Sem estabelecimento'}';
    final photoUrl = '${user['photoUrl'] ?? ''}'.trim();
    final isActive = user['active'] != false;
    final roleColor = _roleColor(role);

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TriforceAgendaUserDetailScreen(
              userId: '${user['id'] ?? ''}',
              userData: user,
              onUserUpdated: _loadData,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF14161D) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black12,
          ),
        ),
        child: Row(
          children: [
            _buildAvatar(name, photoUrl),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildBadge(
                        isActive ? 'ATIVO' : 'INATIVO',
                        isActive ? const Color(0xFF00E676) : Colors.redAccent,
                      ),
                      const SizedBox(width: 6),
                      _buildBadge(_roleLabel(role), roleColor),
                    ],
                  ),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onLongPress: () => _copyToClipboard(email, 'E-mail'),
                    child: Text(
                      email,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.storefront_rounded,
                        size: 13,
                        color: isDark ? Colors.white38 : Colors.black38,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          orgName,
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                isActive
                    ? Icons.toggle_on_rounded
                    : Icons.toggle_off_rounded,
                color: isActive ? const Color(0xFF00E676) : Colors.grey,
                size: 28,
              ),
              tooltip: isActive ? 'Desativar usuário' : 'Ativar usuário',
              onPressed: () => _toggleUserActive(user),
            ),
            Icon(
              Icons.chevron_right,
              color: isDark ? Colors.white30 : Colors.black26,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar(String name, String photoUrl) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'A';
    if (photoUrl.isNotEmpty) {
      return CircleAvatar(
        radius: 20,
        backgroundColor: _accentColor.withValues(alpha: 0.15),
        backgroundImage: NetworkImage(photoUrl),
        onBackgroundImageError: (_, _) {},
        child: null,
      );
    }
    return CircleAvatar(
      radius: 20,
      backgroundColor: _accentColor.withValues(alpha: 0.15),
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: _accentColor,
        ),
      ),
    );
  }

  Widget _buildBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 48,
              color: isDark ? Colors.white24 : Colors.black26,
            ),
            const SizedBox(height: 12),
            Text(
              'Nenhum usuário do Agenda OS encontrado',
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

