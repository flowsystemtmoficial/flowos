import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/network/convex_client.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductUsersScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;
  final int initialTab;
  final bool hideTabBar;
  final bool embeddedInTriforce;

  const FlowOSProductUsersScreen({
    super.key,
    required this.productId,
    this.productData,
    this.initialTab = 0,
    this.hideTabBar = false,
    this.embeddedInTriforce = false,
  });

  @override
  ConsumerState<FlowOSProductUsersScreen> createState() => _FlowOSProductUsersScreenState();
}

class _FlowOSProductUsersScreenState extends ConsumerState<FlowOSProductUsersScreen> {
  List<dynamic> _users = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _selectedFilter = 'all'; // 'all' | 'barberflow' | 'grillflow' | 'guardian' | 'flowos_admin'

  // Variáveis para gerenciar organizações e branding
  int _activeTab = 0; // 0 = Usuários, 1 = Branding
  List<dynamic> _organizations = [];
  bool _isLoadingOrgs = false;
  final Map<String, Map<String, dynamic>> _orgInstallStats = {};

  // Gerenciamento de OTA (Android white-label) — só relevante pra FitFlow.
  final Map<String, Map<String, dynamic>> _otaBySlug = {};
  bool _isLoadingOta = false;

  String? get _backendApp {
    if (widget.productId == 'all') return null;
    return widget.productId == 'guardian' ? 'tracker' : widget.productId;
  }

  bool get _supportsWhiteLabelBranding =>
      widget.productId == 'fitflow' ||
      widget.productId == 'grillflow' ||
      widget.productId == 'barberflow';

  String get _defaultPrimaryColor {
    if (widget.productId == 'grillflow') return '#FF4500';
    if (widget.productId == 'barberflow') return '#00F0FF';
    return '#00F0FF';
  }

  String get _defaultSecondaryColor {
    if (widget.productId == 'grillflow') return '#FFB300';
    return '#0B0C10';
  }

  String _defaultPackageIdForSlug(String slug) {
    if (widget.productId == 'grillflow') {
      return 'com.grillflow.${slug}_app';
    }
    if (widget.productId == 'barberflow') {
      return 'com.barberflow.${slug}_app';
    }
    return 'com.fightflow.fightflow_app';
  }

  String get _organizationsListQuery {
    if (widget.productId == 'grillflow') return 'grill:listOrganizations';
    if (widget.productId == 'barberflow') return 'barber:listOrganizations';
    return 'organizations:list';
  }

  String get _organizationsUpdateMutation {
    if (widget.productId == 'grillflow') return 'grill:organizations:updateBranding';
    if (widget.productId == 'barberflow') return 'barber:organizations:updateBranding';
    return 'organizations:updateBranding';
  }

  bool _isFitflowCtAdminRole(String role) {
    return role == 'fitflow_admin' || role == 'fitflow_manager';
  }

