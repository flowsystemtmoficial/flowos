import 'dart:ui';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';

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
  late final TextEditingController _phoneController;
  late final TextEditingController _amountController;
  late final TextEditingController _discountController;
  late final TextEditingController _dueDayController;
  late final TextEditingController _cpfController;
  late final TextEditingController _birthDateController;
  late final TextEditingController _instagramController;

  String? _selectedCategory;
  String? _selectedPlan;
  String? _selectedRole = 'student';
  bool _isLoading = false;
  List<dynamic> _categories = [];
  List<dynamic> _plans = [];
  String? _error;

  String? _imageStorageId;
  String? _avatarUrl;
  bool _isUploadingAvatar = false;
  bool _avatarDeleted = false;

  @override
  void initState() {
    super.initState();
    
    final m = widget.member;
    _nameController = TextEditingController(text: m?['name'] ?? '');
    _emailController = TextEditingController(text: m?['email'] ?? '');
    _phoneController = TextEditingController(text: m?['phone'] ?? '');
    _amountController = TextEditingController(text: m?['monthlyAmount']?.toString() ?? '0');
    _discountController = TextEditingController(text: m?['discountAmount']?.toString() ?? '0');
    _dueDayController = TextEditingController(text: m?['dueDay']?.toString() ?? DateTime.now().day.toString());
    _cpfController = TextEditingController(text: m?['cpf'] ?? '');
    _birthDateController = TextEditingController(text: m?['birthDate'] ?? '');
    _instagramController = TextEditingController(text: m?['instagram'] ?? '');
    _selectedCategory = m?['categoryId'];
    _selectedPlan = m?['planId'];
    _imageStorageId = m?['imageStorageId'];
    _avatarUrl = m?['avatarUrl'];

    _selectedRole = widget.initialRole ?? 'student';
    if (m != null) {
      final rawRoles = (m['roles'] as List?)?.map((r) => r.toString().toLowerCase()).toList() ?? [];
      if (rawRoles.contains('admin')) {
        _selectedRole = 'admin';
      } else if (rawRoles.contains('instructor') || rawRoles.contains('instrutor') || rawRoles.contains('professor')) {
        _selectedRole = 'instructor';
      } else {
        _selectedRole = 'student';
      }
    }

    _fetchMetadata();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _amountController.dispose();
    _discountController.dispose();
    _dueDayController.dispose();
    _cpfController.dispose();
    _birthDateController.dispose();
    _instagramController.dispose();
    super.dispose();
  }

  Future<void> _fetchMetadata() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) return;

      final cats = await client.query('categories:listByToken', {'token': token});
      final pls = await client.query('plans:getPlans', {'token': token});

      setState(() {
        _categories = cats ?? [];
        _plans = pls ?? [];
      });
    } catch (e) {
      // Non-blocking error for dropdowns
    }
  }

  void _onPlanChanged(String? planId) {
    if (planId == null) return;
    setState(() {
      _selectedPlan = planId;
      final plan = _plans.firstWhere((p) => p['_id'] == planId, orElse: () => null);
      if (plan != null) {
        _amountController.text = plan['amount']?.toString() ?? '0';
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
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFFC6F432),
              onPrimary: Colors.white,
              surface: Color(0xFF161616),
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
        setState(() {
          if (selectedCoupon['discountType'] == 'percentage') {
            final monthlyAmount = double.tryParse(_amountController.text) ?? 0.0;
            final discountValue = (selectedCoupon['discountValue'] as num).toDouble();
            final calculatedDiscount = (monthlyAmount * discountValue) / 100;
            _discountController.text = calculatedDiscount.toStringAsFixed(2);
          } else {
            _discountController.text = selectedCoupon['discountValue']?.toString() ?? '0';
          }
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cupom ${selectedCoupon['code']} aplicado!')),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    }
  }

  Future<void> _pickProfileImage() async {
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final ImagePicker picker = ImagePicker();

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFF161616),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Material(color: Colors.transparent, child: const ListTile(
                title: Text(
                  'Selecionar Origem da Foto',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: Color(0xFFC6F432)),
                title: const Text('Escolher da Galeria', style: TextStyle(color: Colors.white)),
                onTap: () => context.pop(ImageSource.gallery),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(Icons.camera_alt_outlined, color: Color(0xFFC6F432)),
                title: const Text('Tirar Foto', style: TextStyle(color: Colors.white)),
                onTap: () => context.pop(ImageSource.camera),
              )),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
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
                  color: const Color(0xFFC6F432).withValues(alpha: 0.8),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFC6F432).withValues(alpha: 0.15),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: ClipOval(
                child: _isUploadingAvatar
                    ? const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFC6F432)),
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
                            child: const Icon(
                              Icons.camera_alt_outlined,
                              size: 32,
                              color: Color(0xFFC6F432),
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
                  decoration: const BoxDecoration(
                    color: Color(0xFFC6F432),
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

      args['email'] = _emailController.text.trim();
      args['phone'] = _phoneController.text.trim();
      if (_selectedCategory != null) args['categoryId'] = _selectedCategory;
      if (_selectedPlan != null) args['planId'] = _selectedPlan;
      if (_dueDayController.text.isNotEmpty) args['dueDay'] = int.tryParse(_dueDayController.text);
      if (_cpfController.text.trim().isNotEmpty) args['cpf'] = _cpfController.text.trim();
      if (_birthDateController.text.trim().isNotEmpty) args['birthDate'] = _birthDateController.text.trim();
      if (_instagramController.text.trim().isNotEmpty) args['instagram'] = _instagramController.text.trim();
      
      args['roles'] = [_selectedRole ?? 'student'];

      if (_imageStorageId != null) {
        args['imageStorageId'] = _imageStorageId;
      } else if (_avatarDeleted) {
        args['imageStorageId'] = null;
      }

      if (widget.member == null) {
        // Create new member
        await client.mutation('members:createStudent', args);
      } else {
        // Edit existing member
        args['id'] = widget.member!['_id'];
        await client.mutation('members:updateStudent', args);
      }

      if (mounted) {
        context.pop(true);
      }
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.member != null;
    final topPadding = MediaQuery.of(context).padding.top + kToolbarHeight + 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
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
        title: Text(
          isEdit ? 'Editar Membro' : 'Novo Aluno',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 0.2),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFC6F432)),
                        strokeWidth: 3,
                      ),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Salvando dados...',
                      style: TextStyle(color: Colors.white54, fontSize: 14),
                    ),
                  ],
                ),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20.0, topPadding, 20.0, 40.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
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
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _emailController,
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              keyboardType: TextInputType.emailAddress,
                              decoration: _inputDecoration('E-mail', Icons.email_outlined),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Informe o e-mail';
                                }
                                final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
                                if (!emailRegex.hasMatch(v.trim())) {
                                  return 'E-mail inválido';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _phoneController,
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              keyboardType: TextInputType.phone,
                              decoration: _inputDecoration('Telefone', Icons.phone_outlined),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Informe o telefone' : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _cpfController,
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              keyboardType: TextInputType.number,
                              decoration: _inputDecoration('CPF (Opcional)', Icons.badge_outlined),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _birthDateController,
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              readOnly: true,
                              onTap: _selectBirthDate,
                              decoration: _inputDecoration('Data de Nascimento', Icons.cake_outlined),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _instagramController,
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              decoration: _inputDecoration('Instagram (Opcional)', Icons.camera_alt_outlined),
                            ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedRole,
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
                              onChanged: (val) => setState(() => _selectedRole = val),
                              icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
                            ),
                          ],
                        ),
                      ),


                      _buildSectionHeader('ASSINATURA E TURMA'),
                      const SizedBox(height: 12),
                      _buildGlassCard(
                        child: Column(
                          children: [
                            DropdownButtonFormField<String>(
                              initialValue: _selectedPlan,
                              isExpanded: true,
                              dropdownColor: const Color(0xFF1C1A17),
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              decoration: _inputDecoration('Plano', Icons.card_membership_outlined),
                              items: _plans.map<DropdownMenuItem<String>>((plan) {
                                return DropdownMenuItem<String>(
                                  value: plan['_id'],
                                  child: Text(
                                    '${plan['name']} - R\$ ${plan['amount']}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: _onPlanChanged,
                              icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
                            ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedCategory,
                              isExpanded: true,
                              dropdownColor: const Color(0xFF1C1A17),
                              style: const TextStyle(color: Colors.white, fontSize: 15),
                              decoration: _inputDecoration('Turma (Horário)', Icons.fitness_center_outlined),
                              items: _categories.map<DropdownMenuItem<String>>((cat) {
                                return DropdownMenuItem<String>(
                                  value: cat['_id'],
                                  child: Text(
                                    '${cat['name']} (${cat['time'] ?? 'Sem Horário'})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) => setState(() => _selectedCategory = val),
                              icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),

                      _buildSectionHeader('DETALHES FINANCEIROS'),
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
                                    decoration: _inputDecoration('Valor Mensal', Icons.attach_money),
                                    validator: (v) => v == null || v.isEmpty ? 'Informe o valor' : null,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: TextFormField(
                                    controller: _dueDayController,
                                    style: const TextStyle(color: Colors.white, fontSize: 15),
                                    keyboardType: TextInputType.number,
                                    decoration: _inputDecoration('Dia Venc.', Icons.calendar_today_outlined),
                                    validator: (v) => v == null || v.isEmpty ? 'Informe o dia' : null,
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
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _showCouponSelector,
                                icon: const Icon(Icons.confirmation_number_outlined, size: 18),
                                label: const Text('APLICAR CUPOM'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFC6F432),
                                  side: const BorderSide(color: Color(0xFFC6F432)),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 40),

                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFC6F432).withValues(alpha: 0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: _saveMember,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFC6F432),
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: Text(
                            isEdit ? 'Salvar Alterações' : 'Cadastrar Aluno',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: const Color(0xFFC6F432).withValues(alpha: 0.7), size: 20),
      labelText: label,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
      floatingLabelStyle: const TextStyle(color: Color(0xFFC6F432), fontSize: 14),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Color(0xFFC6F432)),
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

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
