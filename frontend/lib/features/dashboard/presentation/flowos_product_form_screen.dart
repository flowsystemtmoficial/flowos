import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';
import '../data/products_repository.dart';

/// Create/edit form for an FGA admin product catalog entry.
/// Pass [product] to edit an existing one; omit it to create a new product.
class FlowOSProductFormScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? product;

  const FlowOSProductFormScreen({super.key, this.product});

  bool get isEditing => product != null;

  @override
  ConsumerState<FlowOSProductFormScreen> createState() => _FlowOSProductFormScreenState();
}

class _FlowOSProductFormScreenState extends ConsumerState<FlowOSProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _eyebrowCtrl;
  late final TextEditingController _descriptionCtrl;
  late final TextEditingController _monthlyPriceCtrl;
  late final TextEditingController _setupFeeCtrl;

  late String _status;
  late int _colorIndex;
  late String _iconKey;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameCtrl = TextEditingController(text: p?['name'] as String? ?? '');
    _eyebrowCtrl = TextEditingController(text: p?['eyebrow'] as String? ?? '');
    _descriptionCtrl = TextEditingController(text: p?['description'] as String? ?? '');
    _monthlyPriceCtrl = TextEditingController(text: p?['monthly_price'] != null ? '${p!['monthly_price']}' : '');
    _setupFeeCtrl = TextEditingController(text: p?['setup_fee'] != null ? '${p!['setup_fee']}' : '');
    _status = p?['status'] as String? ?? 'active';

    final currentColor = p?['color'];
    _colorIndex = currentColor is Color ? kProductColorPalette.indexOf(currentColor).clamp(0, kProductColorPalette.length - 1) : 0;
    if (_colorIndex < 0) _colorIndex = 0;

    final currentIcon = p?['icon'];
    _iconKey = currentIcon is IconData
        ? kProductIconPalette.entries.firstWhere((e) => e.value == currentIcon, orElse: () => kProductIconPalette.entries.first).key
        : kProductIconPalette.keys.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _eyebrowCtrl.dispose();
    _descriptionCtrl.dispose();
    _monthlyPriceCtrl.dispose();
    _setupFeeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final data = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'eyebrow': _eyebrowCtrl.text.trim().isEmpty ? 'PRODUTO' : _eyebrowCtrl.text.trim().toUpperCase(),
      'description': _descriptionCtrl.text.trim(),
      'status': _status,
      'color': kProductColorPalette[_colorIndex],
      'icon': kProductIconPalette[_iconKey],
      'monthly_price': double.tryParse(_monthlyPriceCtrl.text.replaceAll(',', '.')) ?? 0.0,
      'setup_fee': double.tryParse(_setupFeeCtrl.text.replaceAll(',', '.')) ?? 0.0,
    };

    try {
      if (widget.isEditing) {
        data['id'] = widget.product!['id'];
        await ProductsRepository.update(ref, data);
      } else {
        await ProductsRepository.create(ref, data);
      }
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar produto: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: widget.isEditing ? 'EDITAR PRODUTO' : 'NOVO PRODUTO',
          icon: widget.isEditing ? Icons.edit_outlined : Icons.add_circle_outline,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _sectionLabel('NOME'),
                _textField(_nameCtrl, hint: 'Ex: Agenda OS', validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe um nome' : null),
                const SizedBox(height: 20),
                _sectionLabel('CATEGORIA (EYEBROW)'),
                _textField(_eyebrowCtrl, hint: 'Ex: GESTÃO & AGENDAMENTOS'),
                const SizedBox(height: 20),
                _sectionLabel('DESCRIÇÃO'),
                _textField(_descriptionCtrl, maxLines: 3, hint: 'Descrição curta do produto'),
                const SizedBox(height: 20),
                _sectionLabel('STATUS'),
                _statusSelector(),
                const SizedBox(height: 20),
                _sectionLabel('COR'),
                _colorSelector(),
                const SizedBox(height: 20),
                _sectionLabel('ÍCONE'),
                _iconSelector(),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionLabel('MENSALIDADE (R\$)'),
                          _textField(_monthlyPriceCtrl, keyboardType: TextInputType.number, hint: '149.90'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionLabel('TAXA DE SETUP (R\$)'),
                          _textField(_setupFeeCtrl, keyboardType: TextInputType.number, hint: '0.00'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007788),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: _saving
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                        : Text(
                            widget.isEditing ? 'SALVAR ALTERAÇÕES' : 'CRIAR PRODUTO',
                            style: GoogleFonts.inter(fontWeight: FontWeight.bold, letterSpacing: 0.5),
                          ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: GoogleFonts.inter(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
        ),
      );

  Widget _textField(
    TextEditingController controller, {
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white30),
        filled: true,
        fillColor: const Color(0xFF1F2833),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  Widget _statusSelector() {
    return Wrap(
      spacing: 10,
      children: kProductStatusLabels.entries.map((entry) {
        final selected = _status == entry.key;
        final color = productStatusColor(entry.key);
        return ChoiceChip(
          label: Text(entry.value),
          selected: selected,
          onSelected: (_) => setState(() => _status = entry.key),
          selectedColor: color.withValues(alpha: 0.25),
          backgroundColor: const Color(0xFF1F2833),
          labelStyle: TextStyle(color: selected ? color : Colors.white70, fontWeight: FontWeight.w600),
          side: BorderSide(color: selected ? color : Colors.white12),
        );
      }).toList(),
    );
  }

  Widget _colorSelector() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: List.generate(kProductColorPalette.length, (i) {
        final color = kProductColorPalette[i];
        final selected = _colorIndex == i;
        return GestureDetector(
          onTap: () => setState(() => _colorIndex = i),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2.5),
            ),
            child: selected ? const Icon(Icons.check, color: Colors.black, size: 18) : null,
          ),
        );
      }),
    );
  }

  Widget _iconSelector() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: kProductIconPalette.entries.map((entry) {
        final selected = _iconKey == entry.key;
        final color = kProductColorPalette[_colorIndex];
        return GestureDetector(
          onTap: () => setState(() => _iconKey = entry.key),
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.2) : const Color(0xFF1F2833),
              shape: BoxShape.circle,
              border: Border.all(color: selected ? color : Colors.white12, width: 1.5),
            ),
            child: Icon(entry.value, color: selected ? color : Colors.white54, size: 22),
          ),
        );
      }).toList(),
    );
  }
}
