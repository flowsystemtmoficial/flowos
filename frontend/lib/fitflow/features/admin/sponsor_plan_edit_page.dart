import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/org_brand_colors.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';

/// Tela dedicada para criação e edição de planos de patrocínio.
class SponsorPlanEditPage extends ConsumerStatefulWidget {
  /// Se `null`, cria um novo plano. Caso contrário, edita o plano existente.
  final Map<String, dynamic>? plan;

  const SponsorPlanEditPage({super.key, this.plan});

  @override
  ConsumerState<SponsorPlanEditPage> createState() => _SponsorPlanEditPageState();
}

class _SponsorPlanEditPageState extends ConsumerState<SponsorPlanEditPage> {
  final _formKey = GlobalKey<FormState>();

  bool _isSaving = false;

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _amountController = TextEditingController();
  final List<TextEditingController> _benefitControllers = [];

  bool _active = true;

  bool get _isEditing => widget.plan != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final p = widget.plan!;
      _nameController.text = p['name'] ?? '';
      _descriptionController.text = p['description'] ?? '';
      _amountController.text = p['amount']?.toString() ?? '';
      _active = p['active'] as bool? ?? true;

      final benefits = p['benefits'] as List<dynamic>? ?? [];
      for (final b in benefits) {
        _benefitControllers.add(
          TextEditingController(text: b.toString()),
        );
      }
    }

    if (_benefitControllers.isEmpty) {
      _benefitControllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _amountController.dispose();
    for (final c in _benefitControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addBenefit() {
    setState(() => _benefitControllers.add(TextEditingController()));
  }

  void _removeBenefit(int index) {
    if (_benefitControllers.length > 1) {
      setState(() {
        final c = _benefitControllers.removeAt(index);
        c.dispose();
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final double amount =
          double.tryParse(
            _amountController.text.trim().replaceAll(',', '.'),
          ) ??
          0.0;
      final List<String> benefits =
          _benefitControllers
              .map((c) => c.text.trim())
              .where((t) => t.isNotEmpty)
              .toList();

      if (_isEditing) {
        await client.mutation('sponsorPlans:update', {
          'token': token,
          'id': widget.plan!['_id'],
          'name': _nameController.text.trim(),
          'description': _descriptionController.text.trim(),
          'amount': amount,
          'benefits': benefits,
          'active': _active,
        });
      } else {
        await client.mutation('sponsorPlans:create', {
          'token': token,
          'name': _nameController.text.trim(),
          'description': _descriptionController.text.trim(),
          'amount': amount,
          'benefits': benefits,
        });
      }

      context.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao salvar: ${e.toString().replaceAll('Exception: ', '')}',
            ),
          ),
        );
      }
    }
  }

  InputDecoration _inputDecoration(String label, {IconData? icon, required Color primary}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 13),
      prefixIcon:
          icon != null
              ? Icon(icon, color: primary.withValues(alpha: 0.7), size: 20)
              : null,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authNotifierProvider);
    final brand = OrgBrandColors.fromRef(ref);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: brand.secondary.withValues(alpha: 0.25),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          _isEditing ? 'Editar Plano de Apoio' : 'Novo Plano de Apoio',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          if (!_isSaving)
            TextButton(
              onPressed: _save,
              child: Text(
                'Salvar',
                style: TextStyle(
                  color: brand.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(brand.primary),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                // ─── Identificação ───────────────────────────────────
                const _SectionHeader(
                  icon: Icons.monetization_on_outlined,
                  label: 'IDENTIFICAÇÃO DO PLANO',
                ),
                const SizedBox(height: 12),
                _GlassCard(
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        decoration: _inputDecoration(
                          'Nome do Plano *',
                          icon: Icons.label_outline,
                          primary: brand.primary,
                        ),
                        validator:
                            (v) =>
                                v == null || v.trim().isEmpty
                                    ? 'Nome é obrigatório'
                                    : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _descriptionController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        maxLines: 2,
                        decoration: _inputDecoration(
                          'Descrição (opcional)',
                          icon: Icons.notes_outlined,
                          primary: brand.primary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _amountController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _inputDecoration(
                          'Valor Mensal (R\$) *',
                          icon: Icons.attach_money,
                          primary: brand.primary,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Valor é obrigatório';
                          }
                          final parsed = double.tryParse(
                            v.trim().replaceAll(',', '.'),
                          );
                          if (parsed == null) {
                            return 'Digite um número válido';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ─── Status ───────────────────────────────────────────
                if (_isEditing) ...[
                  const _SectionHeader(
                    icon: Icons.toggle_on_outlined,
                    label: 'STATUS',
                  ),
                  const SizedBox(height: 12),
                  _GlassCard(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Plano Ativo',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _active
                                  ? 'Visível para novos apoiadores'
                                  : 'Oculto para novos apoiadores',
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        Switch(
                          value: _active,
                          onChanged: (val) => setState(() => _active = val),
                          activeThumbColor: brand.primary,
                          activeTrackColor: brand.primary.withValues(alpha: 0.3),
                          inactiveThumbColor: Colors.white30,
                          inactiveTrackColor: Colors.white10,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // ─── Benefícios ───────────────────────────────────────
                Row(
                  children: [
                    const Expanded(
                      child: _SectionHeader(
                        icon: Icons.check_circle_outline,
                        label: 'BENEFÍCIOS E ENTREGAS',
                      ),
                    ),
                    _AddButton(onPressed: _addBenefit),
                  ],
                ),
                const SizedBox(height: 6),
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Liste o que o patrocinador receberá ao assinar este plano.',
                    style: TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ),
                ..._buildBenefitFields(brand),

                const SizedBox(height: 32),

                // ─── Botão Salvar ─────────────────────────────────────
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brand.primary,
                      foregroundColor: brand.onPrimary,
                      disabledBackgroundColor: brand.primary.withValues(alpha: 0.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child:
                        _isSaving
                            ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                            : Text(
                              _isEditing ? 'Salvar Alterações' : 'Criar Plano',
                              style: TextStyle(
                                color: brand.onPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                letterSpacing: 0.3,
                              ),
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

  List<Widget> _buildBenefitFields(OrgBrandColors brand) {
    return List.generate(_benefitControllers.length, (index) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: TextFormField(
                    controller: _benefitControllers[index],
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Ex: Logo no telão durante eventos',
                      hintStyle: const TextStyle(
                        color: Colors.white24,
                        fontSize: 13,
                      ),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: brand.primary.withValues(
                              alpha: 0.15,
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: brand.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.04),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: brand.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_benefitControllers.length > 1) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _removeBenefit(index),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.redAccent.withValues(alpha: 0.2),
                    ),
                  ),
                  child: const Icon(
                    Icons.remove,
                    color: Colors.redAccent,
                    size: 18,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    });
  }
}

// ─── Widgets auxiliares ────────────────────────────────────────────────────

class _SectionHeader extends ConsumerWidget {
  final IconData icon;
  final String label;

  const _SectionHeader({required this.icon, required this.label});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = OrgBrandColors.fromRef(ref);
    return Row(
      children: [
        Icon(icon, color: brand.primary, size: 16),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _GlassCard extends ConsumerWidget {
  final Widget child;

  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _AddButton extends ConsumerWidget {
  final VoidCallback onPressed;

  const _AddButton({required this.onPressed});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = OrgBrandColors.fromRef(ref);
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: brand.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: brand.primary.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add, color: brand.primary, size: 14),
            const SizedBox(width: 4),
            Text(
              'Adicionar',
              style: TextStyle(
                color: brand.primary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
