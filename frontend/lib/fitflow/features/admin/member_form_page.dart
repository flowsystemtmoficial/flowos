import 'dart:async';
import 'dart:ui';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import '../../core/network/error_handler.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/utils/email_validator.dart';
import 'package:go_router/go_router.dart';
import 'fitflow_bot.dart';

class MemberFormPage extends ConsumerStatefulWidget {
  final Map<String, dynamic>? member; // Null if registering a new member
  final String? initialRole; // 'student', 'instructor', 'admin'

  const MemberFormPage({super.key, this.member, this.initialRole});

  @override
  ConsumerState<MemberFormPage> createState() => _MemberFormPageState();
}

class _MemberFormPageState extends ConsumerState<MemberFormPage> {
  final _formKey = GlobalKey<FormState>();
  
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _whatsappController;
  late final TextEditingController _amountController;
  late final TextEditingController _discountController;
  late final TextEditingController _dueDayController;
  late final TextEditingController _cpfController;
  late final TextEditingController _birthDateController;
  late final TextEditingController _instagramController;
  late final TextEditingController _beltController;
  late final TextEditingController _beltDegreesController;
  late final TextEditingController _passwordController;
  TextEditingController? _usernameControllerInstance;

  TextEditingController get _usernameController {
    _usernameControllerInstance ??= TextEditingController(
      text: widget.member?['username']?.toString() ?? '',
    );
    return _usernameControllerInstance!;
  }

  String? _selectedPlan;
  String? _selectedRole = 'student';
  bool _createAppAccess = true;
  bool _isPartnership = false;
  final Set<String> _selectedStudentCategories = {};
  final Set<String> _selectedInstructorCategories = {};

  bool get _isInstructor => _selectedRole == 'instructor';
  int get _lastStepIndex => _isInstructor ? 2 : 2;
  bool _isLoading = false;
  bool _metadataLoading = true;
  String? _metadataError;
  List<dynamic> _categories = [];
  List<dynamic> _plans = [];
  List<String> _selectedModalities = [];
  String? _error;

  bool _usernameManuallyEdited = false;
  bool _isCheckingUsername = false;
  bool? _isUsernameAvailable;
  List<String> _usernameSuggestions = [];
  Timer? _usernameDebounce;

  String? _extractStorageIdFromPhotoUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    final match = RegExp(r'/uploads/([^/?#]+)').firstMatch(url);
    return match?.group(1);
  }

  String? _resolveMemberPhotoUrl(Map<String, dynamic>? member) {
    if (member == null) return null;
    final raw = member['avatarUrl'] ?? member['photoUrl'] ?? member['photo_url'];
    if (raw == null) return null;
    final url = raw.toString().trim();
    return url.isEmpty ? null : url;
  }

  String? _normalizeId(dynamic id) {
    if (id == null) return null;
    final normalized = id.toString().trim();
    return normalized.isEmpty ? null : normalized;
  }

  String? _itemId(dynamic item) {
    if (item is! Map) return null;
    return _normalizeId(item['_id'] ?? item['id']);
  }

  String? _imageStorageId;
  String? _avatarUrl;
  bool _isUploadingAvatar = false;
  bool _avatarDeleted = false;

  String _formatBirthDateForDisplay(dynamic raw) {
    if (raw == null) return '';
    final text = raw.toString().trim();
    if (text.isEmpty) return '';
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (iso != null) {
      return '${iso.group(3)}/${iso.group(2)}/${iso.group(1)}';
    }
    return text;
  }

  String? _birthDateForApi() {
    final text = _birthDateController.text.trim();
    if (text.isEmpty) return null;

    final br = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(text);
    if (br != null) {
      final day = int.parse(br.group(1)!);
      final month = int.parse(br.group(2)!);
      final year = int.parse(br.group(3)!);
      return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
    }

    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (iso != null) {
      return '${iso.group(1)}-${iso.group(2)}-${iso.group(3)}';
    }

    return null;
  }

  String _initialContactPhone(Map<String, dynamic>? member) {
    if (member == null) return '';
    final whatsapp = member['whatsapp']?.toString().trim() ?? '';
    if (whatsapp.isNotEmpty) return whatsapp;
    return member['phone']?.toString().trim() ?? '';
  }

  String _generateUsernameFromName(String name) {
    final parts = name
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part.replaceAll(RegExp(r'[^a-z0-9]'), ''))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) return parts.first;
    return '${parts.first}.${parts.last}';
  }

  void _onNameChangedForUsername() {
    if (widget.member != null || _usernameManuallyEdited) return;
    final suggested = _generateUsernameFromName(_nameController.text);
    if (suggested == _usernameController.text) return;
    _usernameController.value = TextEditingValue(
      text: suggested,
      selection: TextSelection.collapsed(offset: suggested.length),
    );
    _scheduleUsernameAvailabilityCheck(suggested);
  }

  void _onUsernameFieldChanged(String value) {
    _usernameManuallyEdited = true;
    final cleaned = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9._]'), '');
    if (cleaned != value) {
      _usernameController.value = TextEditingValue(
        text: cleaned,
        selection: TextSelection.collapsed(offset: cleaned.length),
      );
      _scheduleUsernameAvailabilityCheck(cleaned);
      return;
    }
    _scheduleUsernameAvailabilityCheck(cleaned);
  }

  void _scheduleUsernameAvailabilityCheck(String value) {
    _usernameDebounce?.cancel();
    final cleanValue = value.trim().toLowerCase();
    if (cleanValue.length < 3) {
      setState(() {
        _isCheckingUsername = false;
        _isUsernameAvailable = null;
        _usernameSuggestions = [];
      });
      return;
    }

    _usernameDebounce = Timer(const Duration(milliseconds: 500), () {
      _checkUsernameAvailability(cleanValue);
    });
  }

  Future<void> _checkUsernameAvailability(String username) async {
    setState(() => _isCheckingUsername = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final currentUsername = widget.member?['username']?.toString().trim().toLowerCase();
      final result = await client.query('members:checkUsername', {
        'token': token,
        'username': username,
        if (currentUsername != null && currentUsername.isNotEmpty)
          'excludeUsername': currentUsername,
      }) as Map<String, dynamic>?;

      if (!mounted) return;
      setState(() {
        _isUsernameAvailable = result?['available'] == true;
        _usernameSuggestions = result?['suggestions'] is List
            ? (result!['suggestions'] as List).map((item) => item.toString()).toList()
            : [];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isUsernameAvailable = null;
        _usernameSuggestions = [];
      });
    } finally {
      if (mounted) setState(() => _isCheckingUsername = false);
    }
  }

  // Stepper state
  int _currentStep = 0;
  late final PageController _pageController;

  void _updateSummary() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    
    if (widget.member == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/admin/academia/membros');
        }
        abrirFitflowBot(
          context,
          fluxo: 'cadastrar_membro',
          initialData: widget.initialRole != null ? {'role': widget.initialRole} : null,
        );
      });
    }

    final m = widget.member;
    _nameController = TextEditingController(text: m?['name'] ?? '');
    _emailController = TextEditingController(text: m?['email'] ?? '');
    _whatsappController = TextEditingController(
      text: _initialContactPhone(m),
    );
    _amountController = TextEditingController(text: m?['monthlyAmount']?.toString() ?? '0');
    _discountController = TextEditingController(text: m?['discountAmount']?.toString() ?? '0');
    _dueDayController = TextEditingController(text: m?['dueDay']?.toString() ?? DateTime.now().day.toString());
    _cpfController = TextEditingController(text: m?['cpf'] ?? '');
    _birthDateController = TextEditingController(text: _formatBirthDateForDisplay(m?['birthDate']));
    _instagramController = TextEditingController(text: m?['instagram'] ?? '');
    _beltController = TextEditingController(text: m?['belt']?.toString() ?? '');
    _beltDegreesController = TextEditingController(text: m?['beltDegrees']?.toString() ?? '');
    _passwordController = TextEditingController();
    final rawCategoryIds = m?['categoryIds'];
    if (rawCategoryIds is List) {
      _selectedStudentCategories.addAll(
        rawCategoryIds.map((id) => id.toString()).where((id) => id.isNotEmpty),
      );
    } else {
      final singleCategory = _normalizeId(m?['categoryId'] ?? m?['category_id']);
      if (singleCategory != null) {
        _selectedStudentCategories.add(singleCategory);
      }
    }
    final rawInstructorCategoryIds = m?['instructorCategoryIds'];
    if (rawInstructorCategoryIds is List) {
      _selectedInstructorCategories.addAll(
        rawInstructorCategoryIds.map((id) => id.toString()).where((id) => id.isNotEmpty),
      );
    }
    _selectedPlan = _normalizeId(m?['planId'] ?? m?['plan_id']);
    _avatarUrl = _resolveMemberPhotoUrl(m);
    _imageStorageId = m?['imageStorageId']?.toString() ?? _extractStorageIdFromPhotoUrl(_avatarUrl);

    final rawMods = m?['modalities'];
    if (rawMods is List) {
      _selectedModalities = rawMods.map((e) => e.toString()).toList();
    } else {
      _selectedModalities = [];
    }

    _selectedRole = widget.initialRole ?? 'student';
    if (m != null) {
      final partnership = m['partnershipApprovalStatus']?.toString();
      _isPartnership = partnership == 'approved' || partnership == 'pending';
      final rawRoles = (m['roles'] as List?)?.map((r) => r.toString().toLowerCase()).toList() ?? [];
      if (rawRoles.contains('admin')) {
        _selectedRole = 'admin';
      } else if (rawRoles.contains('instructor') || rawRoles.contains('instrutor') || rawRoles.contains('professor')) {
        _selectedRole = 'instructor';
      } else {
        _selectedRole = 'student';
      }
    }

    _nameController.addListener(_updateSummary);
    _nameController.addListener(_onNameChangedForUsername);
    _amountController.addListener(_updateSummary);
    _discountController.addListener(_updateSummary);
    _dueDayController.addListener(_updateSummary);

    _fetchMetadata();

    final existingUsername = widget.member?['username']?.toString().trim() ?? '';
    if (existingUsername.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scheduleUsernameAvailabilityCheck(existingUsername);
      });
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_updateSummary);
    _nameController.removeListener(_onNameChangedForUsername);
    _amountController.removeListener(_updateSummary);
    _discountController.removeListener(_updateSummary);
    _dueDayController.removeListener(_updateSummary);

    _pageController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _whatsappController.dispose();
    _amountController.dispose();
    _discountController.dispose();
    _dueDayController.dispose();
    _cpfController.dispose();
    _birthDateController.dispose();
    _instagramController.dispose();
    _beltController.dispose();
    _beltDegreesController.dispose();
    _passwordController.dispose();
    _usernameDebounce?.cancel();
    _usernameControllerInstance?.dispose();
    super.dispose();
  }

  Future<void> _fetchMetadata() async {
    if (!mounted) return;
    setState(() {
      _metadataLoading = true;
      _metadataError = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final results = await Future.wait([
        client.query('categories:listByToken', {'token': token}),
        client.query('plans:getPlans', {'token': token}),
      ]);

      final cats = (results[0] as List<dynamic>?) ?? [];
      final pls = (results[1] as List<dynamic>?) ?? [];

      if (!mounted) return;
      setState(() {
        _categories = List<dynamic>.from(cats);
        _plans = List<dynamic>.from(pls);
        _ensureMemberSelectionsInLists();
        _syncInstructorCategoriesFromList();
        _syncStudentCategoriesForPlan();
        _metadataLoading = false;
      });
    } catch (e) {
      debugPrint('Erro ao carregar planos/turmas: $e');
      if (!mounted) return;
      setState(() {
        _metadataError = e.toString().replaceAll('Exception: ', '');
        _metadataLoading = false;
      });
    }
  }

  void _ensureMemberSelectionsInLists() {
    final m = widget.member;
    if (m == null) return;

    final planId = _normalizeId(m['planId'] ?? m['plan_id']);
    if (planId != null && !_plans.any((p) => _itemId(p) == planId)) {
      _plans = [
        {
          '_id': planId,
          'name': m['planName'] ?? 'Plano atual',
          'amount': m['monthlyAmount'] ?? 0,
        },
        ..._plans,
      ];
    }

    for (final categoryId in _selectedStudentCategories) {
      if (!_categories.any((c) => _itemId(c) == categoryId)) {
        _categories = [
          {
            '_id': categoryId,
            'name': m['categoryName'] ?? 'Turma atual',
            'time': null,
            'modalities': m['modalities'] ?? [],
          },
          ..._categories,
        ];
      }
    }
  }

  void _syncInstructorCategoriesFromList() {
    final memberId = widget.member?['_id']?.toString();
    if (memberId == null || _categories.isEmpty) return;

    final fromCategories = <String>{};
    for (final cat in _categories) {
      final categoryId = _itemId(cat);
      final instructorId = _normalizeId(cat['instructorId'] ?? cat['instructor_id']);
      if (categoryId != null && instructorId == memberId) {
        fromCategories.add(categoryId);
      }
    }
    if (fromCategories.isNotEmpty) {
      _selectedInstructorCategories
        ..clear()
        ..addAll(fromCategories);
    }
  }

  void _toggleStudentCategory(String categoryId) {
    setState(() {
      if (_selectedStudentCategories.contains(categoryId)) {
        _selectedStudentCategories.remove(categoryId);
      } else {
        _selectedStudentCategories.add(categoryId);
      }
    });
  }

  void _toggleInstructorCategory(String categoryId) {
    setState(() {
      if (_selectedInstructorCategories.contains(categoryId)) {
        _selectedInstructorCategories.remove(categoryId);
      } else {
        _selectedInstructorCategories.add(categoryId);
      }
    });
  }

  void _onRoleChanged(String? val) {
    if (val == null) return;
    setState(() {
      _selectedRole = val;
      if (_isInstructor) {
        _selectedPlan = null;
        _selectedStudentCategories.clear();
        _selectedModalities = [];
      } else {
        _selectedInstructorCategories.clear();
      }
      if (_currentStep > _lastStepIndex) {
        _currentStep = _lastStepIndex;
        _pageController.jumpToPage(_currentStep);
      }
    });
  }

  bool _planEnrollsInAllCategories() {
    if (_selectedPlan == null) return false;
    final plan = _plans.cast<Map<String, dynamic>?>().firstWhere(
      (p) => _itemId(p) == _selectedPlan,
      orElse: () => null,
    );
    return plan?['enrollsInAllCategories'] == true;
  }

  void _syncStudentCategoriesForPlan() {
    if (!_planEnrollsInAllCategories()) return;
    _selectedStudentCategories
      ..clear()
      ..addAll(
        _categories.map(_itemId).whereType<String>(),
      );
  }

  void _onPlanChanged(String? planId) {
    setState(() {
      _selectedPlan = _normalizeId(planId);
      if (_selectedPlan == null) return;
      final plan = _plans.cast<Map<String, dynamic>?>().firstWhere(
        (p) => _itemId(p) == _selectedPlan,
        orElse: () => null,
      );
      if (plan != null) {
        _amountController.text = plan['amount']?.toString() ?? '0';
        _syncStudentCategoriesForPlan();
      }
    });
  }

  Future<void> _selectBirthDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 20)),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: ClientConfig.primaryColor,
              onPrimary: Colors.white,
              surface: const Color(0xFF161616),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _birthDateController.text = "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}";
      });
    }
  }

  Future<void> _showCouponSelector() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      setState(() => _isLoading = true);
      final coupons = await client.query('discountCoupons:listByCT', {'token': token});
      setState(() => _isLoading = false);

      if (!mounted) return;

      if (coupons == null || (coupons as List).isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhum cupom disponível.')),
        );
        return;
      }

      final selectedCoupon = await showModalBottomSheet<dynamic>(
        context: context,
        backgroundColor: const Color(0xFF161616),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (context) => Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Selecionar Cupom de Desconto',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 20),
              ...coupons.map((c) => Material(color: Colors.transparent, child: ListTile(
                title: Text(c['code'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text(
                  c['discountType'] == 'percentage' 
                    ? '${c['discountValue']}% de desconto'
                    : 'R\$ ${c['discountValue']} de desconto',
                  style: const TextStyle(color: Colors.white54),
                ),
                onTap: () => context.pop(Map<String, dynamic>.from(c)),
              ))),
            ],
          ),
        ),
      );

      if (selectedCoupon != null) {
        final double monthly = double.tryParse(_amountController.text) ?? 0.0;
        final double existingDiscount = double.tryParse(_discountController.text) ?? 0.0;
        final double baseAmount = widget.member != null ? monthly + existingDiscount : monthly;
        final double discountVal = (selectedCoupon['discountValue'] as num).toDouble();
        double couponDiscount = 0.0;

        if (selectedCoupon['discountType'] == 'percentage') {
          couponDiscount = baseAmount * (discountVal / 100);
        } else {
          couponDiscount = discountVal;
        }

        final double totalDiscount = (existingDiscount + couponDiscount).clamp(0.0, baseAmount);

        setState(() {
          _amountController.text = baseAmount.toStringAsFixed(2);
          _discountController.text = totalDiscount.toStringAsFixed(2);
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cupom ${selectedCoupon['code']} aplicado com sucesso!'),
            backgroundColor: ClientConfig.primaryColor,
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao buscar cupons: $e')),
      );
    }
  }

  Future<void> _navigateToCreatePlan() async {
    final oldPlanIds = _plans.map((p) => p['_id']?.toString() ?? p['id']?.toString()).toSet();

    // Rota da tela dedicada de cadastro de planos do Fitflow no GoRouter: '/admin/planos/formulario'
    final result = await context.push<dynamic>('/admin/academia/planos/formulario');

    // Se retornar true (conforme definido no pop original de PlanFormPage)
    if (result == true || result != null) {
      setState(() => _isLoading = true);
      try {
        await _fetchMetadata();

        String? newPlanId;
        for (final plan in _plans) {
          final id = plan['_id']?.toString() ?? plan['id']?.toString();
          if (id != null && !oldPlanIds.contains(id)) {
            newPlanId = id;
            break;
          }
        }

        setState(() {
          if (newPlanId != null) {
            _selectedPlan = newPlanId;
            
            final planObj = _plans.firstWhere(
              (p) => (p['_id']?.toString() ?? p['id']?.toString()) == newPlanId,
              orElse: () => null,
            );
            if (planObj != null) {
              final double amount = (planObj['amount'] as num?)?.toDouble() ?? 
                                    ((planObj['price_cents'] as num?)?.toDouble() ?? 0.0) / 100.0;
              _amountController.text = amount.toStringAsFixed(2);
              _discountController.text = '0.00';
            }
          }
          _isLoading = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Novo plano selecionado com sucesso!'),
              backgroundColor: ClientConfig.primaryColor,
            ),
          );
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao atualizar planos: $e')),
          );
        }
      }
    }
  }

  Future<void> _navigateToCreateClass() async {
    final oldCategoryIds = _categories.map((c) => c['_id']?.toString() ?? c['id']?.toString()).toSet();

    // Rota da tela dedicada de cadastro de turmas do Fitflow no GoRouter: '/admin/academia/turmas/formulario'
    final result = await context.push<dynamic>('/admin/academia/turmas/formulario');

    if (result == true || result != null) {
      setState(() => _isLoading = true);
      try {
        await _fetchMetadata();

        String? newCategoryId;
        for (final cat in _categories) {
          final id = cat['_id']?.toString() ?? cat['id']?.toString();
          if (id != null && !oldCategoryIds.contains(id)) {
            newCategoryId = id;
            break;
          }
        }

        setState(() {
          if (newCategoryId != null) {
            _selectedStudentCategories.add(newCategoryId);
          }
          _isLoading = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Nova turma selecionada com sucesso!'),
              backgroundColor: ClientConfig.primaryColor,
            ),
          );
        }
      } catch (e) {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao atualizar turmas: $e')),
          );
        }
      }
    }
  }

  Future<void> _pickProfileImage() async {
    final picker = ImagePicker();
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFF161616),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: Colors.white70),
                title: const Text('Câmera', style: TextStyle(color: Colors.white)),
                onTap: () => context.pop(ImageSource.camera),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Colors.white70),
                title: const Text('Galeria', style: TextStyle(color: Colors.white)),
                onTap: () => context.pop(ImageSource.gallery),
              ),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    final XFile? image = await picker.pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);
    if (image == null) return;

    setState(() {
      _isUploadingAvatar = true;
    });

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // 1. Generate upload URL
      final postUrl = await client.mutation('auth:generateUploadUrl', {'token': token});

      // 2. Upload bytes
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {
          'Content-Type': 'image/jpeg',
        },
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem ao servidor.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];

      // 3. Resolve url
      final resolvedUrl = await client.query('files:getUrl', {
        'storageId': storageId,
      }, true);

      if (mounted) {
        setState(() {
          _imageStorageId = storageId;
          _avatarUrl = resolvedUrl as String?;
          _avatarDeleted = false;
          _isUploadingAvatar = false;
        });
        scaffoldMessenger.showSnackBar(
          const SnackBar(
            content: Text('Foto de perfil carregada com sucesso!'),
            backgroundColor: Color(0xFF1A1A1A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar foto: $e'),
            backgroundColor: Colors.red.shade900,
          ),
        );
        setState(() {
          _isUploadingAvatar = false;
        });
      }
    }
  }

  Widget _buildAvatarPicker() {
    return Center(
      child: Stack(
        children: [
          GestureDetector(
            onTap: _isUploadingAvatar ? null : _pickProfileImage,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ClientConfig.primaryColor.withValues(alpha: 0.8),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: ClientConfig.primaryColor.withValues(alpha: 0.15),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: ClipOval(
                child: _isUploadingAvatar
                    ? Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                          strokeWidth: 2,
                        ),
                      )
                    : _avatarUrl != null
                        ? Image.network(
                            _avatarUrl!,
                            fit: BoxFit.cover,
                            width: 100,
                            height: 100,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(Icons.person, size: 50, color: Colors.white24);
                            },
                          )
                        : Container(
                            color: Colors.white.withValues(alpha: 0.05),
                            child: Icon(
                              Icons.camera_alt_outlined,
                              size: 32,
                              color: ClientConfig.primaryColor,
                            ),
                          ),
              ),
            ),
          ),
          if (_avatarUrl != null && !_isUploadingAvatar)
            Positioned(
              right: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _imageStorageId = null;
                    _avatarUrl = null;
                    _avatarDeleted = true;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.black87,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                    size: 16,
                  ),
                ),
              ),
            )
          else if (!_isUploadingAvatar)
            Positioned(
              right: 0,
              bottom: 0,
              child: GestureDetector(
                onTap: _pickProfileImage,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: ClientConfig.primaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _saveMember() async {
    if (!_formKey.currentState!.validate()) return;

    final username = _usernameController.text.trim().toLowerCase();
    if ((widget.member == null && _createAppAccess) || widget.member != null) {
      if (username.isEmpty) {
        setState(() {
          _error = 'Informe o usuário do app.';
          _currentStep = 0;
        });
        _pageController.jumpToPage(0);
        return;
      }
      if (_isUsernameAvailable == false) {
        setState(() {
          _error = 'Este usuário já está em uso. Escolha outro.';
          _currentStep = 0;
        });
        _pageController.jumpToPage(0);
        return;
      }
    }

    if (!_isInstructor && (_selectedPlan == null || _selectedPlan!.isEmpty) && !_isPartnership) {
      setState(() {
        _error = 'Selecione um plano para o aluno (ou marque Parceria).';
        _currentStep = 2;
      });
      _pageController.jumpToPage(2);
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final Map<String, dynamic> args = {
        'token': token,
        'name': _nameController.text.trim(),
        'monthlyAmount': double.tryParse(_amountController.text) ?? 0.0,
        'discountAmount': double.tryParse(_discountController.text) ?? 0.0,
      };

      final email = _emailController.text.trim();
      if (email.isNotEmpty && !isValidEmail(email)) {
        setState(() {
          _error = 'Informe um e-mail válido.';
          _currentStep = 0;
        });
        _pageController.jumpToPage(0);
        return;
      }
      if (widget.member != null && email.isNotEmpty) args['email'] = email;
      // Username só entra no payload quando o admin pediu acesso ao app.
      if (_createAppAccess && username.isNotEmpty) args['username'] = username;
      final whatsapp = _whatsappController.text.trim();
      args['whatsapp'] = whatsapp;
      args['phone'] = whatsapp;
      args['modalities'] = _isInstructor ? <String>[] : _selectedModalities;
      if (!_isInstructor) {
        args['categoryIds'] = _selectedStudentCategories.toList();
        args['planId'] = _selectedPlan;
      }
      if (_isInstructor) {
        args['instructorCategoryIds'] = _selectedInstructorCategories.toList();
      }
      if (_dueDayController.text.isNotEmpty) args['dueDay'] = int.tryParse(_dueDayController.text);
      final birthDate = _birthDateForApi();
      if (birthDate != null) {
        args['birthDate'] = birthDate;
      } else if (_birthDateController.text.trim().isNotEmpty) {
        throw Exception('Data de nascimento inválida. Use o formato DD/MM/AAAA.');
      }
      
      args['roles'] = [_selectedRole ?? 'student'];

      // Só envia a graduação quando muda, para não apagar a de um cadastro aberto sem esse dado.
      final belt = _beltController.text.trim();
      if (belt != (widget.member?['belt']?.toString() ?? '')) args['belt'] = belt;
      final degrees = _beltDegreesController.text.trim();
      if (degrees != (widget.member?['beltDegrees']?.toString() ?? '')) {
        args['beltDegrees'] = int.tryParse(degrees);
      }

      if (_imageStorageId != null) {
        args['imageStorageId'] = _imageStorageId;
      } else if (_avatarDeleted) {
        args['imageStorageId'] = null;
      }

      if (widget.member == null) {
        args['createAppAccess'] = _createAppAccess;
        if (_isPartnership) args['isPartnership'] = true;
        if (_passwordController.text.trim().isNotEmpty) {
          args['password'] = _passwordController.text.trim();
        }
        final result = await client.mutation('members:createStudent', args);
        if (mounted) {
          final appAccess = result is Map ? result['appAccess'] as Map<String, dynamic>? : null;
          if (appAccess != null && (appAccess['username'] != null || appAccess['email'] != null)) {
            await _showCredentialsDialog(
              username: appAccess['username']?.toString() ?? username,
              password: appAccess['password']?.toString() ?? '',
              role: _selectedRole ?? 'student',
            );
          }
          if (mounted) context.pop(true);
        }
      } else {
        // Edit existing member
        args['id'] = widget.member!['_id'];
        if (_passwordController.text.trim().isNotEmpty) {
          args['password'] = _passwordController.text.trim();
        }
        await client.mutation('members:updateStudent', args);
        final currentPartnership =
            widget.member!['partnershipApprovalStatus']?.toString() ?? 'none';
        if (_isPartnership && currentPartnership != 'approved') {
          await client.mutation('members:convertToPartnership', {
            'token': token,
            'studentId': widget.member!['_id'],
          });
        } else if (!_isPartnership &&
            (currentPartnership == 'approved' || currentPartnership == 'pending')) {
          await client.mutation('members:rejectPartnership', {
            'token': token,
            'studentId': widget.member!['_id'],
          });
        }
        if (mounted) context.pop(true);
      }

      return;
    } catch (e) {
      final friendly = ErrorHandler.getFriendlyMessage(e);
      final isPlanLimit = ErrorHandler.isPlanLimitError(e);
      setState(() {
        _error = friendly;
        _isLoading = false;
        _currentStep = 0; // Return to first step to display the error clearly
        _pageController.jumpToPage(0);
      });
      if (isPlanLimit && mounted) {
        await _showPlanLimitDialog(friendly);
      }
    }
  }

  Future<void> _showPlanLimitDialog(String message) async {
    final primary = ClientConfig.primaryColor;
    final isInstructor = (_selectedRole ?? 'student') == 'instructor';
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF16161C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: primary.withValues(alpha: 0.35)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.workspace_premium_rounded, color: primary, size: 22),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Limite do plano',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 12),
            Text(
              isInstructor
                  ? 'Faça upgrade para liberar mais instrutores no CT.'
                  : 'Faça upgrade para liberar mais alunos ativos no CT.',
              style: TextStyle(
                color: primary.withValues(alpha: 0.9),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Agora não', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              context.pop();
              context.push('/admin/perfil/assinatura');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Ver planos',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCredentialsDialog({
    required String username,
    required String password,
    required String role,
  }) async {
    final primary = ClientConfig.primaryColor;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF141414),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        title: const Text(
          'Acesso ao app criado',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Guarde estas credenciais. O membro usará usuário e senha para entrar no app.',
              style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
            ),
            if (role == 'instructor') ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: primary.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: primary, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Instrutor com acesso a Turmas, Membros (sem financeiro), Eventos (leitura) e Minhas Faturas.',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            _credentialRow('Usuário', '@$username', primary),
            const SizedBox(height: 10),
            _credentialRow('Senha', password, primary),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: 'Usuário: @$username\nSenha: $password'));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Credenciais copiadas!')),
              );
            },
            child: Text('Copiar tudo', style: TextStyle(color: primary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.black,
            ),
            child: const Text('Entendi', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _credentialRow(String label, String value, Color primary) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$label copiado!')),
              );
            },
            icon: Icon(Icons.copy_rounded, color: primary, size: 18),
          ),
        ],
      ),
    );
  }

  void _nextStep() {
    if (_currentStep == 0) {
      // Validate only Step 1 fields (Name, Email, Phone)
      if (!_formKey.currentState!.validate()) {
        return; // Validation failed, do not advance
      }
    }
    if (_currentStep < _lastStepIndex) {
      setState(() {
        _currentStep++;
      });
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _prevStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
      _pageController.animateToPage(
        _currentStep,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.member != null;

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: FlowAppBarTitle(
          title: isEdit ? 'Editar Membro' : 'Novo Membro',
          icon: isEdit ? Icons.edit_outlined : Icons.person_add_outlined,
          gradientColors: [ClientConfig.primaryColor, ClientConfig.secondaryColor],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                        strokeWidth: 3,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Salvando dados...',
                      style: TextStyle(color: Colors.white54, fontSize: 14),
                    ),
                  ],
                ),
              )
            : SafeArea(
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      // Animated Step Content PageView
                      Expanded(
                        child: PageView(
                          controller: _pageController,
                          physics: const NeverScrollableScrollPhysics(),
                          children: _isInstructor
                              ? [
                                  _buildStep1Content(),
                                  _buildInstructorClassesStep(),
                                  _buildFinancialStep(instructorMode: true),
                                ]
                              : [
                                  _buildStep1Content(),
                                  _buildStep2Content(),
                                  _buildFinancialStep(instructorMode: false),
                                ],
                        ),
                      ),
                      
                      // Fixed Step Navigation Buttons
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20.0, 8.0, 20.0, 20.0),
                        child: _buildStepNavigation(),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  // Neon Glowing Custom Stepper
  Widget _buildStepper() {
    return const SizedBox.shrink();
  }

  Set<String> get _allCtModalities {
    final set = <String>{};
    for (final cat in _categories) {
      final rawMods = cat['modalities'];
      if (rawMods is List) {
        for (final m in rawMods) {
          if (m != null) {
            set.add(m.toString());
          }
        }
      }
    }
    return set;
  }

  // STEP 1 CONTENT: Profile picture and personal data
  Widget _buildStep1Content() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepper(),
          const SizedBox(height: 24),
          if (_error != null) ...[
            _buildErrorBanner(),
            const SizedBox(height: 20),
          ],
          _buildAvatarPicker(),
          const SizedBox(height: 24),
          _buildSectionHeader('DADOS PESSOAIS'),
          const SizedBox(height: 12),
          _buildGlassCard(
            child: Column(
              children: [
                TextFormField(
                  controller: _nameController,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: _inputDecoration('Nome Completo', Icons.person_outline),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Informe o nome' : null,
                ),
                if ((widget.member == null && _createAppAccess) || widget.member != null) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _usernameController,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    decoration: _inputDecoration('Usuário do App', Icons.alternate_email).copyWith(
                      prefixText: '@',
                      prefixStyle: TextStyle(color: ClientConfig.primaryColor.withValues(alpha: 0.8)),
                      helperText: widget.member == null
                          ? 'Gerado automaticamente pelo nome. Você pode editar.'
                          : 'Login no aplicativo (mín. 3 caracteres)',
                      helperStyle: const TextStyle(color: Colors.white30, fontSize: 11),
                      suffixIcon: _isCheckingUsername
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : (_isUsernameAvailable != null
                              ? Icon(
                                  _isUsernameAvailable! ? Icons.check_circle : Icons.error,
                                  color: _isUsernameAvailable! ? Colors.greenAccent : Colors.redAccent,
                                )
                              : null),
                    ),
                    validator: (v) {
                      if (widget.member == null && !_createAppAccess) return null;
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return 'Informe o usuário';
                      if (value.length < 3) return 'Mínimo 3 caracteres';
                      if (!RegExp(r'^[a-z0-9._]+$').hasMatch(value)) {
                        return 'Use apenas letras, números, . ou _';
                      }
                      if (_isUsernameAvailable == false) return 'Usuário indisponível';
                      return null;
                    },
                    onChanged: _onUsernameFieldChanged,
                  ),
                  if (_isUsernameAvailable == false && _usernameSuggestions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _usernameSuggestions.map((suggestion) {
                        return ActionChip(
                          label: Text('@$suggestion'),
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          labelStyle: TextStyle(color: ClientConfig.primaryColor),
                          onPressed: () {
                            _usernameManuallyEdited = true;
                            _usernameController.text = suggestion;
                            _scheduleUsernameAvailabilityCheck(suggestion);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _whatsappController,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  keyboardType: TextInputType.phone,
                  decoration: _inputDecoration('WhatsApp (Opcional)', Icons.chat_bubble_outline),
                ),
                if (widget.member != null) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    obscureText: true,
                    decoration: _inputDecoration(
                      'Nova senha do app (opcional)',
                      Icons.lock_outline,
                    ).copyWith(
                      helperText: 'Deixe em branco para manter a senha atual',
                      helperStyle: const TextStyle(color: Colors.white30, fontSize: 11),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _birthDateController,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  readOnly: true,
                  onTap: _selectBirthDate,
                  decoration: _inputDecoration('Data de Nascimento', Icons.cake_outlined),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedRole,
                  isExpanded: true,
                  dropdownColor: const Color(0xFF1C1A17),
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: _inputDecoration('Tipo de Acesso / Função', Icons.admin_panel_settings_outlined),
                  items: const [
                    DropdownMenuItem<String>(
                      value: 'student',
                      child: Text('Aluno / Atleta'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'instructor',
                      child: Text('Instrutor / Professor'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'admin',
                      child: Text('Administrador'),
                    ),
                  ],
                  onChanged: _onRoleChanged,
                  icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
                ),
                if (widget.member == null) ...[
                  const SizedBox(height: 16),
                  Material(
                    color: Colors.transparent,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Criar acesso ao app',
                        style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _createAppAccess
                            ? 'Login com usuário e senha (sem e-mail).'
                            : 'Apenas cadastro interno, sem login no app.',
                        style: const TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                      value: _createAppAccess,
                      activeThumbColor: ClientConfig.primaryColor,
                      onChanged: (value) {
                        setState(() {
                          _createAppAccess = value;
                          if (value && widget.member == null && _usernameController.text.trim().isEmpty) {
                            _usernameManuallyEdited = false;
                            _onNameChangedForUsername();
                          }
                        });
                      },
                    ),
                  ),
                  if (_createAppAccess) ...[
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _passwordController,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      obscureText: true,
                      decoration: _inputDecoration(
                        'Senha inicial (opcional)',
                        Icons.lock_outline,
                      ).copyWith(
                        helperText: 'Deixe em branco para gerar automaticamente',
                        helperStyle: const TextStyle(color: Colors.white30, fontSize: 11),
                      ),
                    ),
                    if (_selectedRole == 'instructor')
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          'Instrutores terão acesso restrito apenas a Eventos e Graduações no painel.',
                          style: TextStyle(
                            color: ClientConfig.primaryColor.withValues(alpha: 0.85),
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSelectableOptionTile({
    required String title,
    String? subtitle,
    required bool isSelected,
    required VoidCallback onTap,
    IconData icon = Icons.radio_button_unchecked_rounded,
  }) {
    final primary = ClientConfig.primaryColor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? primary.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? primary : Colors.white.withValues(alpha: 0.1),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSelected ? Icons.check_circle_rounded : icon,
                color: isSelected ? primary : Colors.white38,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlanSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSelectableOptionTile(
          title: 'Sem plano — valor avulso',
          subtitle: 'Cobrança personalizada no passo financeiro',
          isSelected: _selectedPlan == null,
          icon: Icons.money_off_csred_outlined,
          onTap: () => _onPlanChanged(null),
        ),
        if (_plans.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Nenhum plano cadastrado.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 13),
            ),
          )
        else
          ..._plans.map((plan) {
            final planId = _itemId(plan);
            final amount = (plan['amount'] as num?)?.toDouble() ?? 0.0;
            return _buildSelectableOptionTile(
              title: plan['name']?.toString() ?? 'Plano',
              subtitle: 'R\$ ${amount.toStringAsFixed(2)} / mês',
              isSelected: planId != null && _selectedPlan == planId,
              icon: Icons.card_membership_outlined,
              onTap: () => _onPlanChanged(planId),
            );
          }),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _navigateToCreatePlan,
            icon: Icon(Icons.add, size: 14, color: ClientConfig.primaryColor),
            label: Text(
              'Criar Novo Plano',
              style: TextStyle(
                color: ClientConfig.primaryColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySelector({required bool multiSelect}) {
    final lockAllCategories = !multiSelect && _planEnrollsInAllCategories();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (lockAllCategories)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Este plano inclui todas as turmas do CT. A matrícula é automática.',
              style: TextStyle(
                color: ClientConfig.primaryColor.withValues(alpha: 0.85),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
        if (!multiSelect && !lockAllCategories)
          _buildSelectableOptionTile(
            title: 'Sem turma vinculada',
            subtitle: 'O membro não participará de uma turma fixa',
            isSelected: _selectedStudentCategories.isEmpty,
            icon: Icons.person_outline,
            onTap: () => setState(() => _selectedStudentCategories.clear()),
          ),
        if (_categories.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Nenhuma turma cadastrada.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 13),
            ),
          )
        else
          ..._categories.map((cat) {
            final categoryId = _itemId(cat);
            if (categoryId == null) return const SizedBox.shrink();
            final time = cat['time']?.toString();
            final teacher = cat['teacher']?.toString();
            final subtitleParts = <String>[
              if (time != null && time.isNotEmpty) time else 'Sem horário',
              if (teacher != null && teacher.isNotEmpty) teacher,
            ];
            final isSelected = multiSelect
                ? _selectedInstructorCategories.contains(categoryId)
                : _selectedStudentCategories.contains(categoryId);
            return _buildSelectableOptionTile(
              title: cat['name']?.toString() ?? 'Turma',
              subtitle: subtitleParts.join(' • '),
              isSelected: isSelected,
              icon: Icons.fitness_center_outlined,
              onTap: lockAllCategories
                  ? () {}
                  : () {
                if (multiSelect) {
                  _toggleInstructorCategory(categoryId);
                } else {
                  _toggleStudentCategory(categoryId);
                }
              },
            );
          }),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _navigateToCreateClass,
            icon: Icon(Icons.add, size: 14, color: ClientConfig.primaryColor),
            label: Text(
              'Criar Nova Turma',
              style: TextStyle(
                color: ClientConfig.primaryColor,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInstructorClassesStep() {
    if (_metadataLoading) {
      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 20.0),
        child: Column(
          children: [
            _buildStepper(),
            const SizedBox(height: 48),
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 16),
            Text(
              'Carregando turmas...',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepper(),
          const SizedBox(height: 24),
          _buildSectionHeader('TURMAS QUE INSTRUI'),
          const SizedBox(height: 8),
          Text(
            'Selecione uma ou mais turmas em que este instrutor atua.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          _buildGlassCard(child: _buildCategorySelector(multiSelect: true)),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // STEP 2 CONTENT: Plan and Class (Category) — apenas alunos/admins
  Widget _buildStep2Content() {
    if (_isInstructor) {
      return _buildInstructorClassesStep();
    }

    if (_metadataLoading) {
      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 20.0),
        child: Column(
          children: [
            _buildStepper(),
            const SizedBox(height: 48),
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 16),
            Text(
              'Carregando planos e turmas...',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepper(),
          const SizedBox(height: 24),
          if (_metadataError != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _metadataError!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: _fetchMetadata,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          _buildSectionHeader('PLANO'),
          const SizedBox(height: 12),
          _buildGlassCard(child: _buildPlanSelector()),
          const SizedBox(height: 24),
          _buildSectionHeader('TURMAS'),
          const SizedBox(height: 8),
          Text(
            'Selecione as turmas em que o aluno participa.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          _buildGlassCard(child: _buildCategorySelector(multiSelect: false)),
          const SizedBox(height: 24),
          _buildSectionHeader('GRADUAÇÃO (OPCIONAL)'),
          const SizedBox(height: 12),
          _buildGlassCard(child: _buildBeltFields()),
          const SizedBox(height: 24),
          _buildSectionHeader('MODALIDADES PRATICADAS'),
          const SizedBox(height: 12),
          _buildGlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_allCtModalities.isEmpty && _selectedModalities.isEmpty)
                  Text(
                    'Nenhuma modalidade disponível.',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 13),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: { ..._allCtModalities, ..._selectedModalities }.map((modality) {
                      final isSelected = _selectedModalities.contains(modality);
                      return FilterChip(
                        label: Text(modality),
                        selected: isSelected,
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedModalities.add(modality);
                            } else {
                              _selectedModalities.remove(modality);
                            }
                          });
                        },
                        backgroundColor: Colors.white.withValues(alpha: 0.05),
                        selectedColor: ClientConfig.primaryColor.withValues(alpha: 0.2),
                        checkmarkColor: ClientConfig.primaryColor,
                        labelStyle: TextStyle(
                          color: isSelected ? ClientConfig.primaryColor : Colors.white70,
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        side: BorderSide(
                          color: isSelected
                              ? ClientConfig.primaryColor
                              : Colors.white.withValues(alpha: 0.12),
                        ),
                      );
                    }).toList(),
                  ),
                TextButton.icon(
                  onPressed: () async {
                    final controller = TextEditingController();
                    final result = await showDialog<String>(
                      context: context,
                      builder: (context) => AlertDialog(
                        backgroundColor: const Color(0xFF161616),
                        title: const Text('Nova Modalidade', style: TextStyle(color: Colors.white)),
                        content: TextField(
                          controller: controller,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'Digite o nome da modalidade',
                            hintStyle: const TextStyle(color: Colors.white30),
                            enabledBorder: const UnderlineInputBorder(
                              borderSide: BorderSide(color: Colors.white24),
                            ),
                            focusedBorder: UnderlineInputBorder(
                              borderSide: BorderSide(color: ClientConfig.primaryColor),
                            ),
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, controller.text.trim()),
                            child: Text('Adicionar', style: TextStyle(color: ClientConfig.primaryColor)),
                          ),
                        ],
                      ),
                    );
                    if (result != null && result.isNotEmpty) {
                      setState(() {
                        if (!_selectedModalities.contains(result)) {
                          _selectedModalities.add(result);
                        }
                      });
                    }
                  },
                  icon: Icon(Icons.add, size: 14, color: ClientConfig.primaryColor),
                  label: Text(
                    'Outra Modalidade',
                    style: TextStyle(
                      color: ClientConfig.primaryColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // STEP FINAL: Financial details
  Widget _buildFinancialStep({required bool instructorMode}) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepper(),
          const SizedBox(height: 24),
          _buildSectionHeader(instructorMode ? 'VALOR DO INSTRUTOR' : 'DETALHES FINANCEIROS'),
          if (instructorMode) ...[
            const SizedBox(height: 8),
            Text(
              'Instrutores não precisam de plano ou turma. Informe apenas o valor acordado.',
              style: TextStyle(
                color: ClientConfig.primaryColor.withValues(alpha: 0.8),
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          _buildGlassCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _amountController,
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _inputDecoration(
                          instructorMode ? 'Valor Mensal Acordado' : 'Valor Mensal',
                          Icons.attach_money,
                        ),
                        validator: (v) {
                          if (instructorMode && (v == null || v.trim().isEmpty)) return null;
                          if (v == null || v.trim().isEmpty) return 'Informe o valor';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: _dueDayController,
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration('Dia Venc.', Icons.calendar_today_outlined),
                        validator: (v) {
                          if (instructorMode && (v == null || v.trim().isEmpty)) return null;
                          if (v == null || v.trim().isEmpty) return 'Informe o dia';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _discountController,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration('Desconto (R\$)', Icons.money_off_outlined),
                ),
                const SizedBox(height: 8),
                Material(
                  color: Colors.transparent,
                  child: SwitchListTile(
                    value: _isPartnership,
                    onChanged: (value) {
                      setState(() {
                        _isPartnership = value;
                        if (value) {
                          _amountController.text = '0';
                          _discountController.text = '0';
                        }
                      });
                    },
                    activeThumbColor: const Color(0xFFA78BFA),
                    title: const Text(
                      'Aluno de parceria',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Isento de mensalidade (parceria aprovada)',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12),
                    ),
                    secondary: const Icon(Icons.handshake_outlined, color: Color(0xFFA78BFA)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                if (!instructorMode) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _showCouponSelector,
                      icon: const Icon(Icons.confirmation_number_outlined, size: 18),
                      label: const Text('APLICAR CUPOM'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ClientConfig.primaryColor,
                        side: BorderSide(color: ClientConfig.primaryColor),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          _buildRegistrationSummary(instructorMode: instructorMode),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildRegistrationSummary({bool instructorMode = false}) {
    final double amount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final double discount = double.tryParse(_discountController.text.trim()) ?? 0.0;
    final double total = (amount - discount).clamp(0.0, double.infinity);
    
    final selectedPlanObj = _plans.cast<Map<String, dynamic>?>().firstWhere(
      (p) => _itemId(p) == _selectedPlan,
      orElse: () => null,
    );
    final planName = instructorMode
        ? 'Instrutor — valor avulso'
        : (selectedPlanObj != null ? selectedPlanObj['name'] : 'Sem plano vinculado');

    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.015),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ClientConfig.primaryColor.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long_outlined, color: ClientConfig.primaryColor, size: 18),
              const SizedBox(width: 8),
              Text(
                'RESUMO DA ${instructorMode ? 'CONTRATAÇÃO' : 'MATRÍCULA'}',
                style: TextStyle(
                  color: ClientConfig.primaryColor.withValues(alpha: 0.9),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSummaryRow(instructorMode ? 'Instrutor' : 'Aluno', _nameController.text.isEmpty ? 'Não informado' : _nameController.text),
          if (!instructorMode) _buildSummaryRow('Plano', planName),
          _buildSummaryRow('Vencimento', _dueDayController.text.isEmpty ? 'Não informado' : 'Todo dia ${_dueDayController.text}'),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: Colors.white10, height: 1),
          ),
          _buildSummaryRow('Valor Mensal', _isPartnership ? 'Isento (parceria)' : 'R\$ ${amount.toStringAsFixed(2)}'),
          if (!_isPartnership) _buildSummaryRow('Desconto', '- R\$ ${discount.toStringAsFixed(2)}', valueColor: const Color(0xFFFF5252)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total a Pagar',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Text(
                _isPartnership ? 'R\$ 0,00' : 'R\$ ${total.toStringAsFixed(2)}',
                style: TextStyle(
                  color: ClientConfig.primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  shadows: [
                    Shadow(
                      color: ClientConfig.primaryColor,
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 13)),
          Text(value, style: TextStyle(color: valueColor ?? Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }

  // Navigation button row
  Widget _buildStepNavigation() {
    final isFirst = _currentStep == 0;
    final isLast = _currentStep == _lastStepIndex;
    final isEdit = widget.member != null;

    return Row(
      children: [
        if (!isFirst) ...[
          Expanded(
            child: OutlinedButton(
              onPressed: _prevStep,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white70,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text('Voltar', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          flex: isFirst ? 1 : 2,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: isLast ? _saveMember : _nextStep,
              style: ElevatedButton.styleFrom(
                backgroundColor: ClientConfig.primaryColor,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: Text(
                isLast
                    ? (isEdit
                        ? 'Salvar Alterações'
                        : (_isInstructor ? 'Cadastrar Instrutor' : 'Cadastrar Aluno'))
                    : 'Avançar',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner() {
    final isPlanLimit = ErrorHandler.isPlanLimitError(_error);
    final accent = isPlanLimit ? ClientConfig.primaryColor : Colors.redAccent;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isPlanLimit
                    ? Icons.workspace_premium_rounded
                    : Icons.error_outline,
                color: accent,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isPlanLimit)
                      Text(
                        'Limite do plano atingido',
                        style: TextStyle(
                          color: accent,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    if (isPlanLimit) const SizedBox(height: 4),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: isPlanLimit ? Colors.white70 : accent,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isPlanLimit) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => context.push('/admin/perfil/assinatura'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.black,
                  backgroundColor: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: const Text(
                  'Ver planos',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: ClientConfig.primaryColor.withValues(alpha: 0.7), size: 20),
      labelText: label,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
      floatingLabelStyle: TextStyle(color: ClientConfig.primaryColor, fontSize: 14),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: ClientConfig.primaryColor),
      ),
      errorBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.redAccent.withValues(alpha: 0.5)),
      ),
      focusedErrorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.redAccent),
      ),
      filled: false,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
    );
  }

  Widget _buildBeltFields() {
    const belts = ['Branca', 'Cinza', 'Amarela', 'Laranja', 'Verde', 'Azul', 'Roxa', 'Marrom', 'Preta'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final belt in belts)
              ChoiceChip(
                label: Text(belt),
                selected: _beltController.text.trim() == belt,
                onSelected: (selected) => setState(() => _beltController.text = selected ? belt : ''),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _beltController,
          maxLength: 30,
          style: const TextStyle(color: Colors.white),
          decoration: _inputDecoration('Faixa ou graduação', Icons.military_tech_outlined),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _beltDegreesController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(color: Colors.white),
          decoration: _inputDecoration('Graus (0 a 10)', Icons.linear_scale_rounded),
          validator: (value) => (int.tryParse(value ?? '') ?? 0) > 10 ? 'Use de 0 a 10' : null,
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4.0),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 11,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return GlassContainer(
      borderRadius: BorderRadius.circular(24),
      mobileWebBgColor: const Color(0xFF13141A),
      nativeBgColor: Colors.white.withValues(alpha: 0.03),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.08),
        width: 1.0,
      ),
      blurSigma: 16.0,
      padding: padding ?? const EdgeInsets.all(20.0),
      child: child,
    );
  }
}
