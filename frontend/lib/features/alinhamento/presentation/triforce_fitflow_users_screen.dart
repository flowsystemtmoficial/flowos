import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/utils/email_validator.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'triforce_fitflow_user_detail_screen.dart';

/// Tela dedicada para visualização e gestão de todos os usuários da plataforma FitFlow dentro do Triforce Operação.
class TriforceFitflowUsersScreen extends ConsumerStatefulWidget {
  const TriforceFitflowUsersScreen({super.key});

  @override
  ConsumerState<TriforceFitflowUsersScreen> createState() => _TriforceFitflowUsersScreenState();
}

class _TriforceFitflowUsersScreenState extends ConsumerState<TriforceFitflowUsersScreen> {
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _error;
  Timer? _autoRefreshTimer;
  List<dynamic> _users = [];
  List<dynamic> _organizations = [];
  int _totalCount = 0;
  int _activeCount = 0;
  int _inactiveCount = 0;
  int _ctsCount = 0;
  DateTime? _lastUpdated;

  // Filtros
  final _searchCtrl = TextEditingController();
  String? _selectedOrgId; // null = Todas
  String _selectedStatus = 'all'; // 'all' | 'active' | 'inactive' | 'late'

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _loadUsers(silent: true),
    );
    _searchCtrl.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUsers({bool silent = false}) async {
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

      // 1. Carregar organizações do FitFlow cadastradas no ecossistema
      List<dynamic> orgs = [];
      try {
        final orgsResult = await convex.query('organizations:list', {});
        if (orgsResult is List) {
          orgs = orgsResult;
        }
      } catch (e) {
        debugPrint('[FitFlow Users] Aviso ao buscar organizations:list: $e');
      }

      // Mapa de slug/id para nome da organização para resolver nomes amigáveis
      final orgNameBySlug = <String, String>{};
      final orgIdBySlug = <String, String>{};
      for (final o in orgs) {
        final slug = '${o['slug'] ?? o['subdomain'] ?? ''}'.trim().toLowerCase();
        final name = '${o['name'] ?? ''}'.trim();
        final id = '${o['_id'] ?? o['id'] ?? ''}'.trim();
        if (slug.isNotEmpty) {
          if (name.isNotEmpty) orgNameBySlug[slug] = name;
          if (id.isNotEmpty) orgIdBySlug[slug] = id;
        }
        if (id.isNotEmpty && name.isNotEmpty) {
          orgNameBySlug[id.toLowerCase()] = name;
        }
      }

      // 2. Carregar contas do FitFlow através do AuthService oficial (mesma fonte do FGA Admin)
      final usersMap = <String, Map<String, dynamic>>{};

      try {
        final authUsers = await authService.getUsers(token: token, app: 'fitflow');
        for (final u in authUsers) {
          final email = '${u['email'] ?? ''}'.trim().toLowerCase();
          if (email.isEmpty) continue;
          final role = '${u['role'] ?? ''}'.trim();
          final slug = '${u['organization_slug'] ?? ''}'.trim().toLowerCase();
          final orgName = orgNameBySlug[slug] ?? (slug.isNotEmpty ? slug.toUpperCase() : 'FitFlow Central');
          final orgId = orgIdBySlug[slug] ?? slug;

          final userType = (role == 'fitflow_admin' || role == 'flowos_admin' || role == 'admin' || role == 'fitflow_manager')
              ? 'admin'
              : (role.contains('instructor') || role.contains('instrutor') ? 'instructor' : 'student');

          usersMap[email] = {
            'id': u['id'],
            'username': u['username'] ?? u['name'] ?? email.split('@')[0],
            'name': u['username'] ?? u['name'] ?? email.split('@')[0],
            'email': u['email'],
            'phone': u['phone'] ?? '',
            'role': role.isNotEmpty ? role : 'fitflow_user',
            'userType': userType,
            'organizationId': orgId,
            'organizationName': orgName,
            'organizationSlug': slug,
            'active': u['active'] != false,
            'createdAt': u['created_at'],
            'lastLoginAt': u['last_login_at'],
            'photoUrl': u['photo_url'],
            'extra_apps': u['extra_apps'] ?? [],
            'raw': u,
            'planName': null,
            'paymentStatus': 'regular',
          };
        }
      } catch (e) {
        debugPrint('[FitFlow Users] Aviso ao buscar authService.getUsers(fitflow): $e');
      }

      // Se retornou poucos usuários (ex.: cache antigo do endpoint), consulta lista geral e filtra contas do FitFlow
      if (usersMap.length < 10) {
        try {
          final allAuth = await authService.getUsers(token: token);
          for (final u in allAuth) {
            final email = '${u['email'] ?? ''}'.trim().toLowerCase();
            if (email.isEmpty || usersMap.containsKey(email)) continue;
            final role = '${u['role'] ?? ''}'.trim().toLowerCase();
            final extraApps = (u['extra_apps'] as List? ?? []).map((e) => '$e'.toLowerCase()).toList();
            final isFitFlow = role.startsWith('fitflow') ||
                role == 'fitflow_user' ||
                extraApps.contains('fitflow') ||
                email.contains('@member.fitflow');
            if (isFitFlow) {
              final slug = '${u['organization_slug'] ?? ''}'.trim().toLowerCase();
              final orgName = orgNameBySlug[slug] ?? (slug.isNotEmpty ? slug.toUpperCase() : 'FitFlow Central');
              final orgId = orgIdBySlug[slug] ?? slug;

              final userType = (role == 'fitflow_admin' || role == 'flowos_admin' || role == 'admin' || role == 'fitflow_manager')
                  ? 'admin'
                  : (role.contains('instructor') || role.contains('instrutor') ? 'instructor' : 'student');

              usersMap[email] = {
                'id': u['id'],
                'username': u['username'] ?? u['name'] ?? email.split('@')[0],
                'name': u['username'] ?? u['name'] ?? email.split('@')[0],
                'email': u['email'],
                'phone': u['phone'] ?? '',
                'role': role.isNotEmpty ? role : 'fitflow_user',
                'userType': userType,
                'organizationId': orgId,
                'organizationName': orgName,
                'organizationSlug': slug,
                'active': u['active'] != false,
                'createdAt': u['created_at'],
                'lastLoginAt': u['last_login_at'],
                'photoUrl': u['photo_url'],
                'extra_apps': u['extra_apps'] ?? [],
                'raw': u,
                'planName': null,
                'paymentStatus': 'regular',
              };
            }
          }
        } catch (e) {
          debugPrint('[FitFlow Users] Aviso ao buscar authService.getUsers geral fallback: $e');
        }
      }

      // 3. Fallback ou complemento via api:listAllFitflowUsersAdmin caso disponível
      try {
        final convexResult = await convex.query('api:listAllFitflowUsersAdmin', {});
        if (convexResult is Map && convexResult['users'] is List) {
          final cUsers = convexResult['users'] as List;
          for (final u in cUsers) {
            final email = '${u['email'] ?? ''}'.trim().toLowerCase();
            final key = email.isNotEmpty ? email : '${u['id']}';
            if (!usersMap.containsKey(key)) {
              final map = Map<String, dynamic>.from(u);
              if (!map.containsKey('username')) map['username'] = map['name'] ?? email.split('@')[0];
              if (!map.containsKey('extra_apps')) map['extra_apps'] = [];
              usersMap[key] = map;
            }
          }
        }
      } catch (_) {}

      final adminUsers = usersMap.values.where((u) {
        final uType = '${u['userType'] ?? ''}'.toLowerCase();
        final role = '${u['role'] ?? ''}'.toLowerCase();
        return uType == 'admin' ||
            uType == 'manager' ||
            role == 'fitflow_admin' ||
            role == 'flowos_admin' ||
            role == 'fitflow_manager';
      }).toList()
        ..sort((a, b) => '${a['name'] ?? ''}'
            .toLowerCase()
            .compareTo('${b['name'] ?? ''}'.toLowerCase()));

      final activeCount = adminUsers.where((u) => u['active'] != false).length;
      final inactiveCount = adminUsers.length - activeCount;
      final ctsCount = adminUsers
          .map((u) => '${u['organizationSlug'] ?? u['organizationId'] ?? ''}'.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .length;

      if (mounted) {
        setState(() {
          _users = adminUsers;
          _organizations = orgs;
          _totalCount = adminUsers.length;
          _activeCount = activeCount;
          _inactiveCount = inactiveCount;
          _ctsCount = ctsCount;
          _lastUpdated = DateTime.now();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _error = 'Erro ao carregar usuários do FitFlow: $e';
          _isLoading = false;
        });
      }
    } finally {
      _isRefreshing = false;
    }
  }

  List<dynamic> get _filteredUsers {
    final query = _searchCtrl.text.trim().toLowerCase();

    return _users.where((u) {
      // Filtro por CT / organização
      if (_selectedOrgId != null && _selectedOrgId!.isNotEmpty) {
        final uOrgId = '${u['organizationId'] ?? ''}';
        final uOrgSlug = '${u['organizationSlug'] ?? ''}';
        if (uOrgId != _selectedOrgId && uOrgSlug != _selectedOrgId) return false;
      }

      // Filtro por status
      if (_selectedStatus == 'active' && u['active'] == false) return false;
      if (_selectedStatus == 'inactive' && u['active'] != false) return false;
      if (_selectedStatus == 'late') {
        final payStatus = '${u['paymentStatus'] ?? ''}'.toLowerCase();
        if (payStatus != 'late' && payStatus != 'overdue' && payStatus != 'inadimplente') return false;
      }

      // Filtro por busca de texto
      if (query.isNotEmpty) {
        final name = '${u['name'] ?? ''}'.toLowerCase();
        final email = '${u['email'] ?? ''}'.toLowerCase();
        final phone = '${u['phone'] ?? ''}'.toLowerCase();
        final orgName = '${u['organizationName'] ?? ''}'.toLowerCase();
        final role = '${u['role'] ?? ''}'.toLowerCase();

        final matches = name.contains(query) ||
            email.contains(query) ||
            phone.contains(query) ||
            orgName.contains(query) ||
            role.contains(query);
        if (!matches) return false;
      }

      return true;
    }).toList();
  }

  Future<void> _openWhatsApp(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.isEmpty) return;
    final formatted = cleanPhone.startsWith('55') ? cleanPhone : '55$cleanPhone';
    final uri = Uri.parse('https://wa.me/$formatted');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado com sucesso!', style: alnText(12)),
        backgroundColor: const Color(0xFF10B981),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _toggleUserActiveStatus(Map<String, dynamic> u) async {
    final currentStatus = u['active'] != false;
    final newStatus = !currentStatus;
    final userId = (u['id'] is int)
        ? u['id'] as int
        : int.tryParse('${u['id']}') ?? 0;
    final email = u['email']?.toString() ?? '';
    final username = u['username']?.toString() ?? u['name']?.toString() ?? email.split('@')[0];
    final role = u['role']?.toString() ?? 'fitflow_user';
    final orgSlug = u['organizationSlug']?.toString() ?? u['organization_slug']?.toString();

    if (userId == 0 && email.isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      await authService.updateUser(
        token: token,
        id: userId,
        email: email,
        username: username,
        role: role,
        organizationSlug: orgSlug,
        active: newStatus,
      );

      setState(() {
        u['active'] = newStatus;
        if (u['raw'] is Map) {
          u['raw']['active'] = newStatus;
        }
        _activeCount = _users.where((x) => x['active'] != false).length;
        _inactiveCount = _users.length - _activeCount;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newStatus ? 'Usuário ativado com sucesso!' : 'Usuário desativado com sucesso!',
              style: alnText(12),
            ),
            backgroundColor: newStatus ? const Color(0xFF10B981) : const Color(0xFFEF4444),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao alterar status: $e', style: alnText(12)),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  void _openUserDetailScreen(Map<String, dynamic> u) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TriforceFitflowUserDetailScreen(
          userId: '${u['id'] ?? u['email'] ?? ''}',
          userData: u,
          onUserUpdated: () {
            _loadUsers();
          },
        ),
      ),
    ).then((_) => _loadUsers());
  }

  void _showUserDetailsDialog(Map<String, dynamic> u) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF13151D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
        ),
        title: Row(
          children: [
            _buildUserAvatar(u, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${u['name'] ?? 'Usuário FitFlow'}',
                    style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${u['organizationName'] ?? 'Sem CT'}',
                    style: alnText(12, color: const Color(0xFF00E5FF)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(color: Colors.white12),
              const SizedBox(height: 8),
              _buildDetailRow('E-mail', '${u['email'] ?? 'Não informado'}', Icons.email_outlined, onCopy: () => _copyToClipboard('${u['email']}', 'E-mail')),
              _buildDetailRow('Telefone / WhatsApp', '${u['phone'] ?? 'Não informado'}', Icons.phone_outlined, onCopy: () => _copyToClipboard('${u['phone']}', 'Telefone')),
              _buildDetailRow('Função / Papel', '${u['role'] ?? 'Aluno'}', Icons.badge_outlined),
              _buildDetailRow('Academia / CT', '${u['organizationName'] ?? 'Sem CT'}', Icons.fitness_center_rounded),
              if (u['planName'] != null)
                _buildDetailRow('Plano Ativo', '${u['planName']}', Icons.card_membership_rounded),
              _buildDetailRow('Status do Cadastro', u['active'] == false ? 'Inativo' : 'Ativo', Icons.verified_user_outlined),
              if (u['paymentStatus'] != null)
                _buildDetailRow('Status de Pagamento', '${u['paymentStatus']}', Icons.attach_money_rounded),
              if (u['createdAt'] != null)
                _buildDetailRow('Data de Entrada', '${u['createdAt']}'.split('T').first, Icons.calendar_today_outlined),
            ],
          ),
        ),
        actions: [
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _openUserDetailScreen(u);
            },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF00E5FF),
              foregroundColor: Colors.black,
            ),
            icon: const Icon(Icons.receipt_long_rounded, size: 16),
            label: Text('Painel Completo e Faturamento', style: alnText(12, weight: FontWeight.w800)),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _openEditUserDialog(u);
            },
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.black,
            ),
            icon: const Icon(Icons.edit_outlined, size: 16),
            label: Text('Editar Usuário', style: alnText(12, weight: FontWeight.w700)),
          ),
          if ('${u['phone'] ?? ''}'.trim().isNotEmpty)
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openWhatsApp('${u['phone']}');
              },
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF22C55E), foregroundColor: Colors.white),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
              label: Text('Abrir WhatsApp', style: alnText(12, weight: FontWeight.w700)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Fechar', style: alnText(12, color: kAlnTextSec)),
          ),
        ],
      ),
    );
  }

  void _openEditUserDialog(Map<String, dynamic> u) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _FitflowUserEditDialog(
        user: u,
        organizations: _organizations,
        onUserSaved: () {
          _loadUsers();
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon, {VoidCallback? onCopy}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: kAlnTextSec),
          const SizedBox(width: 8),
          Text('$label: ', style: alnText(12, color: kAlnTextSec)),
          Expanded(
            child: Text(
              value,
              style: alnText(12, weight: FontWeight.w600, color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onCopy != null)
            InkWell(
              onTap: onCopy,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.copy_rounded, size: 13, color: Color(0xFF00E5FF)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildUserAvatar(Map<String, dynamic> u, {double size = 38}) {
    final photo = u['photoUrl'] as String?;
    final name = '${u['name'] ?? u['email'] ?? 'U'}';
    final initials = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'U';

    if (photo != null && photo.isNotEmpty && photo.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: Image.network(
          photo,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildInitialsAvatar(initials, size, u['userType']),
        ),
      );
    }
    return _buildInitialsAvatar(initials, size, u['userType']);
  }

  Widget _buildInitialsAvatar(String initials, double size, dynamic userType) {
    Color bg = const Color(0xFF00E5FF);
    if (userType == 'admin' || userType == 'manager') bg = const Color(0xFFF59E0B);
    if (userType == 'instructor') bg = const Color(0xFFA855F7);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(size / 2),
        border: Border.all(color: bg.withValues(alpha: 0.6)),
      ),
      child: Center(
        child: Text(
          initials,
          style: alnText(size * 0.42, weight: FontWeight.w800, color: bg),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredUsers;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      mostrarAssistente: false,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1300),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
            children: [
              // Cabeçalho da Plataforma com Ícone e Descrição
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF00E5FF).withValues(alpha: 0.12),
                      const Color(0xFF13151D),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: const Color(0xFF00E5FF).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF00E5FF)),
                      ),
                      child: const Center(
                        child: Icon(Icons.fitness_center_rounded, size: 28, color: Color(0xFF00E5FF)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'FITFLOW · ADMINS CT',
                                style: alnText(20, weight: FontWeight.w900, color: Colors.white, spacing: 1.1),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.5)),
                                ),
                                child: Text(
                                  'GESTORES DE CT',
                                  style: alnText(10, weight: FontWeight.w800, color: const Color(0xFFF59E0B)),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Color(0xFF10B981),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _lastUpdated == null
                                          ? 'AUTO-SYNC · 12s'
                                          : 'AUTO-SYNC · ${_lastUpdated!.hour.toString().padLeft(2, '0')}:${_lastUpdated!.minute.toString().padLeft(2, '0')}:${_lastUpdated!.second.toString().padLeft(2, '0')}',
                                      style: alnText(10, weight: FontWeight.w700, color: const Color(0xFF10B981)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Painel exclusivo de administradores e donos de CTs do FitFlow com atualização automática em tempo real.',
                            style: alnText(12.5, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    IconButton(
                      onPressed: _isLoading ? null : () => _loadUsers(),
                      tooltip: 'Sincronizar agora',
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                        side: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.4)),
                      ),
                      icon: _isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00E5FF)),
                            )
                          : const Icon(Icons.sync_rounded, size: 18, color: Color(0xFF00E5FF)),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Cards de Métricas no Topo (Exclusivo Admin CT)
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 760;
                  final kpis = [
                    _buildMetricCard(
                      title: 'ADMINS CT',
                      value: '$_totalCount',
                      subtitle: 'Gestores cadastrados',
                      icon: Icons.admin_panel_settings_rounded,
                      color: const Color(0xFFF59E0B),
                    ),
                    _buildMetricCard(
                      title: 'ATIVOS',
                      value: '$_activeCount',
                      subtitle: 'Acesso liberado',
                      icon: Icons.verified_user_rounded,
                      color: const Color(0xFF10B981),
                    ),
                    _buildMetricCard(
                      title: 'INATIVOS',
                      value: '$_inactiveCount',
                      subtitle: 'Bloqueados / suspensos',
                      icon: Icons.block_rounded,
                      color: const Color(0xFFEF4444),
                    ),
                    _buildMetricCard(
                      title: 'CTs VINCULADOS',
                      value: '$_ctsCount',
                      subtitle: 'Academias com gestão',
                      icon: Icons.fitness_center_rounded,
                      color: const Color(0xFF00E5FF),
                    ),
                  ];

                  if (isWide) {
                    return Row(
                      children: [
                        for (int i = 0; i < kpis.length; i++) ...[
                          Expanded(child: kpis[i]),
                          if (i < kpis.length - 1) const SizedBox(width: 12),
                        ],
                      ],
                    );
                  }
                  return GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.9,
                    children: kpis,
                  );
                },
              ),

              const SizedBox(height: 20),

              // Barra de Filtros e Busca
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF13151D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        // Campo de Busca
                        Expanded(
                          flex: 5,
                          child: TextField(
                            controller: _searchCtrl,
                            style: alnText(13),
                            decoration: InputDecoration(
                              hintText: 'Buscar por nome, e-mail, telefone ou CT...',
                              hintStyle: alnText(13, color: Colors.white38),
                              prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF00E5FF)),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded, size: 16),
                                      onPressed: () => _searchCtrl.clear(),
                                    )
                                  : null,
                              filled: true,
                              fillColor: const Color(0xFF0F1117),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Colors.white12),
                              ),
                              focusedBorder: const OutlineInputBorder(
                                borderRadius: BorderRadius.all(Radius.circular(10)),
                                borderSide: BorderSide(color: Color(0xFF00E5FF)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Dropdown de Filtro por Academia / CT
                        Expanded(
                          flex: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F1117),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String?>(
                                value: _selectedOrgId,
                                isExpanded: true,
                                dropdownColor: const Color(0xFF161822),
                                icon: const Icon(Icons.arrow_drop_down, color: Color(0xFF00E5FF)),
                                hint: Row(
                                  children: [
                                    const Icon(Icons.business_rounded, size: 16, color: kAlnTextSec),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Todas as Academias / CTs',
                                        style: alnText(13, color: Colors.white70),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                items: [
                                  DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('Todas as Academias / CTs', style: alnText(13)),
                                  ),
                                  ..._organizations.map((org) {
                                    final orgVal = '${org['_id'] ?? org['id'] ?? org['slug'] ?? ''}';
                                    return DropdownMenuItem<String?>(
                                      value: orgVal,
                                      child: Row(
                                        children: [
                                          const Icon(Icons.fitness_center_rounded, size: 14, color: Color(0xFF00E5FF)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${org['name'] ?? org['appName'] ?? orgVal}',
                                              style: alnText(13),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                                onChanged: (val) {
                                  setState(() => _selectedOrgId = val);
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Abas de Filtro por Status (exclusivo Admin CT)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildStatusChip('Todos (${_users.length})', 'all', Icons.admin_panel_settings_rounded, const Color(0xFF00E5FF)),
                          const SizedBox(width: 8),
                          _buildStatusChip('Ativos ($_activeCount)', 'active', Icons.check_circle_outline_rounded, const Color(0xFF10B981)),
                          const SizedBox(width: 8),
                          _buildStatusChip('Inativos ($_inactiveCount)', 'inactive', Icons.cancel_outlined, const Color(0xFFEF4444)),
                          const SizedBox(width: 8),
                          _buildStatusChip('Inadimplentes', 'late', Icons.warning_amber_rounded, const Color(0xFFF59E0B)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Lista de Usuários
              if (_isLoading)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 60),
                  child: const Center(
                    child: Column(
                      children: [
                        CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF00E5FF)),
                        SizedBox(height: 16),
                        Text('Carregando usuários do FitFlow...', style: TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ),
                )
              else if (_error != null)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(_error!, style: alnText(13, color: const Color(0xFFFCA5A5)))),
                      FilledButton(
                        onPressed: _loadUsers,
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                        child: const Text('Tentar Novamente'),
                      ),
                    ],
                  ),
                )
              else if (filtered.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF13151D),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(Icons.person_search_rounded, size: 48, color: Colors.white24),
                        const SizedBox(height: 12),
                        Text(
                          'Nenhum usuário encontrado com os filtros selecionados.',
                          style: alnText(15, weight: FontWeight.w700, color: Colors.white70),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tente limpar a pesquisa ou selecionar outra academia / papel.',
                          style: alnText(12.5, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _searchCtrl.clear();
                              _selectedOrgId = null;
                              _selectedStatus = 'all';
                            });
                          },
                          child: const Text('Limpar Filtros'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Exibindo ${filtered.length} de $_totalCount administradores de CT',
                          style: alnText(12.5, color: kAlnTextSec, weight: FontWeight.w600),
                        ),
                        const Spacer(),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 1160
                            ? 3
                            : (constraints.maxWidth >= 740 ? 2 : 1);
                        if (cols == 1) {
                          return Column(
                            children: [
                              for (final u in filtered)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _buildUserCard(u as Map<String, dynamic>),
                                ),
                            ],
                          );
                        }
                        final rows = <Widget>[];
                        for (int i = 0; i < filtered.length; i += cols) {
                          final slice = filtered.sublist(
                            i,
                            (i + cols > filtered.length) ? filtered.length : i + cols,
                          );
                          rows.add(
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (int j = 0; j < cols; j++) ...[
                                    if (j < slice.length)
                                      Expanded(child: _buildUserCard(slice[j] as Map<String, dynamic>))
                                    else
                                      const Expanded(child: SizedBox.shrink()),
                                    if (j < cols - 1) const SizedBox(width: 14),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }
                        return Column(children: rows);
                      },
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChip(String label, String statusKey, IconData icon, Color accent) {
    final isSelected = _selectedStatus == statusKey;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: isSelected ? accent : kAlnTextSec),
          const SizedBox(width: 6),
          Text(label, style: alnText(12, weight: isSelected ? FontWeight.w700 : FontWeight.w500, color: isSelected ? Colors.white : Colors.white70)),
        ],
      ),
      selected: isSelected,
      selectedColor: accent.withValues(alpha: 0.2),
      backgroundColor: const Color(0xFF0F1117),
      side: BorderSide(
        color: isSelected ? accent : Colors.white12,
      ),
      onSelected: (_) {
        setState(() => _selectedStatus = statusKey);
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF13151D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: alnText(10.5, weight: FontWeight.w800, color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: alnText(24, weight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: alnText(11, color: kAlnTextSec),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> u) {
    final hasPhone = '${u['phone'] ?? ''}'.trim().isNotEmpty;
    final orgName = '${u['organizationName'] ?? 'Sem CT'}';
    final email = '${u['email'] ?? ''}';
    final phone = '${u['phone'] ?? ''}';
    final isActive = u['active'] != false;
    final accent = isActive ? const Color(0xFFF59E0B) : const Color(0xFFEF4444);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openUserDetailScreen(u),
        borderRadius: BorderRadius.circular(16),
        hoverColor: const Color(0xFF00E5FF).withValues(alpha: 0.04),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: isActive ? 1.0 : 0.72,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF151822),
                  const Color(0xFF101218),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isActive
                    ? Colors.white.withValues(alpha: 0.09)
                    : const Color(0xFFEF4444).withValues(alpha: 0.35),
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Barra superior de destaque
                Container(
                  height: 3,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isActive
                          ? const [Color(0xFFF59E0B), Color(0xFF00E5FF)]
                          : const [Color(0xFFEF4444), Color(0xFFF97316)],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.5),
                            ),
                            child: _buildUserAvatar(u, size: 46),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${u['name'] ?? 'Admin CT'}',
                                  style: alnText(15.5, weight: FontWeight.w800, color: Colors.white),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.admin_panel_settings_rounded, size: 11, color: Color(0xFFF59E0B)),
                                          const SizedBox(width: 4),
                                          Text('ADMIN CT', style: alnText(10, weight: FontWeight.w800, color: const Color(0xFFF59E0B))),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: (isActive ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: (isActive ? const Color(0xFF10B981) : const Color(0xFFEF4444)).withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Text(
                                        isActive ? 'ATIVO' : 'INATIVO',
                                        style: alnText(
                                          10,
                                          weight: FontWeight.w800,
                                          color: isActive ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Badge do CT
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00E5FF).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.22)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.fitness_center_rounded, size: 15, color: Color(0xFF00E5FF)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                orgName,
                                style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFF00E5FF)),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (email.isNotEmpty)
                        InkWell(
                          onTap: () => _copyToClipboard(email, 'E-mail'),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                const Icon(Icons.alternate_email_rounded, size: 14, color: Colors.white38),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    email,
                                    style: alnText(12, color: kAlnTextSec),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const Icon(Icons.copy_rounded, size: 12, color: Colors.white24),
                              ],
                            ),
                          ),
                        ),
                      if (hasPhone) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.phone_rounded, size: 14, color: Colors.white38),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                phone,
                                style: alnText(12, color: kAlnTextSec),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      const Divider(color: Colors.white10, height: 1),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          IconButton(
                            icon: Icon(
                              isActive ? Icons.check_circle_rounded : Icons.cancel_outlined,
                              size: 19,
                              color: isActive ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                            ),
                            tooltip: isActive ? 'Desativar acesso' : 'Ativar acesso',
                            onPressed: () => _toggleUserActiveStatus(u),
                            visualDensity: VisualDensity.compact,
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFFF59E0B)),
                            tooltip: 'Editar Admin',
                            onPressed: () => _openEditUserDialog(u),
                            visualDensity: VisualDensity.compact,
                          ),
                          if (hasPhone)
                            IconButton(
                              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: Color(0xFF22C55E)),
                              tooltip: 'WhatsApp ($phone)',
                              onPressed: () => _openWhatsApp(phone),
                              visualDensity: VisualDensity.compact,
                            ),
                          IconButton(
                            icon: const Icon(Icons.info_outline_rounded, size: 18, color: Colors.white54),
                            tooltip: 'Resumo Rápido',
                            onPressed: () => _showUserDetailsDialog(u),
                            visualDensity: VisualDensity.compact,
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            onPressed: () => _openUserDetailScreen(u),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF00E5FF).withValues(alpha: 0.14),
                              foregroundColor: const Color(0xFF00E5FF),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                                side: BorderSide(color: const Color(0xFF00E5FF).withValues(alpha: 0.35)),
                              ),
                            ),
                            icon: const Icon(Icons.open_in_new_rounded, size: 14),
                            label: Text('Gerenciar', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFF00E5FF))),
                          ),
                        ],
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
}

