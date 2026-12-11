import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';

/// Tela dedicada para visualização e gestão detalhada de um usuário do Agenda OS dentro do Triforce Operação.
class TriforceAgendaUserDetailScreen extends ConsumerStatefulWidget {
  final String userId;
  final Map<String, dynamic>? userData;
  final VoidCallback? onUserUpdated;

  const TriforceAgendaUserDetailScreen({
    super.key,
    required this.userId,
    this.userData,
    this.onUserUpdated,
  });

  @override
  ConsumerState<TriforceAgendaUserDetailScreen> createState() =>
      _TriforceAgendaUserDetailScreenState();
}

class _TriforceAgendaUserDetailScreenState
    extends ConsumerState<TriforceAgendaUserDetailScreen> {
  static const Color _accentColor = Color(0xFF8B5CF6);

  Map<String, dynamic>? _user;
  Map<String, dynamic>? _organization;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _user = widget.userData != null
        ? Map<String, dynamic>.from(widget.userData!)
        : null;
    if (_user?['organization'] is Map) {
      _organization = Map<String, dynamic>.from(_user!['organization'] as Map);
    }
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() => _isLoading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);
      final convex = ref.read(convexClientProvider);

      if (_user == null) {
        final users =
            await authService.getUsers(token: token, app: 'barberflow');
        for (final u in users) {
          if (u is Map && '${u['id']}' == widget.userId) {
            _user = {
              'id': u['id'],
              'username': u['username'] ?? '',
              'name': u['username'] ?? u['email'] ?? 'Usuário',
              'email': u['email'] ?? '',
              'role': u['role'] ?? 'barber',
              'organizationSlug': '${u['organization_slug'] ?? ''}'.toLowerCase(),
              'active': u['active'] != false,
              'createdAt': u['created_at'],
              'lastLoginAt': u['last_login_at'],
              'photoUrl': u['photo_url'],
              'extra_apps': u['extra_apps'] ?? [],
            };
            break;
          }
        }
      }

      final slug = '${_user?['organizationSlug'] ?? ''}'.trim().toLowerCase();
      if (_organization == null && slug.isNotEmpty) {
        final orgs = await convex.query('barber:listOrganizations', {});
        if (orgs is List) {
          for (final o in orgs) {
            if (o is Map && '${o['slug'] ?? ''}'.trim().toLowerCase() == slug) {
              _organization = Map<String, dynamic>.from(o);
              break;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[TriforceAgendaUserDetail] Erro ao carregar detalhes: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateUser({bool? active, String? role}) async {
    if (_user == null || _isSaving) return;
    final id = _user!['id'] is int
        ? _user!['id'] as int
        : int.tryParse('${_user!['id']}') ?? 0;
    if (id == 0) return;

    setState(() => _isSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      final nextActive = active ?? (_user!['active'] != false);
      final nextRole = role ?? '${_user!['role'] ?? 'barber'}';
      final slug = '${_user!['organizationSlug'] ?? ''}'.trim();

      await authService.updateUser(
        token: token,
        id: id,
        email: '${_user!['email'] ?? ''}',
        username: '${_user!['username'] ?? _user!['name'] ?? ''}',
        role: nextRole,
        organizationSlug: slug.isNotEmpty ? slug : null,
        active: nextActive,
      );

      if (mounted) {
        setState(() {
          _user!['active'] = nextActive;
          _user!['role'] = nextRole;
        });
        widget.onUserUpdated?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Usuário atualizado com sucesso!'),
            backgroundColor: Color(0xFF00E676),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar usuário: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _activatePlan(String plan) async {
    final email = '${_user?['email'] ?? ''}'.trim();
    if (email.isEmpty || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:updateUserPlan', {
        'email': email,
        'plan': plan,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Plano ${plan == 'premium' ? 'All Access (Premium)' : 'Agendamentos (Basic)'} ativado por 30 dias!',
            ),
            backgroundColor: const Color(0xFF00E676),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao ativar plano: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado com sucesso!'),
        backgroundColor: _accentColor,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _formatDate(dynamic raw) {
    if (raw == null) return 'Não registrado';
    final str = raw.toString();
    if (str.length >= 10) {
      final parts = str.substring(0, 10).split('-');
      if (parts.length == 3) {
        return '${parts[2]}/${parts[1]}/${parts[0]}';
      }
    }
    return str;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final name = '${_user?['name'] ?? 'Usuário Agenda OS'}';
    final email = '${_user?['email'] ?? 'Sem e-mail'}';
    final role = '${_user?['role'] ?? 'barber'}';
    final isActive = _user?['active'] != false;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B0C10) : const Color(0xFFF8F9FA),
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
                    name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Agenda OS • Detalhes do Usuário',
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
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: isDark ? Colors.white70 : Colors.black87,
          ),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: _accentColor),
            tooltip: 'Recarregar dados',
            onPressed: _loadDetails,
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
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeaderCard(isDark, name, email, role, isActive),
                      const SizedBox(height: 20),
                      _buildActionsSection(isDark, role, isActive),
                      const SizedBox(height: 20),
                      _buildOrganizationSection(isDark),
                      const SizedBox(height: 20),
                      _buildInfoSection(isDark, email, role),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildHeaderCard(
    bool isDark,
    String name,
    String email,
    String role,
    bool isActive,
  ) {
    final photoUrl = '${_user?['photoUrl'] ?? ''}'.trim();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black12,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: _accentColor.withValues(alpha: 0.15),
            backgroundImage:
                photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
            child: photoUrl.isEmpty
                ? Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'A',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: _accentColor,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 20),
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
                      name,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (isActive
                                ? const Color(0xFF00E676)
                                : Colors.redAccent)
                            .withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isActive ? 'ATIVO' : 'INATIVO',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isActive
                              ? const Color(0xFF00E676)
                              : Colors.redAccent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  email,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Cargo atual: $role',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white38 : Colors.black45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionsSection(bool isDark, String role, bool isActive) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ações Operacionais',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed:
                    _isSaving ? null : () => _updateUser(active: !isActive),
                icon: Icon(
                  isActive
                      ? Icons.pause_circle_outline_rounded
                      : Icons.play_circle_outline_rounded,
                  size: 18,
                ),
                label: Text(isActive ? 'Desativar Conta' : 'Ativar Conta'),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isActive ? Colors.orangeAccent : const Color(0xFF00E676),
                  foregroundColor: Colors.black,
                ),
              ),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : () => _activatePlan('basic'),
                icon: const Icon(Icons.event_available_rounded, size: 18),
                label: const Text('Ativar Plano Basic (30d)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF00E5FF),
                  side: const BorderSide(color: Color(0xFF00E5FF)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : () => _activatePlan('premium'),
                icon: const Icon(Icons.workspace_premium_rounded, size: 18),
                label: const Text('Ativar Plano Premium (30d)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _accentColor,
                  side: const BorderSide(color: _accentColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                'Alterar cargo:',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: [
                  'barber_admin',
                  'barber',
                  'barber_receptionist',
                ].contains(role)
                    ? role
                    : 'barber',
                dropdownColor:
                    isDark ? const Color(0xFF14161D) : Colors.white,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'barber_admin',
                    child: Text('Administrador (barber_admin)'),
                  ),
                  DropdownMenuItem(
                    value: 'barber',
                    child: Text('Profissional (barber)'),
                  ),
                  DropdownMenuItem(
                    value: 'barber_receptionist',
                    child: Text('Recepção (barber_receptionist)'),
                  ),
                ],
                onChanged: _isSaving
                    ? null
                    : (val) {
                        if (val != null && val != role) {
                          _updateUser(role: val);
                        }
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrganizationSection(bool isDark) {
    final orgName =
        '${_organization?['name'] ?? _user?['organizationName'] ?? 'Não vinculada'}';
    final orgSlug =
        '${_organization?['slug'] ?? _user?['organizationSlug'] ?? '-'}';
    final packageId = '${_organization?['packageId'] ?? '-'}';
    final versionName = '${_organization?['versionName'] ?? '1.0.0'}';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.storefront_rounded,
                  color: Color(0xFF00E5FF), size: 20),
              const SizedBox(width: 8),
              Text(
                'Estabelecimento Vinculado',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildInfoRow(isDark, 'Nome', orgName),
          _buildInfoRow(isDark, 'Slug', orgSlug),
          if (_organization != null) ...[
            _buildInfoRow(isDark, 'Package ID', packageId),
            _buildInfoRow(isDark, 'Versão White-label', versionName),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoSection(bool isDark, String email, String role) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dados da Conta',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 14),
          _buildInfoRow(
            isDark,
            'ID',
            '${_user?['id'] ?? widget.userId}',
            onCopy: () => _copyToClipboard(
              '${_user?['id'] ?? widget.userId}',
              'ID',
            ),
          ),
          _buildInfoRow(
            isDark,
            'E-mail',
            email,
            onCopy: () => _copyToClipboard(email, 'E-mail'),
          ),
          _buildInfoRow(isDark, 'Cargo', role),
          _buildInfoRow(
            isDark,
            'Criado em',
            _formatDate(_user?['createdAt']),
          ),
          _buildInfoRow(
            isDark,
            'Último login',
            _formatDate(_user?['lastLoginAt']),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    bool isDark,
    String label,
    String value, {
    VoidCallback? onCopy,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white54 : Colors.black54,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ),
          if (onCopy != null)
            IconButton(
              icon: const Icon(Icons.copy, size: 16),
              onPressed: onCopy,
              tooltip: 'Copiar $label',
            ),
        ],
      ),
    );
  }
}

