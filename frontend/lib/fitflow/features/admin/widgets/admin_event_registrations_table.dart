import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_provider.dart';
import '../../../../core/utils/email_validator.dart';
import '../utils/event_registration_options.dart';
import '../utils/event_registration_utils.dart';

const _registrationStatuses = [
  'pending',
  'paid',
  'confirmed',
  'cancelled',
  'checked_in',
  'waitlist',
];

class AdminEventRegistrationsTable extends ConsumerStatefulWidget {
  final String eventId;
  final List<dynamic> registrations;
  final List<dynamic> priceLots;
  final String? eventType;
  final Color primary;
  final bool canWrite;
  final num eventPriceCents;
  final ValueChanged<Map<String, dynamic>> onRowUpdated;
  final ValueChanged<Map<String, dynamic>> onEdit;

  const AdminEventRegistrationsTable({
    super.key,
    required this.eventId,
    required this.registrations,
    required this.priceLots,
    required this.eventType,
    required this.primary,
    required this.canWrite,
    required this.eventPriceCents,
    required this.onRowUpdated,
    required this.onEdit,
  });

  @override
  ConsumerState<AdminEventRegistrationsTable> createState() =>
      _AdminEventRegistrationsTableState();
}

class _AdminEventRegistrationsTableState
    extends ConsumerState<AdminEventRegistrationsTable> {
  final Map<String, int> _inflight = {};
  final Map<String, _SaveStatus> _status = {};
  final Map<String, String> _errors = {};
  final Set<String> _savedPulse = {};

  Map<String, dynamic> _row(dynamic raw) => Map<String, dynamic>.from(raw as Map);

  Map<String, dynamic> _clone(Map<String, dynamic> reg) {
    return {
      ...reg,
      'student': Map<String, dynamic>.from((reg['student'] as Map?) ?? {}),
      if (reg['priceLot'] is Map)
        'priceLot': Map<String, dynamic>.from(reg['priceLot'] as Map),
      if (reg['payment'] is Map)
        'payment': Map<String, dynamic>.from(reg['payment'] as Map),
    };
  }

  String _rowId(Map<String, dynamic> reg) => reg['_id']?.toString() ?? '';

  Map<String, dynamic>? _findRow(String id) {
    for (final raw in widget.registrations) {
      final reg = _row(raw);
      if (_rowId(reg) == id) return reg;
    }
    return null;
  }

  void _beginSave(String id) {
    setState(() {
      _inflight[id] = (_inflight[id] ?? 0) + 1;
      _status[id] = _SaveStatus.saving;
      _errors.remove(id);
      _savedPulse.remove(id);
    });
  }

  void _endSave(String id) {
    if (!mounted) return;
    setState(() {
      final next = (_inflight[id] ?? 1) - 1;
      _inflight[id] = next < 0 ? 0 : next;
      if ((_inflight[id] ?? 0) == 0) {
        _status[id] = _SaveStatus.saved;
        _savedPulse.add(id);
      }
    });
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        if (_savedPulse.contains(id) && (_inflight[id] ?? 0) == 0) {
          _status[id] = _SaveStatus.idle;
          _savedPulse.remove(id);
        }
      });
    });
  }

  void _failSave(String id, Object error) {
    if (!mounted) return;
    setState(() {
      final next = (_inflight[id] ?? 1) - 1;
      _inflight[id] = next < 0 ? 0 : next;
      _status[id] = _SaveStatus.error;
      _errors[id] = error.toString().replaceAll('Exception: ', '');
    });
  }

  Future<void> _mutate(String path, Map<String, dynamic> args) async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    final token = await authProvider.authService.getToken();
    final client = authProvider.authService.client;
    if (token == null) throw Exception('Sessão expirada.');
    await client.mutation(path, {'token': token, ...args});
  }

  Future<void> _patchFields(
    Map<String, dynamic> reg,
    Map<String, dynamic> fields,
    Map<String, dynamic> Function(Map<String, dynamic> row) apply,
  ) async {
    final id = _rowId(reg);
    _beginSave(id);
    try {
      await _mutate('events:updateRegistrationByAdmin', {
        'registrationId': id,
        ...fields,
      });
      final current = _findRow(id) ?? reg;
      widget.onRowUpdated(apply(_clone(current)));
      _endSave(id);
    } catch (e) {
      _failSave(id, e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red.shade900,
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> _patchStudent(
    Map<String, dynamic> reg,
    String field,
    String value,
  ) {
    if (field == 'email') {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty && !isValidEmail(trimmed)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('E-mail inválido'),
            backgroundColor: Colors.orange,
          ),
        );
        return Future.value();
      }
    }
    return _patchFields(reg, {field: value}, (row) {
      final student = Map<String, dynamic>.from((row['student'] as Map?) ?? {});
      student[field == 'name'
          ? 'name'
          : field == 'email'
              ? 'email'
              : field == 'phone'
                  ? 'phone'
                  : field == 'whatsapp'
                      ? 'whatsapp'
                      : 'birthDate'] = value;
      row['student'] = student;
      return row;
    });
  }

  String _formatCents(num cents) =>
      'R\$ ${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')}';

  String _lotLabel(dynamic lot) {
    if (lot is! Map) return 'Sem lote';
    final name = lot['name']?.toString() ?? 'Lote';
    final cents = (lot['priceCents'] as num?) ?? 0;
    return '$name · ${_formatCents(cents)}';
  }

  Future<void> _assignLot(Map<String, dynamic> reg, String? lotId) async {
    final id = _rowId(reg);
    final previous = _clone(reg);
    final lot = widget.priceLots.cast<dynamic>().firstWhere(
      (item) => item is Map && item['_id']?.toString() == lotId,
      orElse: () => null,
    );
    widget.onRowUpdated(_clone(reg)
      ..['priceLotId'] = lotId
      ..['priceLot'] = lot is Map ? Map<String, dynamic>.from(lot) : null);

    _beginSave(id);
    try {
      await _mutate('events:assignRegistrationLot', {
        'registrationId': id,
        if (lotId != null && lotId.isNotEmpty) 'priceLotId': lotId,
      });
      _endSave(id);
    } catch (e) {
      widget.onRowUpdated(previous);
      _failSave(id, e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red.shade900,
          ),
        );
      }
    }
  }

  Future<void> _setPaid(Map<String, dynamic> reg, bool paid, {bool undo = false}) async {
    final id = _rowId(reg);
    final previous = _clone(reg);
    if (paid) {
      final lot = reg['priceLot'] as Map?;
      final lotCents = (lot?['priceCents'] as num?) ?? 0;
      if (lotCents <= 0 && widget.eventPriceCents <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Atribua um lote com valor antes de marcar como pago.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    widget.onRowUpdated(_clone(reg)
      ..['isPaid'] = paid
      ..['status'] = paid ? 'confirmed' : 'pending');

    _beginSave(id);
    try {
      await _mutate(
        paid ? 'events:markRegistrationPaid' : 'events:markRegistrationUnpaid',
        {
          'registrationId': id,
          if (paid) 'paymentMethod': 'cash',
        },
      );
      _endSave(id);
      if (!mounted || undo) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(paid ? 'Pagamento registrado.' : 'Pagamento marcado como pendente.'),
          backgroundColor: const Color(0xFF1A1A1A),
          action: paid
              ? SnackBarAction(
                  label: 'Desfazer',
                  textColor: widget.primary,
                  onPressed: () {
                    final current = _findRow(id);
                    if (current != null) {
                      _setPaid(current, false, undo: true);
                    }
                  },
                )
              : null,
        ),
      );
    } catch (e) {
      widget.onRowUpdated(previous);
      _failSave(id, e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red.shade900,
          ),
        );
      }
    }
  }

  void _showMissing(Map<String, dynamic> reg, List<String> missing) {
    final name = (reg['student'] as Map?)?['name']?.toString() ?? 'Atleta';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Cadastro incompleto',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$name está com as seguintes informações pendentes:',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            ...missing.map(
              (field) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $field', style: const TextStyle(color: Colors.white, fontSize: 13)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.onEdit(reg);
            },
            child: Text('Editar foto', style: TextStyle(color: widget.primary, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _saveIcon(String id) {
    final status = _status[id] ?? _SaveStatus.idle;
    switch (status) {
      case _SaveStatus.saving:
        return SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(widget.primary),
          ),
        );
      case _SaveStatus.saved:
        return const Icon(Icons.check, size: 16, color: Color(0xFF66BB6A));
      case _SaveStatus.error:
        return Tooltip(
          message: _errors[id] ?? 'Erro ao salvar',
          child: const Icon(Icons.error_outline, size: 16, color: Colors.redAccent),
        );
      case _SaveStatus.idle:
        return const SizedBox(width: 16);
    }
  }

  @override
  Widget build(BuildContext context) {
    final headingStyle = TextStyle(
      color: widget.primary,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );

    return Scrollbar(
      thumbVisibility: true,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: MediaQuery.sizeOf(context).width - 24,
            ),
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(const Color(0xFF141414)),
              dataRowMinHeight: 48,
              dataRowMaxHeight: 56,
              headingRowHeight: 42,
              columnSpacing: 10,
              horizontalMargin: 8,
              headingTextStyle: headingStyle,
              dataTextStyle: const TextStyle(color: Colors.white, fontSize: 12),
              dividerThickness: 0.4,
              columns: const [
                DataColumn(label: SizedBox(width: 18)),
                DataColumn(label: Text('NOME')),
                DataColumn(label: Text('E-MAIL')),
                DataColumn(label: Text('TELEFONE')),
                DataColumn(label: Text('WHATSAPP')),
                DataColumn(label: Text('NASCIMENTO')),
                DataColumn(label: Text('ACADEMIA')),
                DataColumn(label: Text('FAIXA')),
                DataColumn(label: Text('PESO')),
                DataColumn(label: Text('MODALIDADE')),
                DataColumn(label: Text('LOTE')),
                DataColumn(label: Text('STATUS')),
                DataColumn(label: Text('PAGAMENTO')),
                DataColumn(label: Text('OBS')),
                DataColumn(label: Text('FOTO')),
                DataColumn(label: Text('')),
              ],
              rows: [
                for (final raw in widget.registrations)
                  _buildRow(_row(raw)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  DataRow _buildRow(Map<String, dynamic> reg) {
    final id = _rowId(reg);
    final student = (reg['student'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{};
    final missing = getRegistrationMissingFields(reg, eventType: widget.eventType);
    final incomplete = missing.isNotEmpty;
    final isPaid = reg['isPaid'] == true;
    final status = (reg['status'] as String?) ?? 'pending';
    final lotId = (reg['priceLotId'] ?? (reg['priceLot'] as Map?)?['_id'])?.toString();
    final lotIds = widget.priceLots
        .whereType<Map>()
        .map((lot) => lot['_id']?.toString() ?? '')
        .where((item) => item.isNotEmpty)
        .toList();
    if (lotId != null && lotId.isNotEmpty && !lotIds.contains(lotId)) {
      lotIds.add(lotId);
    }
    final avatarUrl = student['avatarUrl']?.toString() ?? '';
    final hasPhoto = avatarUrl.trim().isNotEmpty;

    return DataRow(
      key: ValueKey(id),
      color: WidgetStateProperty.all(
        incomplete ? const Color(0x14FF9800) : const Color(0x08FFFFFF),
      ),
      cells: [
        DataCell(Center(child: _saveIcon(id))),
        DataCell(_textCell(
          key: ValueKey('$id-name'),
          value: student['name']?.toString() ?? '',
          width: 160,
          onCommit: (value) => _patchStudent(reg, 'name', value),
        )),
        DataCell(_textCell(
          key: ValueKey('$id-email'),
          value: student['email']?.toString() ?? '',
          width: 190,
          keyboardType: TextInputType.emailAddress,
          onCommit: (value) => _patchStudent(reg, 'email', value),
        )),
        DataCell(_textCell(
          key: ValueKey('$id-phone'),
          value: student['phone']?.toString() ?? '',
          width: 120,
          keyboardType: TextInputType.phone,
          onCommit: (value) => _patchStudent(reg, 'phone', value),
        )),
        DataCell(_textCell(
          key: ValueKey('$id-whatsapp'),
          value: student['whatsapp']?.toString() ?? '',
          width: 120,
          keyboardType: TextInputType.phone,
          onCommit: (value) => _patchStudent(reg, 'whatsapp', value),
        )),
        DataCell(_textCell(
          key: ValueKey('$id-birth'),
          value: _formatBirthDate(student['birthDate']?.toString()),
          width: 110,
          hint: 'DD/MM/AAAA',
          keyboardType: TextInputType.datetime,
          onCommit: (value) => _patchStudent(reg, 'birthDate', _birthDateForApi(value)),
        )),
        DataCell(_textCell(
          key: ValueKey('$id-academy'),
          value: reg['academy']?.toString() ?? '',
          width: 140,
          onCommit: (value) => _patchFields(reg, {'academy': value}, (row) {
            row['academy'] = value;
            return row;
          }),
        )),
        DataCell(_dropdownCell(
          value: (reg['belt'] as String?) ?? '',
          options: eventRegistrationSelectOptions(
            eventRegistrationBelts,
            reg['belt']?.toString(),
          ),
          width: 120,
          onChanged: (value) => _patchFields(reg, {'belt': value}, (row) {
            row['belt'] = value;
            return row;
          }),
        )),
        DataCell(_textCell(
          key: ValueKey('$id-weight'),
          value: reg['weight']?.toString() ?? '',
          width: 72,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          onCommit: (value) => _patchFields(reg, {'weight': value}, (row) {
            row['weight'] = value;
            return row;
          }),
        )),
        DataCell(_dropdownCell(
          value: (reg['modality'] as String?) ?? '',
          options: eventRegistrationSelectOptions(
            eventRegistrationModalities,
            reg['modality']?.toString(),
          ),
          width: 130,
          onChanged: (value) => _patchFields(reg, {'modality': value}, (row) {
            row['modality'] = value;
            return row;
          }),
        )),
        DataCell(_dropdownCell(
          value: lotId ?? '',
          options: ['', ...lotIds],
          width: 170,
          labelBuilder: (value) {
            if (value.isEmpty) return 'Sem lote';
            final lot = widget.priceLots.cast<dynamic>().firstWhere(
              (item) => item is Map && item['_id']?.toString() == value,
              orElse: () => {'name': 'Lote'},
            );
            return _lotLabel(lot);
          },
          onChanged: (value) => _assignLot(reg, value.isEmpty ? null : value),
        )),
        DataCell(_dropdownCell(
          value: _registrationStatuses.contains(status) ? status : 'pending',
          options: _registrationStatuses,
          width: 140,
          allowEmpty: false,
          labelBuilder: formatRegistrationStatusLabel,
          onChanged: (value) => _patchFields(reg, {'status': value}, (row) {
            row['status'] = value;
            if (value == 'paid') row['isPaid'] = true;
            return row;
          }),
        )),
        DataCell(_dropdownCell(
          value: isPaid ? 'paid' : 'pending',
          options: const ['paid', 'pending'],
          width: 120,
          allowEmpty: false,
          labelBuilder: (value) => value == 'paid' ? 'Pago' : 'Pendente',
          colorBuilder: (value) =>
              value == 'paid' ? const Color(0xFF66BB6A) : Colors.orangeAccent,
          onChanged: (value) => _setPaid(reg, value == 'paid'),
        )),
        DataCell(_textCell(
          key: ValueKey('$id-notes'),
          value: reg['notes']?.toString() ?? '',
          width: 160,
          onCommit: (value) => _patchFields(reg, {'notes': value}, (row) {
            row['notes'] = value;
            return row;
          }),
        )),
        DataCell(
          InkWell(
            onTap: incomplete ? () => _showMissing(reg, missing) : () => widget.onEdit(reg),
            child: Icon(
              hasPhoto ? Icons.check_circle_outline : Icons.warning_amber_rounded,
              size: 18,
              color: hasPhoto ? const Color(0xFF66BB6A) : Colors.orangeAccent,
            ),
          ),
        ),
        DataCell(
          PopupMenuButton<String>(
            color: const Color(0xFF1E1E1E),
            icon: const Icon(Icons.more_vert, color: Colors.white54, size: 18),
            onSelected: (value) {
              if (value == 'edit') widget.onEdit(reg);
              if (value == 'missing') _showMissing(reg, missing);
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Text('Editar inscrição', style: TextStyle(color: Colors.white70, fontSize: 13)),
              ),
              if (incomplete)
                const PopupMenuItem(
                  value: 'missing',
                  child: Text('Ver pendências', style: TextStyle(color: Colors.orangeAccent, fontSize: 13)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _textCell({
    required Key key,
    required String value,
    required double width,
    required Future<void> Function(String value) onCommit,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? hint,
  }) {
    return _InlineTextCell(
      key: key,
      value: value,
      width: width,
      enabled: widget.canWrite,
      hint: hint,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onCommit: onCommit,
    );
  }

  Widget _dropdownCell({
    required String value,
    required List<String> options,
    required double width,
    required Future<void> Function(String value) onChanged,
    String Function(String value)? labelBuilder,
    Color Function(String value)? colorBuilder,
    bool allowEmpty = true,
  }) {
    return _InlineDropdownCell(
      value: value,
      options: options,
      width: width,
      enabled: widget.canWrite,
      allowEmpty: allowEmpty,
      primary: widget.primary,
      labelBuilder: labelBuilder,
      colorBuilder: colorBuilder,
      onChanged: onChanged,
    );
  }
}

enum _SaveStatus { idle, saving, saved, error }

String _formatBirthDate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final value = raw.trim();
  if (value.length >= 10 && value[4] == '-' && value[7] == '-') {
    return '${value.substring(8, 10)}/${value.substring(5, 7)}/${value.substring(0, 4)}';
  }
  return value;
}

String _birthDateForApi(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return '';
  final br = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(text);
  if (br != null) {
    final day = br.group(1)!.padLeft(2, '0');
    final month = br.group(2)!.padLeft(2, '0');
    return '${br.group(3)}-$month-$day';
  }
  return text;
}

class _InlineTextCell extends StatefulWidget {
  final String value;
  final double width;
  final bool enabled;
  final String? hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Future<void> Function(String value) onCommit;

  const _InlineTextCell({
    super.key,
    required this.value,
    required this.width,
    required this.enabled,
    required this.onCommit,
    this.hint,
    this.keyboardType,
    this.inputFormatters,
  });

  @override
  State<_InlineTextCell> createState() => _InlineTextCellState();
}

class _InlineTextCellState extends State<_InlineTextCell> {
  late final TextEditingController _controller;
  Timer? _debounce;
  String _committed = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _committed = widget.value;
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _InlineTextCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && widget.value != _controller.text) {
      _controller.text = widget.value;
      _committed = widget.value;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _scheduleCommit() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _commit);
  }

  Future<void> _commit() async {
    final next = _controller.text.trim();
    if (next == _committed || _saving) return;
    setState(() => _saving = true);
    final previous = _committed;
    try {
      await widget.onCommit(next);
      _committed = next;
    } catch (_) {
      _controller.text = previous;
    } finally {
      if (mounted) setState(() => _saving = false);
      if (_controller.text.trim() != _committed) {
        _scheduleCommit();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return SizedBox(
        width: widget.width,
        child: Text(
          widget.value.isEmpty ? '—' : widget.value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      );
    }

    return SizedBox(
      width: widget.width,
      child: TextField(
        controller: _controller,
        keyboardType: widget.keyboardType,
        inputFormatters: widget.inputFormatters,
        style: const TextStyle(color: Colors.white, fontSize: 12),
        cursorColor: Colors.white70,
        decoration: InputDecoration(
          isDense: true,
          hintText: widget.hint,
          hintStyle: const TextStyle(color: Colors.white24, fontSize: 11),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.04),
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
          ),
        ),
        onChanged: (_) => _scheduleCommit(),
        onEditingComplete: _commit,
        onSubmitted: (_) => _commit(),
      ),
    );
  }
}

class _InlineDropdownCell extends StatelessWidget {
  final String value;
  final List<String> options;
  final double width;
  final bool enabled;
  final bool allowEmpty;
  final Color primary;
  final String Function(String value)? labelBuilder;
  final Color Function(String value)? colorBuilder;
  final Future<void> Function(String value) onChanged;

  const _InlineDropdownCell({
    required this.value,
    required this.options,
    required this.width,
    required this.enabled,
    required this.allowEmpty,
    required this.primary,
    required this.onChanged,
    this.labelBuilder,
    this.colorBuilder,
  });

  @override
  Widget build(BuildContext context) {
    const clearValue = '__clear__';
    final items = [
      for (final option in options)
        if (option.isNotEmpty) option,
    ];
    if (!allowEmpty && items.isEmpty) {
      return SizedBox(width: width, child: const Text('—', style: TextStyle(color: Colors.white38)));
    }
    final selected = items.contains(value) ? value : (allowEmpty ? clearValue : items.first);
    final color = colorBuilder?.call(value) ?? Colors.white;

    return SizedBox(
      width: width,
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selected,
          isDense: true,
          isExpanded: true,
          dropdownColor: const Color(0xFF1E1E1E),
          iconEnabledColor: primary,
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
          items: [
            if (allowEmpty)
              DropdownMenuItem(
                value: clearValue,
                child: Text(
                  labelBuilder?.call('') ?? '—',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ),
            for (final option in items)
              DropdownMenuItem(
                value: option,
                child: Text(
                  labelBuilder?.call(option) ?? option,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colorBuilder?.call(option) ?? Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
          onChanged: enabled
              ? (next) {
                  if (next == null || next == selected) return;
                  onChanged(next == clearValue ? '' : next);
                }
              : null,
        ),
      ),
    );
  }
}