/// Diálogo completo para edição de usuário do FitFlow, exatamente igual ao FGA Admin:
/// Permite alterar e-mail, nome de usuário, nova senha, nível de acesso, slug da organização e acessos extras.
class _FitflowUserEditDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> user;
  final List<dynamic> organizations;
  final VoidCallback onUserSaved;

  const _FitflowUserEditDialog({
    required this.user,
    required this.organizations,
    required this.onUserSaved,
  });

  @override
  ConsumerState<_FitflowUserEditDialog> createState() => _FitflowUserEditDialogState();
}

class _FitflowUserEditDialogState extends ConsumerState<_FitflowUserEditDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailCtrl;
  late final TextEditingController _usernameCtrl;
  final _passwordCtrl = TextEditingController();
  late final TextEditingController _orgSlugCtrl;

  late String _selectedRole;
  late bool _isActive;
  bool _obscurePassword = true;
  bool _isSaving = false;
  final Map<String, String?> _extraAppSelections = {};
  String? _selectedQuickOrgSlug;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.user['email']?.toString() ?? '');
    _usernameCtrl = TextEditingController(
      text: widget.user['username']?.toString() ?? widget.user['name']?.toString() ?? '',
    );
    final initialSlug = widget.user['organizationSlug']?.toString() ??
        widget.user['organization_slug']?.toString() ??
        '';
    _orgSlugCtrl = TextEditingController(text: initialSlug);

    final rawRole = widget.user['role']?.toString() ?? 'fitflow_user';
    _selectedRole = rawRole.isNotEmpty ? rawRole : 'fitflow_user';

    _isActive = widget.user['active'] != false;

    // Acessos extras iniciais
    final currentExtra = (widget.user['extra_apps'] as List<dynamic>?) ?? [];
    for (final ea in currentExtra) {
      if (ea is Map) {
        final eaApp = ea['app']?.toString();
        final eaRole = ea['role']?.toString();
        if (eaApp != null && eaApp.isNotEmpty) {
          _extraAppSelections[eaApp] = eaRole;
        }
      }
    }

    // Se o slug corresponder a alguma organização cadastrada, pré-seleciona
    if (initialSlug.isNotEmpty) {
      for (final o in widget.organizations) {
        final s = '${o['slug'] ?? o['subdomain'] ?? ''}'.trim().toLowerCase();
        if (s.isNotEmpty && s == initialSlug.toLowerCase()) {
          _selectedQuickOrgSlug = s;
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _orgSlugCtrl.dispose();
    super.dispose();
  }

  InputDecoration _inputDeco({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: kAlnTextSec, fontSize: 13),
      hintText: hintText,
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
      prefixIcon: Icon(icon, color: const Color(0xFF00E5FF), size: 18),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFF16161C),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF00E5FF), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
      ),
    );
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      final userId = (widget.user['id'] is int)
          ? widget.user['id'] as int
          : int.tryParse('${widget.user['id']}') ?? 0;

      if (userId == 0) {
        throw Exception('Identificador (ID) do usuário não localizado para edição.');
      }

      final newEmail = _emailCtrl.text.trim();
      final newUsername = _usernameCtrl.text.trim();
      final newOrgSlug = _orgSlugCtrl.text.trim().isEmpty ? null : _orgSlugCtrl.text.trim();
      final newPassword = _passwordCtrl.text.trim().isEmpty ? null : _passwordCtrl.text.trim();

      // 1. Atualizar dados principais
      await authService.updateUser(
        token: token,
        id: userId,
        email: newEmail,
        username: newUsername,
        role: _selectedRole,
        organizationSlug: newOrgSlug,
        active: _isActive,
        password: newPassword,
      );

      // 2. Sincronizar acessos extras
      final currentExtra = (widget.user['extra_apps'] as List<dynamic>?) ?? [];
      final currentExtraApps = currentExtra
          .map((e) => e is Map ? e['app']?.toString() ?? '' : '')
          .where((e) => e.isNotEmpty)
          .toSet();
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

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Usuário FitFlow atualizado com sucesso!'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onUserSaved();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar usuário: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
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
    final roleOptions = <String, String>{
      'fitflow_admin': 'Administrador FitFlow',
      'fitflow_manager': 'Gerente FitFlow',
      'fitflow_user': 'Aluno / Usuário FitFlow',
      'flowos_admin': 'Admin FlowOS (Super Admin)',
    };
    if (!roleOptions.containsKey(_selectedRole) && _selectedRole.isNotEmpty) {
      roleOptions[_selectedRole] = _selectedRole;
    }

    final extraAppOptions = [
      {
        'app': 'barberflow',
        'label': 'BarberFlow',
        'subtitle': 'Agenda e gestão para barbearias',
        'icon': Icons.content_cut_rounded,
        'color': const Color(0xFF3B82F6),
        'defaultRole': 'barber_admin'
      },
      {
        'app': 'grillflow',
        'label': 'GrillFlow',
        'subtitle': 'Gestão e comando de restaurantes',
        'icon': Icons.restaurant_rounded,
        'color': const Color(0xFFEC4899),
        'defaultRole': 'grill_admin'
      },
      {
        'app': 'tracker',
        'label': 'Guardian / Sentinela',
        'subtitle': 'Rastreamento veicular e telemetria',
        'icon': Icons.gps_fixed_rounded,
        'color': const Color(0xFF10B981),
        'defaultRole': 'tracker_admin'
      },
      {
        'app': 'alinhamento',
        'label': 'Triforce (Alinhamento)',
        'subtitle': 'CRM e diagnóstico comercial',
        'icon': Icons.auto_awesome_rounded,
        'color': const Color(0xFF8B5CF6),
        'defaultRole': 'alinhamento_admin'
      },
      {
        'app': 'flowos',
        'label': 'FGA OS Admin',
        'subtitle': 'Painel central do ecossistema',
        'icon': Icons.hub_rounded,
        'color': const Color(0xFFA855F7),
        'defaultRole': 'flowos_admin'
      },
    ];

    return Dialog(
      backgroundColor: const Color(0xFF13151D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 580,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabeçalho do Modal
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.08),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                border: const Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.edit_outlined, color: Color(0xFF00E5FF), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Editar Usuário FitFlow',
                          style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.user['email'] ?? ''}',
                          style: alnText(12, color: const Color(0xFF00E5FF)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                    tooltip: 'Fechar',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Conteúdo Rolável
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // SEÇÃO 1: CREDENCIAIS
                      Row(
                        children: [
                          const Icon(Icons.badge_outlined, size: 16, color: Color(0xFF00E5FF)),
                          const SizedBox(width: 8),
                          Text(
                            'Credenciais e Identificação',
                            style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: _inputDeco(
                          label: 'E-mail',
                          icon: Icons.email_outlined,
                        ),
                        validator: (val) => validateEmail(val, emptyMessage: 'E-mail é obrigatório'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _usernameCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: _inputDeco(
                          label: 'Nome de Usuário',
                          icon: Icons.person_outline,
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) return 'Nome de usuário é obrigatório';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: _inputDeco(
                          label: 'Nova Senha',
                          icon: Icons.lock_outline,
                          hintText: 'Deixe em branco para manter a senha atual',
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                              color: kAlnTextSec,
                              size: 18,
                            ),
                            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),
                      const Divider(color: Colors.white12),
                      const SizedBox(height: 16),

                      // SEÇÃO 2: NÍVEL DE ACESSO E ACADEMIA
                      Row(
                        children: [
                          const Icon(Icons.admin_panel_settings_outlined, size: 16, color: Color(0xFF00E5FF)),
                          const SizedBox(width: 8),
                          Text(
                            'Nível de Acesso e Academia',
                            style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedRole,
                        dropdownColor: const Color(0xFF16161C),
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: _inputDeco(
                          label: 'Nível de Acesso (Role)',
                          icon: Icons.shield_outlined,
                        ),
                        items: roleOptions.entries.map((e) {
                          return DropdownMenuItem<String>(
                            value: e.key,
                            child: Text(e.value),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedRole = val);
                        },
                      ),
                      const SizedBox(height: 12),

                      if (widget.organizations.isNotEmpty) ...[
                        DropdownButtonFormField<String>(
                          initialValue: _selectedQuickOrgSlug,
                          dropdownColor: const Color(0xFF16161C),
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: _inputDeco(
                            label: 'Vincular Academia Cadastrada (Opcional)',
                            icon: Icons.fitness_center_rounded,
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('-- Selecionar da lista para auto-preencher --', style: TextStyle(color: Colors.white38)),
                            ),
                            ...widget.organizations.map((o) {
                              final slug = '${o['slug'] ?? o['subdomain'] ?? ''}'.trim().toLowerCase();
                              final name = '${o['name'] ?? slug}'.trim();
                              return DropdownMenuItem<String>(
                                value: slug,
                                child: Text('$name ($slug)', overflow: TextOverflow.ellipsis),
                              );
                            }),
                          ],
                          onChanged: (val) {
                            setState(() {
                              _selectedQuickOrgSlug = val;
                              if (val != null && val.isNotEmpty) {
                                _orgSlugCtrl.text = val;
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                      ],

                      TextFormField(
                        controller: _orgSlugCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: _inputDeco(
                          label: 'Slug da Organização (ex: ct-feras)',
                          icon: Icons.business_outlined,
                          hintText: 'Identificador da academia no FitFlow',
                        ),
                      ),
                      const SizedBox(height: 12),

                      SwitchListTile(
                        title: const Text('Status da Conta Ativa', style: TextStyle(color: Colors.white, fontSize: 13.5)),
                        subtitle: const Text(
                          'Se inativo, o usuário não conseguirá acessar o aplicativo.',
                          style: TextStyle(color: kAlnTextSec, fontSize: 11.5),
                        ),
                        value: _isActive,
                        activeThumbColor: const Color(0xFF00E5FF),
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) => setState(() => _isActive = val),
                      ),

                      const SizedBox(height: 20),
                      const Divider(color: Colors.white12),
                      const SizedBox(height: 16),

                      // SEÇÃO 3: ACESSOS EXTRAS
                      Row(
                        children: [
                          const Icon(Icons.extension_rounded, size: 16, color: Color(0xFF00E5FF)),
                          const SizedBox(width: 8),
                          Text(
                            'Acessos Extras a Outros Apps',
                            style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Permite que este usuário faça login em outros aplicativos do ecossistema FlowOS usando as mesmas credenciais.',
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 12),

                      ...extraAppOptions.map((opt) {
                        final appName = opt['app'] as String;
                        final label = opt['label'] as String;
                        final subtitle = opt['subtitle'] as String;
                        final icon = opt['icon'] as IconData;
                        final appColor = opt['color'] as Color;
                        final isSelected = _extraAppSelections.containsKey(appName);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? appColor.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.02),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected ? appColor.withValues(alpha: 0.5) : Colors.white10,
                            ),
                          ),
                          child: CheckboxListTile(
                            title: Row(
                              children: [
                                Icon(icon, color: isSelected ? appColor : Colors.white38, size: 18),
                                const SizedBox(width: 10),
                                Text(
                                  label,
                                  style: alnText(
                                    13,
                                    weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                    color: isSelected ? Colors.white : Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(left: 28, top: 2),
                              child: Text(
                                subtitle,
                                style: alnText(11, color: kAlnTextSec),
                              ),
                            ),
                            value: isSelected,
                            activeColor: appColor,
                            checkColor: Colors.black,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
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

            // Rodapé com Ações
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Color(0xFF0F1015),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(15)),
                border: Border(top: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    child: Text('Cancelar', style: alnText(12.5, color: kAlnTextSec, weight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _handleSave,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF00E5FF),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                          )
                        : const Icon(Icons.check_rounded, size: 16),
                    label: Text(
                      _isSaving ? 'Salvando...' : 'Salvar Alterações',
                      style: alnText(12.5, weight: FontWeight.w800, color: Colors.black),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
