import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';

/// Tela dedicada para visualização detalhada de um usuário do FitFlow,
/// exibindo dados cadastrais, organização, segmento do negócio, plano,
/// módulos do Command Center, ativação/desativação e histórico de faturamento.
class TriforceFitflowUserDetailScreen extends ConsumerStatefulWidget {
  final String userId;
  final Map<String, dynamic>? userData;
  final VoidCallback? onUserUpdated;

  const TriforceFitflowUserDetailScreen({
    super.key,
    required this.userId,
    this.userData,
    this.onUserUpdated,
  });

  @override
  ConsumerState<TriforceFitflowUserDetailScreen> createState() => _TriforceFitflowUserDetailScreenState();
}

class _TriforceFitflowUserDetailScreenState extends ConsumerState<TriforceFitflowUserDetailScreen> {
  Map<String, dynamic>? _user;
  bool _isLoadingOrg = true;
  bool _isActionLoading = false;
  String? _orgId;
  String? _orgName;
  String? _orgSlug;
  String? _businessType; // 'academia' | 'martial_arts'
  String? _platformPlan; // 'basico' | 'growth' | 'pro' | 'white-label'
  String? _fitflowUserId;
  List<String>? _adminModules;
  bool _adminModulesCustom = false;
  List<dynamic> _invoices = [];
  bool _isLoadingInvoices = false;

  static const Map<String, String> _fitPlanLabels = {
    'basico': 'Starter (Básico)',
    'growth': 'Growth',
    'pro': 'Pro',
    'white-label': 'Elite (White-label)',
  };

  static const Map<String, String> _fitAdminModuleLabels = {
    'members': 'Membros',
    'classes': 'Turmas e Horários',
    'events': 'Eventos',
    'finance': 'Financeiro',
    'store': 'Loja',
    'whatsapp': 'Automação (WhatsApp)',
    'tutorials': 'Tutoriais',
    'site': 'Site',
    'sponsors': 'Patrocinadores',
    'metrics': 'Métricas e BI',
    'share': 'Compartilhar',
    'notifications': 'Notificações',
    'profile': 'Perfil',
  };

  @override
  void initState() {
    super.initState();
    _user = widget.userData != null ? Map<String, dynamic>.from(widget.userData!) : null;
    _loadUserAndOrganization();
  }

