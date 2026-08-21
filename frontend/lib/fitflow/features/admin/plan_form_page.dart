import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../../../core/widgets/flow_app_bar_title.dart';
import 'package:go_router/go_router.dart';

class PlanFormPage extends ConsumerStatefulWidget {
  final Map<String, dynamic>? plan; // Null if creating new

  const PlanFormPage({super.key, this.plan});

  @override
  ConsumerState<PlanFormPage> createState() => _PlanFormPageState();
}

class _PlanFormPageState extends ConsumerState<PlanFormPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late final TextEditingController _amountController;
  late final TextEditingController _maxModalitiesController;
  late final TextEditingController _maxCategoriesController;

  String _selectedType = 'monthly';
  bool _allowsCatchAll = true;
  bool _isActive = true;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.plan;
    _nameController = TextEditingController(text: p?['name'] ?? '');
    _descController = TextEditingController(text: p?['description'] ?? '');
    _amountController = TextEditingController(text: p?['amount']?.toString() ?? '0');
    _maxModalitiesController = TextEditingController(text: p?['maxModalities']?.toString() ?? '');
    _maxCategoriesController = TextEditingController(text: p?['maxCategories']?.toString() ?? '');
    _selectedType = p?['type'] ?? 'monthly';
    _allowsCatchAll = p?['allowsDefaultCatchAll'] ?? true;
    _isActive = p?['active'] ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _amountController.dispose();
    _maxModalitiesController.dispose();
    _maxCategoriesController.dispose();
    super.dispose();
  }

  Future<void> _savePlan() async {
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

      final amount = double.tryParse(_amountController.text) ?? 0.0;
      final maxModalities = int.tryParse(_maxModalitiesController.text);
      final maxCategories = int.tryParse(_maxCategoriesController.text);

      final Map<String, dynamic> args = {
        'token': token,
        'name': _nameController.text.trim(),
        'description': _descController.text.trim(),
        'amount': amount,
        'type': _selectedType,
      };

      if (maxModalities != null) args['maxModalities'] = maxModalities;
      if (maxCategories != null) args['maxCategories'] = maxCategories;
      args['allowsDefaultCatchAll'] = _allowsCatchAll;

      if (widget.plan == null) {
        // Create plan (uses action!)
        await client.action('plans:createPlan', args);
      } else {
        // Edit plan (uses mutation!)
        args['id'] = widget.plan!['_id'];
        args['active'] = _isActive;
        await client.mutation('plans:updateInternalPlan', args);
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
    final isEdit = widget.plan != null;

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
        title: FlowAppBarTitle(
          title: isEdit ? 'Editar Plano' : 'Novo Plano', 
          icon: Icons.card_membership_outlined,
          gradientColors: const [Color(0xFF00F0FF), Color(0xFF0083B0)],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                ),
              )
            : SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 600),
                    tween: Tween<double>(begin: 0.0, end: 1.0),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) {
                      return Opacity(
                        opacity: value,
                        child: Transform.translate(
                          offset: Offset(0, 30 * (1.0 - value)),
                          child: child,
                        ),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
                            child: Container(
                              padding: const EdgeInsets.all(24.0),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.03),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 30,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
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
                                                style: const TextStyle(color: Colors.redAccent, fontSize: 13, fontWeight: FontWeight.w500),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                    ],

                                    // Name
                                    TextFormField(
                                      controller: _nameController,
                                      style: const TextStyle(color: Colors.white, fontSize: 15),
                                      decoration: _inputDecoration('Nome do Plano', Icons.card_membership),
                                      validator: (v) => v == null || v.trim().isEmpty ? 'Informe o nome do plano' : null,
                                    ),
                                    const SizedBox(height: 18),

                                    // Description
                                    TextFormField(
                                      controller: _descController,
                                      style: const TextStyle(color: Colors.white, fontSize: 15),
                                      maxLines: 2,
                                      decoration: _inputDecoration('Descrição (Opcional)', Icons.description_outlined),
                                    ),
                                    const SizedBox(height: 18),

                                    Row(
                                      children: [
                                        // Amount
                                        Expanded(
                                          child: TextFormField(
                                            controller: _amountController,
                                            style: const TextStyle(color: Colors.white, fontSize: 15),
                                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                            decoration: _inputDecoration('Valor R\$', Icons.attach_money),
                                            validator: (v) {
                                              if (v == null || v.isEmpty) return 'Informe o valor';
                                              if (double.tryParse(v) == null) return 'Inválido';
                                              return null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        // Type
                                        Expanded(
                                          child: DropdownButtonFormField<String>(
                                            initialValue: _selectedType,
                                            dropdownColor: const Color(0xFF1A1A1A),
                                            style: const TextStyle(color: Colors.white, fontSize: 15),
                                            icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white54),
                                            decoration: _inputDecoration('Tipo', Icons.today),
                                            items: const [
                                              DropdownMenuItem(value: 'monthly', child: Text('Mensal')),
                                              DropdownMenuItem(value: 'daily', child: Text('Diário')),
                                            ],
                                            onChanged: (val) => setState(() => _selectedType = val ?? 'monthly'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 18),

                                    Row(
                                      children: [
                                        // Max Modalities
                                        Expanded(
                                          child: TextFormField(
                                            controller: _maxModalitiesController,
                                            style: const TextStyle(color: Colors.white, fontSize: 15),
                                            keyboardType: TextInputType.number,
                                            decoration: _inputDecoration('Limite Modalidades', Icons.fitness_center),
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        // Max Categories
                                        Expanded(
                                          child: TextFormField(
                                            controller: _maxCategoriesController,
                                            style: const TextStyle(color: Colors.white, fontSize: 15),
                                            keyboardType: TextInputType.number,
                                            decoration: _inputDecoration('Limite Turmas', Icons.calendar_month),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 24),

                                    // Allows Catch All Switch
                                    _buildSwitchTile(
                                      title: 'Permite Qualquer Horário',
                                      subtitle: 'Alunos com este plano podem treinar em qualquer horário flexível',
                                      value: _allowsCatchAll,
                                      onChanged: (val) => setState(() => _allowsCatchAll = val),
                                    ),

                                    if (isEdit) ...[
                                      const SizedBox(height: 12),
                                      // Active Switch
                                      _buildSwitchTile(
                                        title: 'Plano Ativo',
                                        subtitle: 'Alunos novos podem contratar este plano',
                                        value: _isActive,
                                        onChanged: (val) => setState(() => _isActive = val),
                                      ),
                                    ],

                                    const SizedBox(height: 32),

                                    // Save Button with Gradient
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        gradient: const LinearGradient(
                                          colors: [Color(0xFF00F0FF), Color(0xFF0083B0)],
                                          begin: Alignment.centerLeft,
                                          end: Alignment.centerRight,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                                            blurRadius: 16,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: ElevatedButton(
                                        onPressed: _savePlan,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          shadowColor: Colors.transparent,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(vertical: 18),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                        ),
                                        child: Text(
                                          isEdit ? 'Salvar Alterações' : 'Criar Plano',
                                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Material(
        color: Colors.transparent,
        child: SwitchListTile(
          title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 11)),
          value: value,
          activeThumbColor: const Color(0xFF00F0FF),
          activeTrackColor: const Color(0xFF00F0FF).withValues(alpha: 0.2),
          inactiveThumbColor: Colors.white54,
          inactiveTrackColor: Colors.white10,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          onChanged: onChanged,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: Colors.white54, size: 20),
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white30),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.02),
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.redAccent.withValues(alpha: 0.5)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }
}

