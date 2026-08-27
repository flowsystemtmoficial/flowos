import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';

class AdminEventFormPage extends ConsumerStatefulWidget {
  final Map<String, dynamic>? event;
  const AdminEventFormPage({super.key, required this.event});

  @override
  ConsumerState<AdminEventFormPage> createState() => _AdminEventFormPageState();
}

class _AdminEventFormPageState extends ConsumerState<AdminEventFormPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  bool _isUploadingCover = false;

  Color get _orange => ClientConfig.primaryColor;

  // Controllers
  late TextEditingController _titleCtrl;
  late TextEditingController _descriptionCtrl;
  late TextEditingController _locationCtrl;
  late TextEditingController _capacityCtrl;
  late TextEditingController _priceCtrl;

  // State fields
  String _type = 'graduation';
  String _visibility = 'internal';
  DateTime? _startsAt;
  DateTime? _endsAt;
  DateTime? _registrationOpensAt;
  DateTime? _registrationClosesAt;
  bool _requiresApproval = false;
  bool _allowCoupons = false;
  String? _coverUrl;
  String? _coverStorageId;

  bool get _isEditing => widget.event != null;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _titleCtrl = TextEditingController(text: e?['title'] ?? '');
    _descriptionCtrl = TextEditingController(text: e?['description'] ?? '');
    _locationCtrl = TextEditingController(text: e?['location'] ?? '');
    _capacityCtrl = TextEditingController(
      text: e?['capacity']?.toString() ?? '',
    );
    final priceCents = e?['priceCents'] as num?;
    _priceCtrl = TextEditingController(
      text: priceCents != null && priceCents > 0
          ? (priceCents / 100).toStringAsFixed(2)
          : '',
    );

    if (e != null) {
      _type = e['type'] as String? ?? 'graduation';
      _visibility = e['visibility'] as String? ?? 'internal';
      _requiresApproval = e['requiresApproval'] as bool? ?? false;
      _allowCoupons = e['allowCoupons'] as bool? ?? false;
      _coverUrl = e['coverUrl'] as String?;
      _coverStorageId = e['coverStorageId'] as String?;
      final tsStartsAt = _parseTimestamp(e['startsAt']);
      if (tsStartsAt != null) {
        _startsAt = DateTime.fromMillisecondsSinceEpoch(tsStartsAt);
      }
      final tsEndsAt = _parseTimestamp(e['endsAt']);
      if (tsEndsAt != null) {
        _endsAt = DateTime.fromMillisecondsSinceEpoch(tsEndsAt);
      }
      final tsRegOpensAt = _parseTimestamp(e['registrationOpensAt']);
      if (tsRegOpensAt != null) {
        _registrationOpensAt = DateTime.fromMillisecondsSinceEpoch(tsRegOpensAt);
      }
      final tsRegClosesAt = _parseTimestamp(e['registrationClosesAt']);
      if (tsRegClosesAt != null) {
        _registrationClosesAt = DateTime.fromMillisecondsSinceEpoch(tsRegClosesAt);
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _locationCtrl.dispose();
    _capacityCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({
    required String label,
    DateTime? initial,
    required ValueChanged<DateTime> onPicked,
    DateTime? firstDate,
  }) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: firstDate ?? DateTime(2024),
      lastDate: DateTime(2040),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.dark(
            primary: _orange,
            onPrimary: Colors.white,
            surface: const Color(0xFF1A1A1A),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: initial != null
          ? TimeOfDay.fromDateTime(initial)
          : const TimeOfDay(hour: 9, minute: 0),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.dark(
            primary: _orange,
            onPrimary: Colors.white,
            surface: const Color(0xFF1A1A1A),
            onSurface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (time == null || !mounted) return;
    onPicked(DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  String _formatDt(DateTime? dt) {
    if (dt == null) return 'Selecionar';
    final months = [
      'jan',
      'fev',
      'mar',
      'abr',
      'mai',
      'jun',
      'jul',
      'ago',
      'set',
      'out',
      'nov',
      'dez',
    ];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startsAt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione a data de início do evento.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final priceText = _priceCtrl.text.trim().replaceAll(',', '.');
      final priceCents =
          priceText.isNotEmpty && double.tryParse(priceText) != null
          ? (double.parse(priceText) * 100).round()
          : null;
      final capacity = _capacityCtrl.text.trim().isNotEmpty
          ? int.tryParse(_capacityCtrl.text.trim())
          : null;

      final args = <String, dynamic>{
        'token': token,
        'title': _titleCtrl.text.trim(),
        'visibility': _visibility,
        'startsAt': _startsAt!.millisecondsSinceEpoch,
        'requiresApproval': _requiresApproval,
        'allowCoupons': _allowCoupons,
      };

      if (!_isEditing) {
        args['type'] = _type;
      }

      if (_coverStorageId != null) {
        args['coverStorageId'] = _coverStorageId;
      }

      if (_descriptionCtrl.text.trim().isNotEmpty) {
        args['description'] = _descriptionCtrl.text.trim();
      }
      if (_locationCtrl.text.trim().isNotEmpty) {
        args['location'] = _locationCtrl.text.trim();
      }
      if (_endsAt != null) args['endsAt'] = _endsAt!.millisecondsSinceEpoch;
      if (_registrationOpensAt != null) {
        args['registrationOpensAt'] =
            _registrationOpensAt!.millisecondsSinceEpoch;
      }
      if (_registrationClosesAt != null) {
        args['registrationClosesAt'] =
            _registrationClosesAt!.millisecondsSinceEpoch;
      }
      if (priceCents != null) args['priceCents'] = priceCents;
      if (capacity != null) args['capacity'] = capacity;

      if (_isEditing) {
        args['id'] = widget.event!['_id'];
        await client.mutation('events:updateEvent', args);
      } else {
        await client.mutation('events:createEvent', args);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEditing ? 'Evento atualizado!' : 'Evento criado!'),
            backgroundColor: const Color(0xFF1A1A1A),
          ),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red.shade900,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: Text(
          _isEditing ? 'Editar Evento' : 'Novo Evento',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          if (_isSaving)
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(_orange),
                ),
              ),
            )
          else
            TextButton(
              onPressed: _save,
              child: Text(
                'Salvar',
                style: TextStyle(
                  color: _orange,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
        ],
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: Colors.white.withValues(alpha: 0.06),
          ),
        ),
      ),
      body: AnimatedBackground(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
            children: [
              _buildCoverPicker(),
              _sectionTitle('INFORMAÇÕES BÁSICAS'),
              const SizedBox(height: 12),

              // Title
              _buildTextField(
                _titleCtrl,
                'Título do Evento *',
                maxLines: 1,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Título é obrigatório'
                    : null,
              ),
              const SizedBox(height: 14),

              // Description
              _buildTextField(_descriptionCtrl, 'Descrição', maxLines: 3),
              const SizedBox(height: 14),

              // Type
              _sectionTitle('TIPO DE EVENTO'),
              const SizedBox(height: 10),
              _buildTypeSelector(),
              const SizedBox(height: 20),

              // Visibility
              _sectionTitle('VISIBILIDADE'),
              const SizedBox(height: 10),
              _buildVisibilitySelector(),
              const SizedBox(height: 20),

              // Dates
              _sectionTitle('DATAS E HORÁRIOS'),
              const SizedBox(height: 12),
              _buildDateTile(
                icon: Icons.play_circle_outline,
                label: 'Início do Evento *',
                value: _formatDt(_startsAt),
                isSet: _startsAt != null,
                onTap: () => _pickDateTime(
                  label: 'Início',
                  initial: _startsAt,
                  onPicked: (dt) => setState(() => _startsAt = dt),
                ),
              ),
              const SizedBox(height: 10),
              _buildDateTile(
                icon: Icons.stop_circle_outlined,
                label: 'Término do Evento',
                value: _formatDt(_endsAt),
                isSet: _endsAt != null,
                onTap: () => _pickDateTime(
                  label: 'Término',
                  initial: _endsAt ?? _startsAt,
                  onPicked: (dt) => setState(() => _endsAt = dt),
                ),
                onClear: _endsAt != null
                    ? () => setState(() => _endsAt = null)
                    : null,
              ),
              const SizedBox(height: 10),
              _buildDateTile(
                icon: Icons.login_outlined,
                label: 'Inscrições Abertas em',
                value: _formatDt(_registrationOpensAt),
                isSet: _registrationOpensAt != null,
                onTap: () => _pickDateTime(
                  label: 'Inscrições abrem',
                  initial: _registrationOpensAt,
                  onPicked: (dt) => setState(() => _registrationOpensAt = dt),
                ),
                onClear: _registrationOpensAt != null
                    ? () => setState(() => _registrationOpensAt = null)
                    : null,
              ),
              const SizedBox(height: 10),
              _buildDateTile(
                icon: Icons.logout_outlined,
                label: 'Inscrições Encerram em',
                value: _formatDt(_registrationClosesAt),
                isSet: _registrationClosesAt != null,
                onTap: () => _pickDateTime(
                  label: 'Inscrições encerram',
                  initial: _registrationClosesAt,
                  onPicked: (dt) => setState(() => _registrationClosesAt = dt),
                ),
                onClear: _registrationClosesAt != null
                    ? () => setState(() => _registrationClosesAt = null)
                    : null,
              ),
              const SizedBox(height: 20),

              // Location
              _sectionTitle('LOCAL E CAPACIDADE'),
              const SizedBox(height: 12),
              _buildTextField(
                _locationCtrl,
                'Local do Evento',
                maxLines: 1,
                prefixIcon: const Icon(
                  Icons.place_outlined,
                  color: Colors.white38,
                  size: 20,
                ),
              ),
              const SizedBox(height: 14),
              _buildTextField(
                _capacityCtrl,
                'Capacidade Máxima (vagas)',
                keyboardType: TextInputType.number,
                prefixIcon: const Icon(
                  Icons.people_outline,
                  color: Colors.white38,
                  size: 20,
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return null;
                  final n = int.tryParse(v);
                  if (n == null || n <= 0) {
                    return 'Capacidade deve ser maior que zero';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Pricing
              _sectionTitle('PREÇO'),
              const SizedBox(height: 12),
              _buildTextField(
                _priceCtrl,
                'Valor (R\$) — deixe vazio para gratuito',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                prefixIcon: const Icon(
                  Icons.attach_money,
                  color: Colors.white38,
                  size: 20,
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return null;
                  final cleaned = v.replaceAll(',', '.');
                  if (double.tryParse(cleaned) == null) return 'Valor inválido';
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // Options
              _sectionTitle('OPÇÕES'),
              const SizedBox(height: 10),
              _buildSwitchTile(
                icon: Icons.how_to_reg_outlined,
                label: 'Requer Aprovação Manual',
                subtitle: 'Inscrições ficam pendentes até aprovação',
                value: _requiresApproval,
                onChanged: (v) => setState(() => _requiresApproval = v),
              ),
              const SizedBox(height: 8),
              _buildSwitchTile(
                icon: Icons.confirmation_number_outlined,
                label: 'Aceitar Cupons de Desconto',
                subtitle: 'Permite usar cupons para reduzir o preço',
                value: _allowCoupons,
                onChanged: (v) => setState(() => _allowCoupons = v),
              ),
              const SizedBox(height: 30),

              // Save button
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _isEditing ? 'Salvar Alterações' : 'Criar Evento',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white38,
        fontSize: 10,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    Widget? prefixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 13),
        prefixIcon: prefixIcon,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: _orange, width: 1.5),
        ),
        errorStyle: const TextStyle(color: Color(0xFFEF5350)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }

  Widget _buildTypeSelector() {
    const types = [
      {
        'value': 'graduation',
        'label': 'Graduação',
        'icon': Icons.military_tech_outlined,
        'color': Color(0xFFFF6D00),
      },
      {
        'value': 'tournament',
        'label': 'Torneio',
        'icon': Icons.emoji_events_outlined,
        'color': Color(0xFFFFC107),
      },
      {
        'value': 'seminar',
        'label': 'Seminário',
        'icon': Icons.school_outlined,
        'color': Color(0xFF64B5F6),
      },
    ];
    return Row(
      children: types.map((t) {
        final isSelected = _type == t['value'];
        final color = t['color'] as Color;
        return Expanded(
          child: GestureDetector(
            onTap: _isEditing
                ? null
                : () => setState(() => _type = t['value'] as String),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: isSelected
                    ? color.withValues(alpha: 0.15)
                    : Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? color.withValues(alpha: 0.5)
                      : Colors.white.withValues(alpha: 0.06),
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    t['icon'] as IconData,
                    color: isSelected ? color : Colors.white38,
                    size: 22,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t['label'] as String,
                    style: TextStyle(
                      color: isSelected ? color : Colors.white38,
                      fontSize: 11,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildVisibilitySelector() {
    return Row(
      children: [
        Expanded(
          child: _visibilityOption(
            'internal',
            'Interno',
            Icons.lock_outline,
            'Só alunos do CT',
            Colors.white54,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _visibilityOption(
            'public',
            'Público',
            Icons.public,
            'Aberto a todos',
            const Color(0xFF66BB6A),
          ),
        ),
      ],
    );
  }

  Widget _visibilityOption(
    String value,
    String label,
    IconData icon,
    String desc,
    Color color,
  ) {
    final isSelected = _visibility == value;
    return GestureDetector(
      onTap: () => setState(() => _visibility = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.1)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? color.withValues(alpha: 0.4)
                : Colors.white.withValues(alpha: 0.06),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSelected ? color : Colors.white38, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: isSelected ? color : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    desc,
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                ],
              ),
            ),
            if (isSelected) Icon(Icons.check_circle, color: color, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildDateTile({
    required IconData icon,
    required String label,
    required String value,
    required bool isSet,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSet
              ? _orange.withValues(alpha: 0.07)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSet
                ? _orange.withValues(alpha: 0.3)
                : Colors.white.withValues(alpha: 0.06),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: isSet ? _orange : Colors.white38, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      color: isSet ? Colors.white : Colors.white38,
                      fontSize: 13,
                      fontWeight: isSet ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: const Icon(Icons.close, color: Colors.white38, size: 18),
              )
            else
              const Icon(
                Icons.edit_calendar_outlined,
                color: Colors.white24,
                size: 18,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String label,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(icon, color: value ? _orange : Colors.white38, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: value ? Colors.white : Colors.white70,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: _orange,
            activeTrackColor: _orange.withValues(alpha: 0.4),
            inactiveThumbColor: Colors.white38,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('FOTO DE CAPA'),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _isUploadingCover ? null : _pickCoverImage,
          child: Container(
            width: double.infinity,
            height: 160,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_coverUrl != null && _coverUrl!.isNotEmpty) ...[
                    Image.network(
                      _coverUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white38,
                              size: 40,
                            ),
                          ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.1),
                            Colors.black.withValues(alpha: 0.7),
                          ],
                        ),
                      ),
                    ),
                    const Positioned(
                      bottom: 12,
                      left: 16,
                      right: 16,
                      child: Row(
                        children: [
                          Icon(
                            Icons.photo_outlined,
                            color: Colors.white70,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Alterar imagem de capa',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _coverUrl = null;
                            _coverStorageId = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ] else if (_isUploadingCover) ...[
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                _orange,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Enviando imagem...',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            color: _orange.withValues(alpha: 0.8),
                            size: 32,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Adicionar Foto de Capa',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Recomendado: 16:9 (ex.: 800x450)',
                            style: TextStyle(
                              color: Colors.white24,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Future<void> _pickCoverImage() async {
    // final navigator = Navigator.of(context); // removed unused navigator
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
                  'Alterar Foto de Capa',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: _orange,
                ),
                title: const Text(
                  'Escolher da Galeria',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.gallery),
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: _orange),
                title: const Text(
                  'Tirar Foto',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () => context.pop(ImageSource.camera),
              )),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

    if (source == null) return;

    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 576,
      imageQuality: 85,
    );
    if (image == null) return;

    setState(() {
      _isUploadingCover = true;
    });

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // 1. Generate upload URL
      final postUrl = await client.mutation('auth:generateUploadUrl', {
        'token': token,
      });

      // 2. Upload photo bytes
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem ao servidor.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];

      // 3. Resolve the public URL of the uploaded image
      final resolvedUrl = await client.query('files:getUrl', {
        'storageId': storageId,
      }, true);

      if (mounted) {
        setState(() {
          _coverStorageId = storageId;
          _coverUrl = resolvedUrl as String?;
          _isUploadingCover = false;
        });
        scaffoldMessenger.showSnackBar(
          const SnackBar(
            content: Text('Foto de capa carregada com sucesso!'),
            backgroundColor: Color(0xFF1A1A1A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text('Erro ao enviar foto de capa: $e'),
            backgroundColor: Colors.red.shade900,
          ),
        );
        setState(() {
          _isUploadingCover = false;
        });
      }
    }
  }

  int? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? double.tryParse(value)?.toInt();
    return null;
  }
}