  Future<void> _loadUserAndOrganization() async {
    final email = _user?['email']?.toString();
    if (email == null || email.isEmpty) {
      setState(() => _isLoadingOrg = false);
      return;
    }

    setState(() => _isLoadingOrg = true);

    try {
      final convex = ref.read(convexClientProvider);
      final orgVal = await convex.query('api:getFitflowUserOrganizationAdmin', {'email': email});

      if (mounted) {
        if (orgVal is Map) {
          final orgMap = Map<String, dynamic>.from(orgVal);
          setState(() {
            _orgId = orgMap['id']?.toString();
            _orgName = orgMap['name']?.toString();
            _orgSlug = orgMap['slug']?.toString();
            _businessType = orgMap['businessType']?.toString() ?? 'academia';
            _platformPlan = orgMap['platformPlan']?.toString() ?? 'basico';
            _fitflowUserId = orgMap['fitflowUserId']?.toString();
            _adminModules = (orgMap['adminModules'] as List<dynamic>?)?.map((e) => e.toString()).toList();
            _adminModulesCustom = orgMap['adminModulesCustom'] == true;
          });

          if (_orgId != null && _orgId!.isNotEmpty) {
            _loadInvoices(_orgId!);
          }
        } else {
          // Fallback se não retornou organização pela query direta
          final fallbackSlug = _user?['organizationSlug']?.toString() ?? _user?['organization_slug']?.toString();
          if (fallbackSlug != null && fallbackSlug.isNotEmpty) {
            final orgsResult = await convex.query('organizations:list', {});
            if (orgsResult is List) {
              for (final o in orgsResult) {
                final slug = '${o['slug'] ?? o['subdomain'] ?? ''}'.trim().toLowerCase();
                if (slug == fallbackSlug.toLowerCase()) {
                  setState(() {
                    _orgId = '${o['_id'] ?? o['id'] ?? ''}';
                    _orgName = '${o['name'] ?? ''}';
                    _orgSlug = slug;
                    _businessType = '${o['business_type'] ?? 'academia'}';
                    _platformPlan = '${o['platform_plan'] ?? 'basico'}';
                  });
                  if (_orgId != null && _orgId!.isNotEmpty) {
                    _loadInvoices(_orgId!);
                  }
                  break;
                }
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('[FitFlow User Detail] Erro ao carregar organização: $e');
    } finally {
      if (mounted) setState(() => _isLoadingOrg = false);
    }
  }

  Future<void> _loadInvoices(String organizationId) async {
    setState(() => _isLoadingInvoices = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('api:getFitflowOrganizationInvoices', {'organizationId': organizationId});
      if (mounted && result is List) {
        setState(() => _invoices = List<dynamic>.from(result));
      }
    } catch (e) {
      debugPrint('[FitFlow User Detail] Erro ao carregar faturas: $e');
    } finally {
      if (mounted) setState(() => _isLoadingInvoices = false);
    }
  }

  Future<void> _toggleUserActiveStatus() async {
    if (_user == null) return;
    final currentActive = _user!['active'] != false;
    final newActive = !currentActive;
    final userId = (_user!['id'] is int) ? _user!['id'] as int : int.tryParse('${_user!['id']}') ?? 0;
    if (userId == 0) return;

    setState(() => _isActionLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);

      await authService.updateUser(
        token: token,
        id: userId,
        email: _user!['email'] ?? '',
        username: _user!['username'] ?? _user!['name'] ?? '',
        role: _user!['role'] ?? 'fitflow_user',
        organizationSlug: _user!['organizationSlug'] ?? _user!['organization_slug'],
        active: newActive,
      );

      setState(() {
        _user!['active'] = newActive;
      });

      widget.onUserUpdated?.call();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newActive ? 'Usuário ativado com sucesso!' : 'Usuário desativado com sucesso!',
              style: alnText(12.5, weight: FontWeight.w700),
            ),
            backgroundColor: newActive ? const Color(0xFF10B981) : const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao alterar status: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _updateSegment(String newSegment) async {
    if (_orgId == null) return;
    setState(() => _isActionLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:updateFitflowOrganizationBusinessType', {
        'organizationId': _orgId,
        'businessType': newSegment,
      });

      setState(() => _businessType = newSegment);
      widget.onUserUpdated?.call();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Segmento do negócio atualizado com sucesso!'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar segmento: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _showChangeSegmentDialog() async {
    if (_orgId == null) return;
    String selected = _businessType ?? 'academia';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF13151D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
          ),
          title: Row(
            children: [
              const Icon(Icons.category_rounded, color: Color(0xFF00E5FF), size: 22),
              const SizedBox(width: 10),
              Text('Alterar Segmento do Negócio', style: alnText(15, weight: FontWeight.w800, color: Colors.white)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                title: Text('Academia Geral (FitFlow)', style: alnText(13.5, color: Colors.white)),
                subtitle: Text('Musculação, funcional e aulas coletivas tradicionais', style: alnText(11, color: kAlnTextSec)),
                value: 'academia',
                groupValue: selected,
                activeColor: const Color(0xFF00E5FF),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selected = val);
                },
              ),
              RadioListTile<String>(
                title: Text('Artes Marciais / CT (FightFlow)', style: alnText(13.5, color: Colors.white)),
                subtitle: Text('Jiu-jitsu, Muay Thai, Boxe e graduações de faixas', style: alnText(11, color: kAlnTextSec)),
                value: 'martial_arts',
                groupValue: selected,
                activeColor: const Color(0xFF00E5FF),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selected = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar', style: alnText(12, color: kAlnTextSec)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00E5FF), foregroundColor: Colors.black),
              child: Text('Confirmar', style: alnText(12, weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && selected != _businessType) {
      await _updateSegment(selected);
    }
  }

  Future<void> _updatePlan(String newPlan) async {
    if (_orgId == null) return;
    setState(() => _isActionLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:updateFitflowOrganizationPlan', {
        'organizationId': _orgId,
        'plan': newPlan,
      });

      setState(() => _platformPlan = newPlan);
      widget.onUserUpdated?.call();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Plano da plataforma atualizado com sucesso!'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar plano: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _showChangePlanDialog() async {
    if (_orgId == null) return;
    String selected = _platformPlan ?? 'basico';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF13151D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
          ),
          title: Row(
            children: [
              const Icon(Icons.workspace_premium_rounded, color: Color(0xFF00E5FF), size: 22),
              const SizedBox(width: 10),
              Text('Alterar Plano da Plataforma', style: alnText(15, weight: FontWeight.w800, color: Colors.white)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: _fitPlanLabels.entries.map((entry) {
              return RadioListTile<String>(
                title: Text(entry.value, style: alnText(13.5, color: Colors.white)),
                value: entry.key,
                groupValue: selected,
                activeColor: const Color(0xFF00E5FF),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selected = val);
                },
              );
            }).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Cancelar', style: alnText(12, color: kAlnTextSec)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00E5FF), foregroundColor: Colors.black),
              child: Text('Confirmar', style: alnText(12, weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && selected != _platformPlan) {
      await _updatePlan(selected);
    }
  }

  Future<void> _updateAdminModules({List<String>? modules, bool useDefault = false}) async {
    final email = _user?['email']?.toString();
    if (_fitflowUserId == null && email == null) return;

    setState(() => _isActionLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation('api:updateFitflowUserAdminModules', {
        'userId': _fitflowUserId,
        'email': email,
        'modules': modules,
        'useDefault': useDefault,
      });

      if (result is Map) {
        setState(() {
          _adminModules = (result['adminModules'] as List<dynamic>?)?.map((e) => e.toString()).toList();
          _adminModulesCustom = result['adminModulesCustom'] == true;
        });
      }

      widget.onUserUpdated?.call();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Módulos do Command Center atualizados com sucesso!'),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao atualizar módulos: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _showManageModulesDialog() async {
    bool customMode = _adminModulesCustom;
    final Set<String> selectedModules = Set<String>.from(_adminModules ?? const []);

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF13151D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF00E5FF), width: 1.2),
          ),
          title: Row(
            children: [
              const Icon(Icons.dashboard_customize_rounded, color: Color(0xFF00E5FF), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Módulos do Command Center',
                  style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Acesso Personalizado', style: alnText(13.5, color: Colors.white, weight: FontWeight.w700)),
                    subtitle: Text('Desligado = acesso padrão automático pela função do usuário', style: alnText(11, color: kAlnTextSec)),
                    value: customMode,
                    activeThumbColor: const Color(0xFF00E5FF),
                    onChanged: (val) => setDialogState(() => customMode = val),
                  ),
                  if (customMode) ...[
                    const Divider(color: Colors.white12, height: 24),
                    Text(
                      'Selecione os módulos liberados para este usuário:',
                      style: alnText(12, color: const Color(0xFF00E5FF), weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    ..._fitAdminModuleLabels.entries.map((entry) {
                      final isChecked = selectedModules.contains(entry.key);
                      return CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: const Color(0xFF00E5FF),
                        checkColor: Colors.black,
                        title: Text(entry.value, style: alnText(13, color: isChecked ? Colors.white : Colors.white70)),
                        value: isChecked,
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              selectedModules.add(entry.key);
                            } else {
                              selectedModules.remove(entry.key);
                            }
                          });
                        },
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancelar', style: alnText(12, color: kAlnTextSec)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, {'custom': customMode, 'modules': selectedModules.toList()}),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF00E5FF), foregroundColor: Colors.black),
              child: Text('Salvar Módulos', style: alnText(12, weight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      final isCustom = result['custom'] == true;
      if (!isCustom) {
        await _updateAdminModules(useDefault: true);
      } else {
        final mods = (result['modules'] as List<dynamic>?)?.map((e) => e.toString()).toList();
        await _updateAdminModules(modules: mods, useDefault: false);
      }
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado com sucesso!', style: alnText(12)),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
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

  String _formatDate(dynamic dateVal) {
    if (dateVal == null) return '--';
    if (dateVal is num) {
      final d = DateTime.fromMillisecondsSinceEpoch(dateVal.toInt());
      return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    }
    final s = dateVal.toString();
    if (s.contains('T')) return s.split('T').first;
    return s;
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    if (user == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0B0C10),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            onPressed: () => context.pop(),
          ),
          title: Text('Visualizar Usuário', style: alnText(16, weight: FontWeight.w700)),
        ),
        body: const Center(
          child: Text('Usuário não localizado.', style: TextStyle(color: Colors.white70)),
        ),
      );
    }

    final isActive = user['active'] != false;
    final roleName = '${user['role'] ?? 'Aluno'}';
    final hasPhone = '${user['phone'] ?? ''}'.trim().isNotEmpty;
    final extraApps = (user['extra_apps'] as List<dynamic>?) ?? [];

    double totalPaidCents = 0;
    for (final raw in _invoices) {
      if (raw is Map && raw['status'] == 'paid') {
        totalPaidCents += (raw['amountCents'] as num?)?.toDouble() ?? 0;
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFF090A0F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D0F16),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 19),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.person_rounded, color: Color(0xFF00E5FF), size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${user['name'] ?? user['username'] ?? 'Usuário FitFlow'}',
                    style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${user['email'] ?? ''}',
                    style: alnText(11.5, color: const Color(0xFF00E5FF)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (hasPhone)
            IconButton(
              icon: const Icon(Icons.chat_bubble_outline_rounded, color: Color(0xFF22C55E), size: 20),
              tooltip: 'Conversar no WhatsApp',
              onPressed: () => _openWhatsApp('${user['phone']}'),
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 20),
            tooltip: 'Recarregar dados',
            onPressed: _loadUserAndOrganization,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ==========================================
                // 1. CARD: PERFIL E ACESSO
                // ==========================================
                _buildSectionContainer(
                  title: 'Identificação e Status da Conta',
                  icon: Icons.badge_outlined,
                  action: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isActive ? 'CONTA ATIVA' : 'CONTA INATIVA',
                        style: alnText(
                          11.5,
                          weight: FontWeight.w800,
                          color: isActive ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Transform.scale(
                        scale: 0.85,
                        child: Switch(
                          value: isActive,
                          activeThumbColor: const Color(0xFF10B981),
                          activeTrackColor: const Color(0xFF10B981).withValues(alpha: 0.3),
                          inactiveThumbColor: const Color(0xFFEF4444),
                          inactiveTrackColor: const Color(0xFFEF4444).withValues(alpha: 0.3),
                          onChanged: _isActionLoading ? null : (_) => _toggleUserActiveStatus(),
                        ),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                            child: Text(
                              '${user['name'] ?? user['username'] ?? 'U'}'[0].toUpperCase(),
                              style: alnText(24, weight: FontWeight.w900, color: const Color(0xFF00E5FF)),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${user['name'] ?? user['username'] ?? 'Usuário FitFlow'}',
                                  style: alnText(17, weight: FontWeight.w800, color: Colors.white),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                                      ),
                                      child: Text(
                                        roleName.toUpperCase(),
                                        style: alnText(10.5, weight: FontWeight.w800, color: const Color(0xFFF59E0B)),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'ID #${user['id'] ?? '--'}',
                                      style: alnText(11.5, color: kAlnTextSec),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white12, height: 28),
                      _buildInfoRow('E-mail', '${user['email'] ?? '--'}', Icons.email_outlined, onCopy: () => _copyToClipboard('${user['email']}', 'E-mail')),
                      _buildInfoRow('Telefone', '${user['phone'] ?? 'Não informado'}', Icons.phone_outlined, onCopy: () => _copyToClipboard('${user['phone']}', 'Telefone')),
                      if (user['createdAt'] != null)
                        _buildInfoRow('Cadastrado em', _formatDate(user['createdAt']), Icons.calendar_today_outlined),
                      if (user['lastLoginAt'] != null)
                        _buildInfoRow('Último Acesso', _formatDate(user['lastLoginAt']), Icons.access_time_rounded),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ==========================================
                // 2. CARD: ORGANIZAÇÃO & COMMAND CENTER
                // ==========================================
                _buildSectionContainer(
                  title: 'Organização, Segmento e Command Center',
                  icon: Icons.fitness_center_rounded,
                  child: _isLoadingOrg
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00E5FF)),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildInfoRow('Academia / CT', _orgName ?? user['organizationName'] ?? 'FitFlow Central', Icons.apartment_rounded),
                            _buildInfoRow('Slug do Sistema', _orgSlug ?? user['organizationSlug'] ?? '--', Icons.link_rounded),
                            const Divider(color: Colors.white12, height: 24),

                            // SEGMENTO DO NEGÓCIO
                            Row(
                              children: [
                                Expanded(
                                  child: _buildInteractiveDetail(
                                    label: 'Segmento do Negócio',
                                    value: _businessType == 'martial_arts'
                                        ? 'Artes Marciais / CT (FightFlow)'
                                        : 'Academia Geral (FitFlow)',
                                    color: const Color(0xFF10B981),
                                    icon: Icons.category_rounded,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                OutlinedButton.icon(
                                  onPressed: _isActionLoading ? null : _showChangeSegmentDialog,
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Color(0xFF10B981)),
                                    foregroundColor: const Color(0xFF10B981),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  ),
                                  icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                                  label: Text('Alterar', style: alnText(12, weight: FontWeight.w700)),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // PLANO DA PLATAFORMA
                            Row(
                              children: [
                                Expanded(
                                  child: _buildInteractiveDetail(
                                    label: 'Plano da Plataforma FitFlow',
                                    value: _fitPlanLabels[_platformPlan] ?? _platformPlan ?? 'Starter',
                                    color: const Color(0xFFA855F7),
                                    icon: Icons.workspace_premium_rounded,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                OutlinedButton.icon(
                                  onPressed: _isActionLoading ? null : _showChangePlanDialog,
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Color(0xFFA855F7)),
                                    foregroundColor: const Color(0xFFA855F7),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  ),
                                  icon: const Icon(Icons.edit_note_rounded, size: 16),
                                  label: Text('Alterar', style: alnText(12, weight: FontWeight.w700)),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // MÓDULOS DO COMMAND CENTER
                            Row(
                              children: [
                                Expanded(
                                  child: _buildInteractiveDetail(
                                    label: 'Módulos do Command Center',
                                    value: !_adminModulesCustom
                                        ? 'Acesso Padrão (automático por função)'
                                        : (_adminModules == null || _adminModules!.isEmpty)
                                            ? 'Acesso Total (personalizado)'
                                            : _adminModules!.map((m) => _fitAdminModuleLabels[m] ?? m).join(', '),
                                    color: const Color(0xFF00E5FF),
                                    icon: Icons.dashboard_customize_rounded,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                OutlinedButton.icon(
                                  onPressed: _isActionLoading ? null : _showManageModulesDialog,
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(color: Color(0xFF00E5FF)),
                                    foregroundColor: const Color(0xFF00E5FF),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  ),
                                  icon: const Icon(Icons.tune_rounded, size: 16),
                                  label: Text('Módulos', style: alnText(12, weight: FontWeight.w700)),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),

                const SizedBox(height: 20),

                // ==========================================
                // 3. CARD: ACESSOS EXTRAS
                // ==========================================
                _buildSectionContainer(
                  title: 'Acessos Extras a Outros Apps',
                  icon: Icons.extension_rounded,
                  child: extraApps.isEmpty
                      ? Text(
                          'Nenhum acesso extra configurado para este usuário.',
                          style: alnText(12.5, color: kAlnTextSec, weight: FontWeight.w500),
                        )
                      : Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: extraApps.map((ea) {
                            final appName = '${ea['app'] ?? ''}';
                            final role = '${ea['role'] ?? ''}';

                            Color c = const Color(0xFF00E5FF);
                            IconData ic = Icons.apps_rounded;
                            String lbl = appName;

                            if (appName == 'barberflow') {
                              c = const Color(0xFF3B82F6);
                              ic = Icons.content_cut_rounded;
                              lbl = 'BarberFlow';
                            } else if (appName == 'grillflow') {
                              c = const Color(0xFFEC4899);
                              ic = Icons.restaurant_rounded;
                              lbl = 'GrillFlow';
                            } else if (appName == 'tracker') {
                              c = const Color(0xFF10B981);
                              ic = Icons.gps_fixed_rounded;
                              lbl = 'Guardian (Sentinela)';
                            } else if (appName == 'alinhamento') {
                              c = const Color(0xFF8B5CF6);
                              ic = Icons.auto_awesome_rounded;
                              lbl = 'Triforce';
                            } else if (appName == 'flowos') {
                              c = const Color(0xFFA855F7);
                              ic = Icons.hub_rounded;
                              lbl = 'FGA OS Admin';
                            }

                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: c.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: c.withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(ic, size: 16, color: c),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(lbl, style: alnText(12.5, weight: FontWeight.w800, color: Colors.white)),
                                      Text(role, style: alnText(10.5, color: c, weight: FontWeight.w600)),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                ),

                const SizedBox(height: 20),

                // ==========================================
                // 4. CARD: HISTÓRICO DE FATURAMENTO
                // ==========================================
                _buildSectionContainer(
                  title: 'Histórico de Faturamento da Academia',
                  icon: Icons.receipt_long_rounded,
                  action: Text(
                    'Total Pago: R\$ ${(totalPaidCents / 100).toStringAsFixed(2)}',
                    style: alnText(13, weight: FontWeight.w800, color: const Color(0xFF10B981)),
                  ),
                  child: _isLoadingInvoices
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00E5FF)),
                          ),
                        )
                      : _invoices.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(24),
                              alignment: Alignment.center,
                              child: Column(
                                children: [
                                  const Icon(Icons.receipt_outlined, size: 40, color: Colors.white24),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Nenhuma fatura encontrada para esta organização.',
                                    style: alnText(13, color: kAlnTextSec),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: [
                                for (final raw in _invoices) ...[
                                  _buildInvoiceItem(Map<String, dynamic>.from(raw as Map)),
                                ],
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

  Widget _buildSectionContainer({
    required String title,
    required IconData icon,
    Widget? action,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF13151D),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF00E5FF)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: alnText(14.5, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon, {VoidCallback? onCopy}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: kAlnTextSec),
          const SizedBox(width: 10),
          Text('$label: ', style: alnText(12.5, color: kAlnTextSec)),
          Expanded(
            child: Text(
              value,
              style: alnText(13, weight: FontWeight.w600, color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (onCopy != null)
            InkWell(
              onTap: onCopy,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.copy_rounded, size: 14, color: Color(0xFF00E5FF)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInteractiveDetail({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(value, style: alnText(13, color: Colors.white, weight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceItem(Map<String, dynamic> inv) {
    final status = inv['status']?.toString() ?? 'pending';
    final double amount = ((inv['amountCents'] as num?)?.toDouble() ?? 0) / 100.0;
    final description = inv['description']?.toString() ?? 'Fatura FitFlow';
    final createdAt = inv['createdAt'];
    final paidAt = inv['paidAt'];

    Color statusColor = const Color(0xFFFBBF24);
    String statusLabel = 'PENDENTE';
    IconData statusIcon = Icons.hourglass_top_rounded;

    if (status == 'paid') {
      statusColor = const Color(0xFF10B981);
      statusLabel = 'PAGO';
      statusIcon = Icons.check_circle_rounded;
    } else if (status == 'failed') {
      statusColor = const Color(0xFFEF4444);
      statusLabel = 'FALHOU';
      statusIcon = Icons.error_outline_rounded;
    } else if (status == 'expired') {
      statusColor = const Color(0xFF6B7280);
      statusLabel = 'EXPIRADO';
      statusIcon = Icons.timer_off_outlined;
    }

    String dateInfo = '';
    if (paidAt != null) {
      dateInfo = 'Pago em ${_formatDate(paidAt)}';
    } else if (createdAt != null) {
      dateInfo = 'Gerada em ${_formatDate(createdAt)}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(statusIcon, color: statusColor, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: alnText(13, weight: FontWeight.w700, color: Colors.white)),
                if (dateInfo.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(dateInfo, style: alnText(11, color: kAlnTextSec)),
                ],
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'R\$ ${amount.toStringAsFixed(2)}',
                style: alnText(14, weight: FontWeight.w900, color: Colors.white),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusLabel,
                  style: alnText(9.5, weight: FontWeight.w800, color: statusColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
