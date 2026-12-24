import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../bioflow/data/bioflow_repository.dart';
import '../../imobgrowth/data/imobgrowth_repository.dart';
import 'aln_page_widgets.dart';

/// Tela genérica do Triforce Operação para gestão de usuários de plataformas (GrillFlow, AutoFlow, ConectaPlay).
class TriforcePlatformUsersScreen extends ConsumerStatefulWidget {
  final String platformSlug; // 'grillflow' | 'autoflow' | 'conectaplay' | 'imobgrowth'

  /// Só o corpo (sem AlnScaffold/AppBar): usado dentro da página unificada Clientes & Leads.
  final bool embedded;

  /// Já abre filtrado por essa organização (restaurante/cliente).
  final String? initialOrgSlug;

  /// `false` esconde "Novo usuário": logins que nascem no cadastro do cliente.
  final bool podeCriar;

  const TriforcePlatformUsersScreen({
    super.key,
    required this.platformSlug,
    this.podeCriar = true,
    this.embedded = false,
    this.initialOrgSlug,
  });

  @override
  ConsumerState<TriforcePlatformUsersScreen> createState() =>
      _TriforcePlatformUsersScreenState();
}

class _TriforcePlatformUsersScreenState
    extends ConsumerState<TriforcePlatformUsersScreen> {
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _reloadPending = false;
  String? _error;
  Timer? _autoRefreshTimer;
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _organizations = [];

  final _searchCtrl = TextEditingController();
  String _selectedRole = 'all';
  String _selectedStatus = 'all';
  String? _selectedOrgSlug;

  bool get _isGrill => widget.platformSlug == 'grillflow';
  bool get _isBioFlow => widget.platformSlug == 'bioflow';
  bool get _isAutoflow => widget.platformSlug == 'autoflow';

  /// Valor do seletor de revenda para "cadastrar uma nova".
  static const _newAgency = '__nova__';
  String get _title => switch (widget.platformSlug) {
    'grillflow' => 'GrillFlow • Usuários',
    'conectaplay' => 'ConectaPlay • Usuários',
    'bioflow' => 'BioFlow • Usuários',
    'corretorlink' => 'CorretorLink • Usuários',
    'imobgrowth' => 'ImobGrowth • Usuários',
    _ => 'AutoFlow • Usuários',
  };
  String get _subtitle => switch (widget.platformSlug) {
    'grillflow' => 'Gestão operacional de contas e restaurantes',
    'conectaplay' => 'Gestão operacional de contas e assinantes de streaming',
    'bioflow' => 'Gestão operacional de contas e criadores de BioSites',
    'corretorlink' => 'Gestão operacional de contas de corretores e imobiliárias',
    'imobgrowth' => 'Gestão operacional de contas dos corretores clientes',
    _ => 'Gestão operacional de contas e revendas',
  };
  String get _orgLabel => switch (widget.platformSlug) {
    'grillflow' => 'Restaurantes',
    'conectaplay' => 'Assinaturas',
    'bioflow' => 'BioSites',
    'corretorlink' => 'Imobiliárias',
    'imobgrowth' => 'Corretores',
    _ => 'Revendas',
  };
  Color get _accentColor => switch (widget.platformSlug) {
    'grillflow' => const Color(0xFFFF6B00),
    'conectaplay' => const Color(0xFF38BDF8),
    'bioflow' => const Color(0xFF8B5CF6),
    'corretorlink' => const Color(0xFF0EA5E9),
    'imobgrowth' => const Color(0xFF0EA5E9),
    _ => const Color(0xFF10B981),
  };
  IconData get _icon => switch (widget.platformSlug) {
    'grillflow' => Icons.restaurant_rounded,
    'conectaplay' => Icons.play_circle_fill_rounded,
    'bioflow' => Icons.qr_code_2_rounded,
    'corretorlink' => Icons.apartment_rounded,
    'imobgrowth' => Icons.real_estate_agent_rounded,
    _ => Icons.directions_car_filled_rounded,
  };

  @override
  void initState() {
    super.initState();
    _selectedOrgSlug = widget.initialOrgSlug;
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
  void didUpdateWidget(covariant TriforcePlatformUsersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.platformSlug != widget.platformSlug || oldWidget.initialOrgSlug != widget.initialOrgSlug) {
      _selectedOrgSlug = widget.initialOrgSlug;
      _selectedRole = 'all';
      _selectedStatus = 'all';
      _searchCtrl.clear();
      _loadData();
    }
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    // Pedido no meio de uma carga não se perde: roda de novo ao terminar.
    if (_isRefreshing) {
      _reloadPending = true;
      return;
    }
    _isRefreshing = true;
    var failed = false;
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

      final orgs = <Map<String, dynamic>>[];
      final orgBySlug = <String, Map<String, dynamic>>{};

      if (_isGrill) {
        try {
          final orgsRes = await convex.query('grill:listOrganizations', {});
          if (orgsRes is List) {
            for (final o in orgsRes) {
              if (o is Map) {
                final map = Map<String, dynamic>.from(o);
                orgs.add(map);
                final slug = '${map['slug'] ?? ''}'.trim().toLowerCase();
                if (slug.isNotEmpty) orgBySlug[slug] = map;
              }
            }
          }
        } catch (e) {
          debugPrint('[PlatformUsers] Aviso grill:listOrganizations: $e');
          failed = true;
        }
      }

      if (_isAutoflow) {
        try {
          for (final agency in await authService.getAutoflowAgencies()) {
            orgs.add(agency);
            final slug = '${agency['slug'] ?? ''}'.trim().toLowerCase();
            if (slug.isNotEmpty) orgBySlug[slug] = agency;
          }
        } catch (e) {
          debugPrint('[PlatformUsers] Aviso getAutoflowAgencies: $e');
          failed = true;
        }
      }

      // A logo do corretor fica no cadastro do cliente, não no login.
      if (widget.platformSlug == 'imobgrowth') {
        try {
          for (final t in await ref.read(imobGrowthRepositoryProvider).adminListTenants()) {
            final org = <String, dynamic>{'slug': t.slug, 'name': t.name, 'logoUrl': t.logoUrl};
            orgs.add(org);
            final slug = t.slug.trim().toLowerCase();
            if (slug.isNotEmpty) orgBySlug[slug] = org;
          }
        } catch (e) {
          debugPrint('[PlatformUsers] Aviso imob:adminListTenants: $e');
          failed = true;
        }
      }

      final usersMap = <String, Map<String, dynamic>>{};
      final appKey = widget.platformSlug;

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
            : (slug.isNotEmpty ? slug.toUpperCase() : 'Sem vínculo');

        usersMap[email] = {
          'id': u['id'],
          'username': u['username'] ?? u['name'] ?? email.split('@')[0],
          'name': u['username'] ?? u['name'] ?? email.split('@')[0],
          'email': u['email'] ?? email,
          'role': role.isNotEmpty ? role : appKey,
          'organizationSlug': slug,
          'rawOrganizationSlug': '${u['organization_slug'] ?? ''}',
          'organizationName': orgName,
          'app': '${u['app'] ?? ''}'.trim().toLowerCase(),
          'extraOnly': '${u['app'] ?? ''}'.trim().toLowerCase() != appKey &&
              (u['extra_apps'] as List? ?? []).any((e) => e is Map && '${e['app']}'.toLowerCase() == appKey),
          'active': u['active'] != false,
          'photoUrl': u['photo_url'],
          'logoUrl': org?['logoUrl'],
          'createdAt': u['created_at'],
        };
      }

      try {
        final authUsers =
            await authService.getUsers(token: token, app: appKey);
        for (final u in authUsers) {
          addUserEntry(u);
        }
      } catch (e) {
        debugPrint('[PlatformUsers] Aviso getUsers($appKey): $e');
        failed = true;
      }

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
            final matches = app == appKey ||
                role.startsWith(switch (appKey) {
                  'grillflow' => 'grill',
                  'corretorlink' => 'corretor',
                  _ => appKey,
                }) ||
                extraApps.contains(appKey);
            if (matches) addUserEntry(u);
          }
        } catch (_) {
          failed = true;
        }
      }

      // Recarga automática que falhou não troca a lista boa por uma incompleta.
      if (silent && failed) return;

      if (mounted) {
        setState(() {
          _error = null;
          _users = usersMap.values.toList();
          _organizations = orgs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _error = 'Erro ao carregar usuários: $e';
          _isLoading = false;
        });
      }
    } finally {
      _isRefreshing = false;
      if (_reloadPending && mounted) {
        _reloadPending = false;
        _loadData(silent: true);
      }
    }
  }

  List<Map<String, dynamic>> _getFilteredUsers() {
    final query = _searchCtrl.text.trim().toLowerCase();
    return _users.where((u) {
      final role = '${u['role'] ?? ''}'.toLowerCase();
      final isActive = u['active'] != false;
      final orgSlug = '${u['organizationSlug'] ?? ''}'.toLowerCase();

      if (_selectedRole == 'admin' && !role.contains('admin')) return false;
      if (_selectedRole == 'staff' && role.contains('admin')) return false;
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
            role.contains(query);
      }
      return true;
    }).toList();
  }

  Future<void> _openCreateUserDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    List<BioSite> bioSites = [];
    String? selectedSiteId;

    if (_isBioFlow) {
      try {
        bioSites = await BioFlowRepository().listSites();
      } catch (_) {}
    }

    final agencyNameCtrl = TextEditingController();
    final agencySlugCtrl = TextEditingController();
    var autoflowRole = 'autoflow_admin';
    final agencies = {
      for (final o in _organizations) '${o['slug']}': '${o['name'] ?? o['slug']}',
    };
    var agencySlug = agencies.containsKey(_selectedOrgSlug)
        ? _selectedOrgSlug!
        : (agencies.isEmpty ? _newAgency : agencies.keys.first);

    if (!mounted) return;
    var submitting = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          return AlertDialog(
            backgroundColor: const Color(0xFF14161D),
            title: Text(
              'Novo Usuário · ${widget.platformSlug.toUpperCase()}',
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
            ),
            scrollable: true,
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Nome / Usuário',
                      labelStyle: TextStyle(color: Colors.white54),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'E-mail *',
                      labelStyle: TextStyle(color: Colors.white54),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: const InputDecoration(
                      labelText: 'Senha (mín. 6 caracteres) *',
                      labelStyle: TextStyle(color: Colors.white54),
                    ),
                  ),
                  if (_isAutoflow) ...[
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: autoflowRole,
                      dropdownColor: const Color(0xFF1A1D26),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: const InputDecoration(
                        labelText: 'Perfil',
                        labelStyle: TextStyle(color: Colors.white54),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'autoflow_admin', child: Text('Administrador da revenda')),
                        DropdownMenuItem(value: 'autoflow_employee', child: Text('Funcionário')),
                      ],
                      onChanged: (v) => setS(() => autoflowRole = v ?? autoflowRole),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: agencySlug,
                      dropdownColor: const Color(0xFF1A1D26),
                      isExpanded: true,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: const InputDecoration(
                        labelText: 'Revenda *',
                        labelStyle: TextStyle(color: Colors.white54),
                      ),
                      items: [
                        for (final a in agencies.entries)
                          DropdownMenuItem(value: a.key, child: Text(a.value)),
                        const DropdownMenuItem(value: _newAgency, child: Text('+ Nova revenda')),
                      ],
                      onChanged: (v) => setS(() => agencySlug = v ?? agencySlug),
                    ),
                    if (agencySlug == _newAgency) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: agencyNameCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: const InputDecoration(
                          labelText: 'Nome da revenda *',
                          labelStyle: TextStyle(color: Colors.white54),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: agencySlugCtrl,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9-]')),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Endereço curto *',
                          hintText: 'ex.: minha-loja',
                          labelStyle: TextStyle(color: Colors.white54),
                        ),
                      ),
                    ],
                  ],
                  if (_isBioFlow && bioSites.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String?>(
                      initialValue: selectedSiteId,
                      dropdownColor: const Color(0xFF1A1D26),
                      isExpanded: true,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: const InputDecoration(
                        labelText: 'Vincular a um BioSite (opcional)',
                        labelStyle: TextStyle(color: Colors.white54),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Não vincular agora'),
                        ),
                        ...bioSites.map(
                          (s) => DropdownMenuItem<String?>(
                            value: s.id,
                            child: Text('${s.title} (/bio/${s.slug})'),
                          ),
                        ),
                      ],
                      onChanged: (v) => setS(() => selectedSiteId = v),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _accentColor),
                onPressed: submitting
                    ? null
                    : () async {
                        final email = emailCtrl.text.trim().toLowerCase();
                        final pass = passCtrl.text;
                        if (email.isEmpty || !email.contains('@') || pass.length < 6) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Informe e-mail válido e senha com ao menos 6 caracteres.'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                          return;
                        }
                        final isNewAgency = _isAutoflow && agencySlug == _newAgency;
                        final agencyName = agencyNameCtrl.text.trim();
                        final newSlug = agencySlugCtrl.text.trim().toLowerCase();
                        if (isNewAgency && (agencyName.isEmpty || newSlug.isEmpty)) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Informe o nome e o endereço curto da nova revenda.'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                          return;
                        }
                        setS(() => submitting = true);
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          final token = prefs.getString('auth_jwt_token') ?? '';
                          await ref.read(authServiceProvider).createUser(
                                token: token,
                                email: email,
                                password: pass,
                                role: switch (widget.platformSlug) {
                                  'imobgrowth' => 'imobgrowth_admin',
                                  'autoflow' => autoflowRole,
                                  _ => widget.platformSlug,
                                },
                                username: nameCtrl.text.trim().isEmpty ? null : nameCtrl.text.trim(),
                                organizationSlug: !_isAutoflow ? null : (isNewAgency ? newSlug : agencySlug),
                                agencyName: isNewAgency ? agencyName : null,
                              );
                          if (_isBioFlow && selectedSiteId != null) {
                            await BioFlowRepository().assignSiteOwner(
                              siteId: selectedSiteId!,
                              ownerEmail: email,
                            );
                          }
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Usuário criado com sucesso!'),
                                backgroundColor: Color(0xFF00E676),
                              ),
                            );
                            _loadData();
                          }
                        } catch (e) {
                          if (ctx.mounted) setS(() => submitting = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Erro: $e'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        }
                      },
                child: const Text('Criar Usuário'),
              ),
            ],
          );
        },
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    agencyNameCtrl.dispose();
    agencySlugCtrl.dispose();
  }

  Future<void> _openLinkBioSiteDialog(Map<String, dynamic> user) async {
    final userEmail = '${user['email'] ?? ''}'.trim().toLowerCase();
    if (userEmail.isEmpty) return;

    List<BioSite> bioSites = [];
    try {
      bioSites = await BioFlowRepository().listSites();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao listar BioSites: $e'), backgroundColor: Colors.redAccent),
        );
      }
      return;
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: Text(
          'Vincular BioSite a $userEmail',
          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 420,
          child: bioSites.isEmpty
              ? const Text('Nenhum BioSite cadastrado ainda.', style: TextStyle(color: Colors.white70))
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: bioSites.length,
                  separatorBuilder: (_, _) => const Divider(color: Colors.white12),
                  itemBuilder: (_, i) {
                    final s = bioSites[i];
                    final isLinked = s.ownerEmail.toLowerCase() == userEmail;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '/bio/${s.slug} • Dono atual: ${s.ownerEmail}',
                        style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                      ),
                      trailing: isLinked
                          ? const Chip(
                              label: Text('Vinculado', style: TextStyle(fontSize: 11)),
                              backgroundColor: Color(0xFF10B981),
                            )
                          : ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: _accentColor),
                              onPressed: () async {
                                try {
                                  await BioFlowRepository().assignSiteOwner(
                                    siteId: s.id,
                                    ownerEmail: userEmail,
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.of(ctx).pop();
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('${s.title} vinculado a $userEmail!'),
                                        backgroundColor: const Color(0xFF00E676),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.redAccent),
                                    );
                                  }
                                }
                              },
                              child: const Text('Vincular'),
                            ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Fechar')),
        ],
      ),
    );
  }

  int _userIdOf(Map<String, dynamic> user) =>
      user['id'] is int ? user['id'] as int : int.tryParse('${user['id']}') ?? 0;

  String? _orgSlugOf(Map<String, dynamic> user) {
    final slug = '${user['rawOrganizationSlug'] ?? ''}';
    return slug.isEmpty ? null : slug;
  }

  void _showMessage(String text, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<String> _authToken() async =>
      (await SharedPreferences.getInstance()).getString('auth_jwt_token') ?? '';

  Future<void> _openEditUserDialog(Map<String, dynamic> user) async {
    final userId = _userIdOf(user);
    if (userId == 0) return;

    final nameCtrl = TextEditingController(text: '${user['username'] ?? ''}');
    final emailCtrl = TextEditingController(text: '${user['email'] ?? ''}');
    final passCtrl = TextEditingController();
    var role = '${user['role'] ?? widget.platformSlug}';
    const imobRoles = {
      'imobgrowth_admin': 'Gestor',
      'imobgrowth_corretor': 'Corretor',
    };
    final canChangeRole = widget.platformSlug == 'imobgrowth' && imobRoles.containsKey(role);
    var submitting = false;

    InputDecoration decoration(String label) =>
        InputDecoration(labelText: label, labelStyle: const TextStyle(color: Colors.white54));
    const fieldStyle = TextStyle(color: Colors.white, fontSize: 13);

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: const Color(0xFF14161D),
          title: const Text(
            'Editar usuário',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
          ),
          scrollable: true,
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, style: fieldStyle, decoration: decoration('Nome / Usuário')),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  style: fieldStyle,
                  decoration: decoration('E-mail *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  style: fieldStyle,
                  decoration: decoration('Nova senha (deixe em branco para manter)'),
                ),
                if (canChangeRole) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    dropdownColor: const Color(0xFF1A1D26),
                    style: fieldStyle,
                    decoration: decoration('Perfil'),
                    items: [
                      for (final r in imobRoles.entries) DropdownMenuItem(value: r.key, child: Text(r.value)),
                    ],
                    onChanged: (v) => setS(() => role = v ?? role),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _accentColor),
              onPressed: submitting
                  ? null
                  : () async {
                      final email = emailCtrl.text.trim().toLowerCase();
                      final pass = passCtrl.text;
                      if (email.isEmpty || !email.contains('@')) {
                        _showMessage('Informe um e-mail válido.', Colors.redAccent);
                        return;
                      }
                      if (pass.isNotEmpty && pass.length < 6) {
                        _showMessage('A nova senha precisa de ao menos 6 caracteres.', Colors.redAccent);
                        return;
                      }
                      setS(() => submitting = true);
                      try {
                        await ref.read(authServiceProvider).updateUser(
                              token: await _authToken(),
                              id: userId,
                              email: email,
                              username: nameCtrl.text.trim(),
                              role: role,
                              organizationSlug: _orgSlugOf(user),
                              active: user['active'] != false,
                              password: pass,
                            );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        _showMessage('Usuário atualizado!', const Color(0xFF00E676));
                        _loadData(silent: true);
                      } catch (e) {
                        if (ctx.mounted) setS(() => submitting = false);
                        _showMessage('Erro: $e', Colors.redAccent);
                      }
                    },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
  }

  /// Conta de outro app que só aparece aqui por acesso extra perde o acesso, não a conta.
  Future<void> _confirmDeleteUser(Map<String, dynamic> user) async {
    final userId = _userIdOf(user);
    if (userId == 0) return;

    final extraOnly = user['extraOnly'] == true;
    final email = '${user['email'] ?? ''}';
    final lastManager = widget.platformSlug == 'imobgrowth' &&
        user['role'] == 'imobgrowth_admin' &&
        _users
                .where((u) => u['role'] == 'imobgrowth_admin' && u['organizationSlug'] == user['organizationSlug'])
                .length ==
            1;
    final action = extraOnly ? 'Remover acesso' : 'Excluir';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: Text(
          extraOnly ? 'Remover acesso?' : 'Excluir usuário?',
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: Text(
          [
            '${user['name'] ?? ''}\n$email',
            extraOnly
                ? 'A conta é de outro produto: só o acesso a esta plataforma será removido.'
                : 'A conta será apagada. Não dá para desfazer.',
            if (lastManager) 'É o único gestor deste cliente, que ficará sem login.',
          ].join('\n\n'),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final auth = ref.read(authServiceProvider);
      final token = await _authToken();
      if (extraOnly) {
        await auth.removeExtraApp(token: token, userId: userId, app: widget.platformSlug);
      } else {
        await auth.deleteUser(token: token, id: userId);
      }
      if (!mounted) return;
      setState(() => _users.removeWhere((u) => u['id'] == user['id']));
      _showMessage(extraOnly ? 'Acesso removido.' : 'Usuário excluído.', const Color(0xFF00E676));
      _loadData(silent: true);
    } catch (e) {
      _showMessage('Erro: $e', Colors.redAccent);
    }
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
      await ref.read(authServiceProvider).updateUser(
            token: token,
            id: userId,
            email: '${user['email'] ?? ''}',
            username: '${user['username'] ?? user['name'] ?? ''}',
            role: '${user['role'] ?? widget.platformSlug}',
            organizationSlug: _orgSlugOf(user),
            active: newActive,
          );
      if (mounted) {
        setState(() => user['active'] = newActive);
        _loadData(silent: true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newActive ? 'Usuário ativado!' : 'Usuário desativado.',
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = _getFilteredUsers();
    final total = _users.length;
    final active = _users.where((u) => u['active'] != false).length;
    final inactive = total - active;
    final distinctOrgs = _organizations.isNotEmpty
        ? _organizations.length
        : _users
            .map((u) => '${u['organizationSlug'] ?? ''}')
            .where((s) => s.isNotEmpty)
            .toSet()
            .length;

    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: !widget.podeCriar
            ? null
            : FloatingActionButton.extended(
                backgroundColor: _accentColor,
                foregroundColor: Colors.white,
                onPressed: _openCreateUserDialog,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Novo usuário'),
              ),
        body: _buildBody(isDark, filtered, total, active, inactive, distinctOrgs),
      );
    }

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
              child: Icon(_icon, color: _accentColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  Text(
                    _subtitle,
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
          if (widget.podeCriar)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _accentColor,
                foregroundColor: Colors.white,
              ),
              onPressed: _openCreateUserDialog,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
              label: const Text('Novo Usuário', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: _buildBody(isDark, filtered, total, active, inactive, distinctOrgs),
    );
  }

  Widget _buildBody(bool isDark, List<Map<String, dynamic>> filtered, int total, int active, int inactive,
      int distinctOrgs) {
    return _isLoading
          ? Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(_accentColor),
              ),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline,
                          color: Colors.redAccent, size: 48),
                      const SizedBox(height: 12),
                      Text(_error!,
                          style: TextStyle(
                              color: isDark ? Colors.white70 : Colors.black87)),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: _loadData,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: _accentColor),
                        child: const Text('Tentar novamente',
                            style: TextStyle(color: Colors.white)),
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
                          isDark, total, active, inactive, distinctOrgs),
                      const SizedBox(height: 20),
                      _buildFilters(isDark),
                      const SizedBox(height: 16),
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Text(
                              'Nenhum usuário encontrado',
                              style: TextStyle(
                                fontSize: 14,
                                color:
                                    isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) =>
                              _buildUserCard(filtered[i], isDark),
                        ),
                    ],
                  ),
                );
  }

  Widget _buildKpiRow(
      bool isDark, int total, int active, int inactive, int orgsCount) {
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
            _kpi('Total de Usuários', '$total', Icons.people_alt_rounded,
                _accentColor, cardWidth, isDark),
            _kpi('Usuários Ativos', '$active', Icons.check_circle_rounded,
                const Color(0xFF00E676), cardWidth, isDark),
            _kpi('Inativos / Bloq.', '$inactive',
                Icons.pause_circle_filled_rounded, Colors.orangeAccent,
                cardWidth, isDark),
            _kpi(_orgLabel, '$orgsCount', Icons.storefront_rounded,
                const Color(0xFF00E5FF), cardWidth, isDark),
          ],
        );
      },
    );
  }

  Widget _kpi(String label, String value, IconData icon, Color color,
      double width, bool isDark) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12,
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
                Text(value,
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87)),
                Text(label,
                    style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.white54 : Colors.black54),
                    overflow: TextOverflow.ellipsis),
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
          color:
              isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Buscar por nome, e-mail, cargo ou unidade...',
              hintStyle: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white38 : Colors.black38),
              prefixIcon: Icon(Icons.search, size: 20, color: _accentColor),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => _searchCtrl.clear())
                  : null,
              isDense: true,
              border: InputBorder.none,
            ),
            style: TextStyle(
                fontSize: 13, color: isDark ? Colors.white : Colors.black87),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _dropdown(
                isDark: isDark,
                value: _selectedRole,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Cargo: Todos')),
                  DropdownMenuItem(value: 'admin', child: Text('Admins')),
                  DropdownMenuItem(value: 'staff', child: Text('Equipe')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selectedRole = v);
                },
              ),
              _dropdown(
                isDark: isDark,
                value: _selectedStatus,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Status: Todos')),
                  DropdownMenuItem(value: 'active', child: Text('Ativos')),
                  DropdownMenuItem(value: 'inactive', child: Text('Inativos')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _selectedStatus = v);
                },
              ),
              if (_organizations.isNotEmpty)
                _dropdown(
                  isDark: isDark,
                  value: _selectedOrgSlug ?? '__all__',
                  items: [
                    const DropdownMenuItem(
                        value: '__all__', child: Text('Unidade: Todas')),
                    ..._organizations.map((org) {
                      final slug = '${org['slug'] ?? ''}'.trim();
                      final name = '${org['name'] ?? slug}'.trim();
                      return DropdownMenuItem(
                          value: slug,
                          child: Text(name, overflow: TextOverflow.ellipsis));
                    }),
                  ],
                  onChanged: (v) {
                    setState(() => _selectedOrgSlug =
                        (v == null || v == '__all__') ? null : v);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dropdown({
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
              fontSize: 12, color: isDark ? Colors.white : Colors.black87),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user, bool isDark) {
    final name = '${user['name'] ?? 'Usuário'}';
    final email = '${user['email'] ?? ''}';
    final role = '${user['role'] ?? ''}';
    final orgName = '${user['organizationName'] ?? ''}';
    final isActive = user['active'] != false;
    final isSelf = email.toLowerCase() == ref.read(currentUserProvider)?.email.toLowerCase();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color:
              isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black12,
        ),
      ),
      child: Row(
        children: [
          _buildAvatar(user, name),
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
                    _badge(
                      isActive ? 'ATIVO' : 'INATIVO',
                      isActive ? const Color(0xFF00E676) : Colors.redAccent,
                    ),
                    const SizedBox(width: 6),
                    _badge(role.toUpperCase(), _accentColor),
                  ],
                ),
                const SizedBox(height: 3),
                GestureDetector(
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: email));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('E-mail copiado!'),
                        backgroundColor: _accentColor,
                      ),
                    );
                  },
                  child: Text(
                    email,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (orgName.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.storefront_rounded,
                          size: 13,
                          color: isDark ? Colors.white38 : Colors.black38),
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
              ],
            ),
          ),
          if (_isBioFlow)
            IconButton(
              icon: Icon(Icons.link_rounded, color: _accentColor),
              tooltip: 'Vincular BioSite',
              onPressed: () => _openLinkBioSiteDialog(user),
            ),
          IconButton(
            icon: Icon(
              isActive ? Icons.toggle_on_rounded : Icons.toggle_off_rounded,
              color: isActive ? const Color(0xFF00E676) : Colors.grey,
              size: 28,
            ),
            tooltip: isActive ? 'Desativar' : 'Ativar',
            onPressed: () => _toggleUserActive(user),
          ),
          IconButton(
            icon: Icon(Icons.edit_rounded, color: _accentColor, size: 20),
            tooltip: 'Editar',
            onPressed: () => _openEditUserDialog(user),
          ),
          if (!isSelf)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
              tooltip: user['extraOnly'] == true ? 'Remover acesso' : 'Excluir',
              onPressed: () => _confirmDeleteUser(user),
            ),
        ],
      ),
    );
  }

  /// Foto do usuário; sem ela, a logo do cliente; sem as duas (ou com URL quebrada), a inicial.
  Widget _buildAvatar(Map<String, dynamic> user, String name) {
    final photo = '${user['photoUrl'] ?? ''}'.trim();
    final url = photo.isNotEmpty ? photo : '${user['logoUrl'] ?? ''}'.trim();
    final initial = Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : 'U',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: _accentColor),
      ),
    );

    return ClipOval(
      child: Container(
        width: 40,
        height: 40,
        color: _accentColor.withValues(alpha: 0.15),
        child: url.isEmpty
            ? initial
            : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => initial),
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
            fontSize: 9, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}