  bool _userIsFitflowCtAdmin(dynamic u) {
    final role = (u['role'] ?? '').toString();
    final app = (u['app'] ?? '').toString();
    if (app == 'fitflow' && _isFitflowCtAdminRole(role)) return true;
    final extraApps = (u['extra_apps'] as List<dynamic>?) ?? [];
    return extraApps.any((ea) {
      final eaApp = (ea['app'] ?? '').toString();
      final eaRole = (ea['role'] ?? '').toString();
      return eaApp == 'fitflow' && _isFitflowCtAdminRole(eaRole);
    });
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
        primaryMatches = (u['app'] == 'fitflow') && _isFitflowCtAdminRole(role);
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
        case 'fitflow': return eaApp == 'fitflow' && _isFitflowCtAdminRole((ea['role'] ?? '').toString());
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
      if (widget.productId == 'fitflow') {
        return baseList.where(_userIsFitflowCtAdmin).toList();
      }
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
    _activeTab = widget.initialTab;
    _fetchUsers();
    if (_supportsWhiteLabelBranding) {
      _fetchOrganizations();
    }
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

  Future<void> _fetchOrganizations() async {
    setState(() {
      _isLoadingOrgs = true;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final orgs = await convex.query(_organizationsListQuery, {});
      setState(() {
        _organizations = orgs as List<dynamic>;
        _isLoadingOrgs = false;
      });
      if (widget.productId == 'fitflow') {
        unawaited(_loadOrgInstallStats());
        unawaited(_fetchOtaReleases());
      }
    } catch (e) {
      debugPrint('Erro ao carregar organizações: $e');
      setState(() {
        _isLoadingOrgs = false;
      });
    }
  }

  Future<void> _fetchOtaReleases() async {
    setState(() => _isLoadingOta = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final authService = ref.read(authServiceProvider);
      final releases = await authService.getAndroidOtaReleases(token: token);
      if (!mounted) return;
      setState(() {
        _otaBySlug
          ..clear()
          ..addEntries(releases.map((r) => MapEntry(r['slug'].toString(), r)));
        _isLoadingOta = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar releases OTA: $e');
      if (mounted) setState(() => _isLoadingOta = false);
    }
  }

  Future<void> _loadOrgInstallStats() async {
    if (widget.productId != 'fitflow') return;
    final convex = ref.read(convexClientProvider);
    final nextStats = <String, Map<String, dynamic>>{};
    for (final org in _organizations) {
      final orgId = org['_id']?.toString() ?? org['id']?.toString();
      if (orgId == null || orgId.isEmpty) continue;
      try {
        final stats = await convex.query('app_clients:stats', {
          'organizationId': orgId,
        });
        nextStats[orgId] = Map<String, dynamic>.from(stats as Map);
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _orgInstallStats
          ..clear()
          ..addAll(nextStats);
      });
    }
  }

  Color _parseHexColor(String hexString) {
    try {
      final cleanHex = hexString.replaceAll('#', '').trim();
      if (cleanHex.length == 6) {
        return Color(int.parse('FF$cleanHex', radix: 16));
      } else if (cleanHex.length == 8) {
        return Color(int.parse(cleanHex, radix: 16));
      }
    } catch (_) {}
    return Colors.transparent;
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.03),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white10),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
      ),
    );
  }

  Future<void> _showEditBrandingDialog(Map<String, dynamic> org) async {
    final nameController = TextEditingController(text: org['name'] ?? '');
    final slugController = TextEditingController(text: org['slug'] ?? '');
    final orgSlug = (org['slug'] ?? '') as String;
    final primaryColorController = TextEditingController(text: org['primaryColor'] ?? _defaultPrimaryColor);
    final secondaryColorController = TextEditingController(text: org['secondaryColor'] ?? _defaultSecondaryColor);
    final logoController = TextEditingController(text: org['logoUrl'] ?? '');
    
    final appNameController = TextEditingController(text: org['appName'] ?? org['name'] ?? '');
    final packageIdController = TextEditingController(
      text: org['packageId'] ?? _defaultPackageIdForSlug(orgSlug),
    );
    final versionNameController = TextEditingController(text: org['versionName'] ?? '1.0.0');
    final versionCodeController = TextEditingController(text: org['versionCode']?.toString() ?? '1');
    final loginVideoUrlController = TextEditingController(text: org['loginVideoUrl'] ?? '');
    bool isSaving = false;
    bool isUploadingLogo = false;
    bool isUploadingVideo = false;

    final List<String> colorPresets = widget.productId == 'grillflow'
        ? ['#FF4500', '#FFB300', '#FF5722', '#EC4899', '#10B981', '#3B82F6', '#EAB308', '#EF4444']
        : ['#00F0FF', '#FF5722', '#8B5CF6', '#10B981', '#EC4899', '#3B82F6', '#EAB308', '#EF4444'];

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF16161C),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Colors.white10),
              ),
              title: const Row(
                children: [
                  Icon(Icons.palette_rounded, color: Color(0xFF00F0FF), size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Editar Branding & White Label',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.productId == 'grillflow' ? 'Nome do Restaurante' : 'Nome da Academia',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: nameController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: _inputDecoration('Ex: Iron Gym'),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Slug (Subdomínio)',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: slugController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: _inputDecoration('Ex: irongym'),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Cor Primária (Hex)',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: primaryColorController,
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            decoration: _inputDecoration('#00F0FF'),
                            onChanged: (val) => setModalState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: _parseHexColor(primaryColorController.text),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 30,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: colorPresets.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, idx) {
                          final colorHex = colorPresets[idx];
                          return GestureDetector(
                            onTap: () {
                              setModalState(() {
                                primaryColorController.text = colorHex;
                              });
                            },
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: _parseHexColor(colorHex),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: primaryColorController.text.toLowerCase() == colorHex.toLowerCase()
                                      ? Colors.white
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Cor Secundária (Hex)',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: secondaryColorController,
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            decoration: _inputDecoration('#0B0C10'),
                            onChanged: (val) => setModalState(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: _parseHexColor(secondaryColorController.text),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 30,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: colorPresets.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (context, idx) {
                          final colorHex = colorPresets[idx];
                          return GestureDetector(
                            onTap: () {
                              setModalState(() {
                                secondaryColorController.text = colorHex;
                              });
                            },
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: _parseHexColor(colorHex),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: secondaryColorController.text.toLowerCase() == colorHex.toLowerCase()
                                      ? Colors.white
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'URL da Logo',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: logoController,
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            decoration: _inputDecoration('https://...'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: isUploadingLogo
                                ? null
                                : () async {
                                    final picker = ImagePicker();
                                    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                                    if (image == null) return;

                                    setModalState(() {
                                      isUploadingLogo = true;
                                    });

                                    try {
                                      final bytes = await image.readAsBytes();
                                      final prefs = await SharedPreferences.getInstance();
                                      final token = prefs.getString('auth_jwt_token') ?? '';
                                      final authService = ref.read(authServiceProvider);
                                      final uploadedUrl = await authService.uploadFile(
                                        token: token,
                                        fileBytes: bytes,
                                        filename: image.name,
                                      );
                                      setModalState(() {
                                        logoController.text = uploadedUrl;
                                      });
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Erro no upload: $e'),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      }
                                    } finally {
                                      setModalState(() {
                                        isUploadingLogo = false;
                                      });
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                              foregroundColor: const Color(0xFF00F0FF),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(color: Color(0xFF00F0FF), width: 1),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                            ),
                            icon: isUploadingLogo
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                                    ),
                                  )
                                : const Icon(Icons.cloud_upload_rounded, size: 18),
                            label: Text(
                              isUploadingLogo ? 'Enviando...' : 'Upload Logo',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: Colors.white10),
                    const SizedBox(height: 8),
                    const Text(
                      'Configurações do App White Label',
                      style: TextStyle(color: Color(0xFF00F0FF), fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Nome do Aplicativo',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: appNameController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: _inputDecoration('Ex: Iron Gym App'),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Package ID (Android)',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: packageIdController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: _inputDecoration('Ex: com.irongym.app'),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Versão do App',
                                style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: versionNameController,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                decoration: _inputDecoration('Ex: 1.0.0'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Código do Build',
                                style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: versionCodeController,
                                style: const TextStyle(color: Colors.white, fontSize: 14),
                                decoration: _inputDecoration('Ex: 1'),
                                keyboardType: TextInputType.number,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
                    const Text(
                      'URL do Vídeo do Login (MP4)',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: loginVideoUrlController,
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            decoration: _inputDecoration('Ex: https://meusite.com/video.mp4'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: isUploadingVideo
                                ? null
                                : () async {
                                    final picker = ImagePicker();
                                    final XFile? video = await picker.pickVideo(source: ImageSource.gallery);
                                    if (video == null) return;

                                    setModalState(() {
                                      isUploadingVideo = true;
                                    });

                                    try {
                                      final bytes = await video.readAsBytes();
                                      final prefs = await SharedPreferences.getInstance();
                                      final token = prefs.getString('auth_jwt_token') ?? '';
                                      final authService = ref.read(authServiceProvider);
                                      final uploadedUrl = await authService.uploadFile(
                                        token: token,
                                        fileBytes: bytes,
                                        filename: video.name,
                                      );
                                      setModalState(() {
                                        loginVideoUrlController.text = uploadedUrl;
                                      });
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Erro no upload: $e'),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      }
                                    } finally {
                                      setModalState(() {
                                        isUploadingVideo = false;
                                      });
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                              foregroundColor: const Color(0xFF00F0FF),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(color: Color(0xFF00F0FF), width: 1),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                            ),
                            icon: isUploadingVideo
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                                    ),
                                  )
                                : const Icon(Icons.cloud_upload_rounded, size: 18),
                            label: Text(
                              isUploadingVideo ? 'Enviando...' : 'Upload Vídeo',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          setModalState(() {
                            isSaving = true;
                          });
                          try {
                            final convex = ref.read(convexClientProvider);
                            await convex.mutation(_organizationsUpdateMutation, {
                              'organizationId': org['_id']?.toString() ?? org['id']?.toString(),
                              'name': nameController.text.trim(),
                              'slug': slugController.text.trim(),
                              'primaryColor': primaryColorController.text.trim(),
                              'secondaryColor': secondaryColorController.text.trim(),
                              'logoUrl': logoController.text.trim(),
                              'appName': appNameController.text.trim(),
                              'packageId': packageIdController.text.trim(),
                              'versionName': versionNameController.text.trim(),
                              'versionCode': int.tryParse(versionCodeController.text.trim()) ?? 1,
                              'serverUrl': 'http://167.172.136.42:4000',
                              'loginVideoUrl': loginVideoUrlController.text.trim(),
                            });
                            
                            // Re-fetch organizations
                            await _fetchOrganizations();

                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Branding atualizado com sucesso!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Erro ao atualizar branding: $e'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          } finally {
                            setModalState(() {
                              isSaving = false;
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00F0FF),
                    foregroundColor: Colors.black,
                  ),
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                        )
                      : const Text('Salvar', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color color = widget.productData?['color'] ?? Colors.blueAccent;
    final IconData icon = widget.productData?['icon'] ?? Icons.apps;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: _supportsWhiteLabelBranding
              ? (_activeTab == 0 ? 'Usuários' : 'Branding White Label')
              : 'Usuários',
          icon: _supportsWhiteLabelBranding
              ? (_activeTab == 0 ? Icons.people_alt_rounded : Icons.palette_rounded)
              : Icons.people_alt_rounded,
          automaticallyImplyLeading: !widget.embeddedInTriforce,
          centerTitle: true,
          leading: widget.embeddedInTriforce
              ? null
              : IconButton(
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
          child: _isLoading || (_supportsWhiteLabelBranding && _isLoadingOrgs && _organizations.isEmpty)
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
                              'Erro ao carregar dados: $_errorMessage',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.redAccent, fontSize: 16),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () {
                                _fetchUsers();
                                if (_supportsWhiteLabelBranding) {
                                  _fetchOrganizations();
                                }
                              },
                              style: ElevatedButton.styleFrom(backgroundColor: color),
                              child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white)),
                            )
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Abas (só para FitFlow/White-label quando não oculto)
                          if (_supportsWhiteLabelBranding && !widget.hideTabBar) ...[
                            _buildTabSwitcher(color),
                            const SizedBox(height: 20),
                          ],

                          if (!_supportsWhiteLabelBranding || _activeTab == 0) ...[
                            _buildUsersTabContent(color, icon),
                          ] else ...[
                            _buildBrandingTabContent(color),
                          ],
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _buildTabSwitcher(Color color) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildTabButton(0, 'Usuários', Icons.people_alt_rounded, color),
          ),
          Expanded(
            child: _buildTabButton(1, 'Branding White Label', Icons.palette_rounded, color),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton(int index, String label, IconData tabIcon, Color activeColor) {
    final isSelected = _activeTab == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _activeTab = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? activeColor.withValues(alpha: 0.3) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              tabIcon,
              size: 16,
              color: isSelected ? activeColor : Colors.white60,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? activeColor : Colors.white60,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUsersTabContent(Color color, IconData icon) {
    if (_users.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Center(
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
        ),
      );
    }

    return Column(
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
              Text(
                widget.productId == 'fitflow'
                    ? 'Credenciais de administradores dos CTs com acesso ao painel. Alunos e instrutores não aparecem aqui.'
                    : 'Abaixo estão listadas todas as credenciais de login associadas a este aplicativo no banco de dados central.',
                style: const TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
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
              else ListView.separated(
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
    );
  }

  Widget _buildBrandingTabContent(Color color) {
    if (_organizations.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.palette_outlined, size: 64, color: color.withValues(alpha: 0.4)),
              const SizedBox(height: 16),
              const Text(
                'Nenhuma organização encontrada.',
                style: TextStyle(color: textSecondary, fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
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
              Icon(Icons.palette_rounded, color: color, size: 24),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Branding White Label',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.productId == 'grillflow'
                ? 'Personalize cores, logo, package_id e vídeo de login para os APKs white label de cada restaurante.'
                : 'Personalize as cores primárias, secundárias e nomes para os aplicativos gerados das academias parceiras.',
            style: const TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 24),

          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _organizations.length,
            separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
            itemBuilder: (context, index) {
              final org = _organizations[index];
              final String primaryHex = org['primaryColor'] ?? '#00F0FF';
              final String secondaryHex = org['secondaryColor'] ?? '#0B0C10';

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.05),
                        border: Border.all(color: Colors.white12),
                      ),
                      alignment: Alignment.center,
                      child: org['logoUrl'] != null && org['logoUrl'].toString().isNotEmpty
                          ? ClipOval(
                              child: Image.network(
                                normalizeUrl(org['logoUrl']),
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(Icons.fitness_center, color: Colors.white54),
                              ),
                            )
                          : Icon(
                              widget.productId == 'grillflow' ? Icons.restaurant : Icons.fitness_center,
                              color: Colors.white54,
                            ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            org['name'] ?? 'Sem nome',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Slug: ${org['slug'] ?? 'sem-slug'}',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                          ),
                          if (widget.productId == 'fitflow') ...[
                            const SizedBox(height: 4),
                            Text(
                              _formatOrgInstallSummary(org),
                              style: TextStyle(
                                color: color.withValues(alpha: 0.85),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _formatOtaSummary((org['slug'] ?? '').toString()),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 11,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _buildMiniColorIndicator('P', primaryHex),
                              const SizedBox(width: 8),
                              _buildMiniColorIndicator('S', secondaryHex),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _showEditBrandingDialog(org),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: color.withValues(alpha: 0.15),
                            foregroundColor: color,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(color: color.withValues(alpha: 0.3)),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          icon: const Icon(Icons.edit_rounded, size: 14),
                          label: const Text('Editar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                        if (widget.productId == 'fitflow') ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _showOtaManagementDialog(org),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white70,
                              side: const BorderSide(color: Colors.white24),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.cloud_sync_rounded, size: 14),
                            label: const Text('OTA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatOrgInstallSummary(Map<String, dynamic> org) {
    final orgId = org['_id']?.toString() ?? org['id']?.toString();
    if (orgId == null) return 'Distribuição: —';
    final stats = _orgInstallStats[orgId];
    if (stats == null) return 'Distribuição: carregando…';
    final totals = Map<String, dynamic>.from(stats['totals'] as Map? ?? {});
    final apk = totals['apk'] as int? ?? 0;
    final pwa = (totals['pwa_ios'] as int? ?? 0) + (totals['pwa_android'] as int? ?? 0);
    final web = totals['web'] as int? ?? 0;
    return 'APK: $apk · PWA: $pwa · Web: $web';
  }

  String _formatOtaSummary(String slug) {
    if (_isLoadingOta && _otaBySlug.isEmpty) return 'OTA: carregando…';
    final ota = _otaBySlug[slug];
    if (ota == null) return 'OTA: não publicado';
    final versionName = ota['versionName']?.toString() ?? '?';
    final versionCode = ota['versionCode']?.toString() ?? '?';
    final force = ota['force'] == true;
    return 'OTA: v$versionName (code $versionCode)${force ? ' · obrigatório' : ''}';
  }

  Future<void> _showOtaManagementDialog(Map<String, dynamic> org) async {
    final slug = (org['slug'] ?? '').toString();
    final ota = _otaBySlug[slug];

    if (ota == null) {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF16161C),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Colors.white10),
          ),
          title: const Text('OTA não publicado', style: TextStyle(color: Colors.white, fontSize: 16)),
          content: Text(
            'Nenhum release OTA Android publicado para "$slug" ainda. '
            'Publique um APK white label (build → wl-apk) pra ele aparecer aqui.',
            style: const TextStyle(color: textSecondary, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fechar', style: TextStyle(color: Colors.white70)),
            ),
          ],
        ),
      );
      return;
    }

    bool force = ota['force'] == true;
    bool isSaving = false;
    bool isDeleting = false;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF16161C),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Colors.white10),
              ),
              title: Row(
                children: [
                  const Icon(Icons.cloud_sync_rounded, color: Color(0xFF00F0FF)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('OTA — $slug', style: const TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Versão publicada: ${ota['versionName']} (code ${ota['versionCode']})',
                    style: const TextStyle(color: textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Atualizado em: ${_formatOtaDate(ota['updatedAt']?.toString())}',
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: const Color(0xFF00F0FF),
                    title: const Text('Atualização obrigatória', style: TextStyle(color: Colors.white, fontSize: 13)),
                    subtitle: const Text(
                      'Bloqueia o app até o usuário atualizar',
                      style: TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                    value: force,
                    onChanged: isSaving || isDeleting
                        ? null
                        : (value) async {
                            setModalState(() => isSaving = true);
                            try {
                              final prefs = await SharedPreferences.getInstance();
                              final token = prefs.getString('auth_jwt_token') ?? '';
                              final updated = await ref.read(authServiceProvider).setAndroidOtaForce(
                                    token: token,
                                    slug: slug,
                                    force: value,
                                  );
                              if (mounted) {
                                setState(() => _otaBySlug[slug] = updated);
                              }
                              setModalState(() {
                                force = value;
                                isSaving = false;
                              });
                            } catch (e) {
                              setModalState(() => isSaving = false);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Erro: $e')),
                                );
                              }
                            }
                          },
                  ),
                  const Divider(color: Colors.white10, height: 24),
                  Text(
                    'Remover a publicação apaga o APK e o feed de atualização — quem já instalou continua com a versão atual, mas ninguém mais recebe esse update.',
                    style: TextStyle(color: Colors.red.withValues(alpha: 0.7), fontSize: 11.5),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSaving || isDeleting ? null : () => Navigator.pop(context),
                  child: const Text('Fechar', style: TextStyle(color: Colors.white70)),
                ),
                TextButton(
                  onPressed: isSaving || isDeleting
                      ? null
                      : () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: const Color(0xFF16161C),
                              title: const Text('Remover publicação OTA?', style: TextStyle(color: Colors.white, fontSize: 15)),
                              content: Text(
                                'Isso apaga o APK e o feed de "$slug". Não afeta quem já instalou, só o update automático.',
                                style: const TextStyle(color: textSecondary, fontSize: 13),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Cancelar', style: TextStyle(color: Colors.white70)),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Remover', style: TextStyle(color: Colors.redAccent)),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true) return;

                          setModalState(() => isDeleting = true);
                          try {
                            final prefs = await SharedPreferences.getInstance();
                            final token = prefs.getString('auth_jwt_token') ?? '';
                            await ref.read(authServiceProvider).deleteAndroidOta(token: token, slug: slug);
                            if (mounted) {
                              setState(() => _otaBySlug.remove(slug));
                            }
                            if (context.mounted) Navigator.pop(context);
                          } catch (e) {
                            setModalState(() => isDeleting = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Erro: $e')),
                              );
                            }
                          }
                        },
                  child: isDeleting
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.redAccent),
                        )
                      : const Text('Remover publicação', style: TextStyle(color: Colors.redAccent)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _formatOtaDate(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    final date = DateTime.tryParse(iso);
    if (date == null) return iso;
    final local = date.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
  }

  Widget _buildMiniColorIndicator(String label, String hex) {
    final parsedColor = _parseHexColor(hex);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: parsedColor,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white38),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '$label: $hex',
          style: const TextStyle(color: Colors.white38, fontSize: 10),
        ),
      ],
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
