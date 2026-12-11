import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

/// Tela de Gestão de Chips & Linhas dentro da seção OPERAÇÃO do Triforce.
class TriforceChipsScreen extends ConsumerStatefulWidget {
  const TriforceChipsScreen({super.key});

  @override
  ConsumerState<TriforceChipsScreen> createState() =>
      _TriforceChipsScreenState();
}

class _TriforceChipsScreenState extends ConsumerState<TriforceChipsScreen> {
  static const _cyan = Color(0xFF00E5FF);
  static const _green = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);
  static const _purple = Color(0xFFA855F7);
  static const _red = Color(0xFFEF4444);
  static const _blue = Color(0xFF3B82F6);
  static const _card = Color(0xFF101218);

  static const _operadoras = [
    'Vivo',
    'Claro',
    'TIM',
    'Oi',
    'Correios',
    'M2M',
    'Outra',
  ];

  static const _statusList = [
    ('ativo', 'Ativo', _green),
    ('aquecendo', 'Aquecendo', _amber),
    ('pausado', 'Pausado', _blue),
    ('estoque', 'Estoque', _purple),
    ('banido', 'Banido', _red),
    ('cancelado', 'Cancelado', Colors.white54),
  ];

  static const _usoList = [
    ('whatsapp', 'WhatsApp'),
    ('disparo', 'Disparo'),
    ('suporte', 'Suporte'),
    ('rastreador', 'Rastreador M2M'),
    ('cadastro', 'Cadastro / 2FA'),
    ('pessoal', 'Pessoal'),
    ('outro', 'Outro'),
  ];

  bool _isLoading = true;
  bool _isRefreshing = false;
  List<Map<String, dynamic>> _chips = [];
  final _searchCtrl = TextEditingController();
  String _statusFilter = 'todos';
  String _operadoraFilter = 'todas';
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _loadData(silent: true),
    );
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  double _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) {
      return double.tryParse(
              v.trim().replaceAll('R\$', '').replaceAll(',', '.')) ??
          0.0;
    }
    return 0.0;
  }

  String _fmtBrl(num v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  Future<void> _loadData({bool silent = false}) async {
    if (!silent && mounted) setState(() => _isRefreshing = true);
    try {
      final res =
          await ref.read(convexClientProvider).query('fga_chips:list', {});
      final list = res is List
          ? res
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];
      if (mounted) {
        setState(() {
          _chips = list;
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    } catch (e) {
      debugPrint('[TriforceChips] Erro ao listar chips: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  Color _operadoraColor(String op) {
    switch (op.toLowerCase()) {
      case 'vivo':
        return _purple;
      case 'claro':
        return _red;
      case 'tim':
        return _blue;
      case 'oi':
        return _amber;
      case 'm2m':
        return _cyan;
      default:
        return _green;
    }
  }

  (String label, Color color) _statusMeta(String status) {
    for (final s in _statusList) {
      if (s.$1 == status) return (s.$2, s.$3);
    }
    return ('Ativo', _green);
  }

  String _usoLabel(String uso) {
    for (final u in _usoList) {
      if (u.$1 == uso) return u.$2;
    }
    return uso;
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _chips.where((c) {
      final st = (c['status'] ?? 'ativo').toString().toLowerCase();
      final op = (c['operadora'] ?? '').toString().toLowerCase();
      if (_statusFilter != 'todos' && st != _statusFilter) return false;
      if (_operadoraFilter != 'todas' && op != _operadoraFilter.toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      final hay = [
        c['numero'],
        c['apelido'],
        c['operadora'],
        c['iccid'],
        c['dispositivo'],
        c['titular'],
        c['plano'],
        c['uso'],
        c['observacoes'],
      ].map((e) => '${e ?? ''}'.toLowerCase()).join(' ');
      return hay.contains(q);
    }).toList();
  }

  Future<void> _copy(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado: $text'),
        backgroundColor: _green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _quickStatusChange(
      Map<String, dynamic> chip, String newStatus) async {
    final id = chip['_id'] ?? chip['id'];
    if (id == null) return;
    try {
      await ref.read(convexClientProvider).mutation('fga_chips:update', {
        'chipId': id,
        'numero': chip['numero'] ?? '',
        'apelido': chip['apelido'] ?? '',
        'operadora': chip['operadora'] ?? 'Vivo',
        'status': newStatus,
        'uso': chip['uso'] ?? 'whatsapp',
        'iccid': chip['iccid'] ?? '',
        'dispositivo': chip['dispositivo'] ?? '',
        'titular': chip['titular'] ?? '',
        'plano': chip['plano'] ?? '',
        'valorRecarga': _asDouble(chip['valorRecarga'] ?? chip['valor_recarga']),
        'ultimaRecarga': chip['ultimaRecarga'] ?? chip['ultima_recarga'] ?? '',
        'proximaRecarga':
            chip['proximaRecarga'] ?? chip['proxima_recarga'] ?? '',
        'observacoes': chip['observacoes'] ?? '',
      });
      await _loadData(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao atualizar status: $e'),
          backgroundColor: _red,
        ),
      );
    }
  }

  Future<void> _deleteChip(Map<String, dynamic> chip) async {
    final id = chip['_id'] ?? chip['id'];
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        title: Text('Excluir chip?', style: alnText(16, weight: FontWeight.w800)),
        content: Text(
          'Remover "${chip['numero']}" (${chip['apelido'] ?? chip['operadora']})?',
          style: alnText(13, color: kAlnTextSec),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(convexClientProvider)
          .mutation('fga_chips:delete', {'chipId': id});
      await _loadData(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: _red),
      );
    }
  }

  Future<void> _openChipDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final numeroCtrl =
        TextEditingController(text: existing?['numero']?.toString() ?? '');
    final apelidoCtrl =
        TextEditingController(text: existing?['apelido']?.toString() ?? '');
    final iccidCtrl =
        TextEditingController(text: existing?['iccid']?.toString() ?? '');
    final dispCtrl =
        TextEditingController(text: existing?['dispositivo']?.toString() ?? '');
    final titularCtrl =
        TextEditingController(text: existing?['titular']?.toString() ?? '');
    final planoCtrl =
        TextEditingController(text: existing?['plano']?.toString() ?? '');
    final recargaVal =
        _asDouble(existing?['valorRecarga'] ?? existing?['valor_recarga']);
    final valorCtrl = TextEditingController(
        text: recargaVal > 0
            ? recargaVal.toStringAsFixed(2).replaceAll('.', ',')
            : '');
    final ultRecCtrl = TextEditingController(
        text: (existing?['ultimaRecarga'] ?? existing?['ultima_recarga'] ?? '')
            .toString());
    final proxRecCtrl = TextEditingController(
        text:
            (existing?['proximaRecarga'] ?? existing?['proxima_recarga'] ?? '')
                .toString());
    final obsCtrl =
        TextEditingController(text: existing?['observacoes']?.toString() ?? '');

    var operadora = existing?['operadora']?.toString() ?? 'Vivo';
    if (!_operadoras.contains(operadora)) operadora = 'Outra';
    var status = existing?['status']?.toString() ?? 'ativo';
    var uso = existing?['uso']?.toString() ?? 'whatsapp';
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => Dialog(
          backgroundColor: _card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: _cyan.withValues(alpha: 0.35)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _cyan.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.sim_card_rounded,
                            color: _cyan, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isEdit ? 'Editar Chip / Linha' : 'Novo Chip / Linha',
                          style: alnText(17, weight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.white54),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: _dlgField(
                                  numeroCtrl,
                                  'Número (DDD + Número) *',
                                  Icons.phone_android_rounded,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: _dlgField(
                                  apelidoCtrl,
                                  'Apelido / Etiqueta',
                                  Icons.label_outline_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _dlgDropdown<String>(
                                  label: 'Operadora',
                                  value: operadora,
                                  items: _operadoras
                                      .map((o) => DropdownMenuItem(
                                          value: o, child: Text(o)))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setDlgState(() => operadora = v);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _dlgDropdown<String>(
                                  label: 'Status',
                                  value: _statusList.any((s) => s.$1 == status)
                                      ? status
                                      : 'ativo',
                                  items: _statusList
                                      .map((s) => DropdownMenuItem(
                                          value: s.$1, child: Text(s.$2)))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setDlgState(() => status = v);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _dlgDropdown<String>(
                                  label: 'Finalidade / Uso',
                                  value: _usoList.any((u) => u.$1 == uso)
                                      ? uso
                                      : 'whatsapp',
                                  items: _usoList
                                      .map((u) => DropdownMenuItem(
                                          value: u.$1, child: Text(u.$2)))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setDlgState(() => uso = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _dlgField(
                                  dispCtrl,
                                  'Dispositivo / Aparelho / Rastreador',
                                  Icons.devices_rounded,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _dlgField(
                                  iccidCtrl,
                                  'ICCID (Código do Chip)',
                                  Icons.qr_code_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _dlgField(
                                  titularCtrl,
                                  'Titular / CPF cadastrado',
                                  Icons.person_outline_rounded,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _dlgField(
                                  planoCtrl,
                                  'Plano (Pré-pago, Controle, M2M...)',
                                  Icons.receipt_long_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _dlgField(
                                  valorCtrl,
                                  'Valor Recarga / Mensal (R\$)',
                                  Icons.attach_money_rounded,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _dlgField(
                                  ultRecCtrl,
                                  'Última Recarga (DD/MM/AAAA)',
                                  Icons.history_rounded,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _dlgField(
                                  proxRecCtrl,
                                  'Próxima Recarga (DD/MM/AAAA)',
                                  Icons.event_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _dlgField(
                            obsCtrl,
                            'Observações (PIN, PUK, conta WhatsApp, notas...)',
                            Icons.notes_rounded,
                            maxLines: 3,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _cyan),
                        onPressed: saving
                            ? null
                            : () async {
                                if (numeroCtrl.text.trim().isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Informe o número do chip'),
                                      backgroundColor: _red,
                                    ),
                                  );
                                  return;
                                }
                                setDlgState(() => saving = true);
                                try {
                                  final args = <String, dynamic>{
                                    'numero': numeroCtrl.text.trim(),
                                    'apelido': apelidoCtrl.text.trim(),
                                    'operadora': operadora,
                                    'status': status,
                                    'uso': uso,
                                    'iccid': iccidCtrl.text.trim(),
                                    'dispositivo': dispCtrl.text.trim(),
                                    'titular': titularCtrl.text.trim(),
                                    'plano': planoCtrl.text.trim(),
                                    'valorRecarga': _asDouble(valorCtrl.text),
                                    'ultimaRecarga': ultRecCtrl.text.trim(),
                                    'proximaRecarga': proxRecCtrl.text.trim(),
                                    'observacoes': obsCtrl.text.trim(),
                                  };
                                  final client = ref.read(convexClientProvider);
                                  if (isEdit) {
                                    await client.mutation('fga_chips:update', {
                                      'chipId':
                                          existing['_id'] ?? existing['id'],
                                      ...args,
                                    });
                                  } else {
                                    await client.mutation(
                                        'fga_chips:create', args);
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  await _loadData(silent: true);
                                } catch (e) {
                                  setDlgState(() => saving = false);
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Erro ao salvar chip: $e'),
                                      backgroundColor: _red,
                                    ),
                                  );
                                }
                              },
                        icon: saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.black),
                              )
                            : const Icon(Icons.save_rounded,
                                size: 17, color: Colors.black),
                        label: Text(
                          saving ? 'Salvando...' : 'Salvar Chip',
                          style: alnText(13,
                              weight: FontWeight.w800, color: Colors.black),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dlgField(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: alnText(13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: alnText(11.5, color: kAlnTextSec),
        prefixIcon: Icon(icon, size: 17, color: _cyan),
        filled: true,
        fillColor: kAlnSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: kAlnBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: kAlnBorder),
        ),
      ),
    );
  }

  Widget _dlgDropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      items: items,
      onChanged: onChanged,
      dropdownColor: _card,
      style: alnText(13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: alnText(11.5, color: kAlnTextSec),
        filled: true,
        fillColor: kAlnSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: kAlnBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: kAlnBorder),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _chips.length;
    final ativos = _chips
        .where((c) => (c['status'] ?? 'ativo').toString() == 'ativo')
        .length;
    final aquecendo = _chips
        .where((c) => (c['status'] ?? '').toString() == 'aquecendo')
        .length;
    final totalRecarga = _chips
        .where((c) =>
            !['banido', 'cancelado'].contains((c['status'] ?? '').toString()))
        .fold<double>(
            0.0,
            (sum, c) =>
                sum + _asDouble(c['valorRecarga'] ?? c['valor_recarga']));

    final filtered = _filtered;

    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      backgroundColor: kAlnBackground,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: kAlnSurface,
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _cyan.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border:
                            Border.all(color: _cyan.withValues(alpha: 0.35)),
                      ),
                      child: const Icon(Icons.sim_card_rounded,
                          color: _cyan, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Operação · Chips & Linhas',
                            style: alnText(17, weight: FontWeight.w800)),
                        Text(
                          'Gerencie números, operadoras, aquecimento, recargas e dispositivos',
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Atualizar',
                      onPressed: _isRefreshing ? null : () => _loadData(),
                      icon: _isRefreshing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: _cyan),
                            )
                          : const Icon(Icons.refresh_rounded, color: _cyan),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _cyan),
                      onPressed: () => _openChipDialog(),
                      icon: const Icon(Icons.add_rounded,
                          size: 18, color: Colors.black),
                      label: Text('Novo Chip',
                          style: alnText(13,
                              weight: FontWeight.w800, color: Colors.black)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: _cyan))
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final cols = constraints.maxWidth >= 900
                                ? 4
                                : (constraints.maxWidth >= 520 ? 2 : 1);
                            final w =
                                (constraints.maxWidth - (cols - 1) * 12) / cols;
                            return Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                _kpiCard(
                                  'Total de Chips',
                                  '$total',
                                  'Linhas cadastradas',
                                  _cyan,
                                  Icons.sim_card_rounded,
                                  w,
                                ),
                                _kpiCard(
                                  'Ativos / Online',
                                  '$ativos',
                                  'Prontos para uso',
                                  _green,
                                  Icons.check_circle_outline_rounded,
                                  w,
                                ),
                                _kpiCard(
                                  'Em Aquecimento',
                                  '$aquecendo',
                                  'Maturando WhatsApp',
                                  _amber,
                                  Icons.local_fire_department_rounded,
                                  w,
                                ),
                                _kpiCard(
                                  'Recarga Mensal',
                                  _fmtBrl(totalRecarga),
                                  'Linhas ativas/estoque',
                                  _purple,
                                  Icons.payments_outlined,
                                  w,
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _searchCtrl,
                          style: alnText(13),
                          decoration: InputDecoration(
                            hintText:
                                'Buscar por número, apelido, operadora, ICCID, aparelho ou titular...',
                            hintStyle: alnText(12.5, color: kAlnTextSec),
                            prefixIcon:
                                const Icon(Icons.search_rounded, color: _cyan),
                            filled: true,
                            fillColor: _card,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: kAlnBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: kAlnBorder),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _filterChip('Todos ($total)', 'todos', _cyan,
                                isStatus: true),
                            for (final s in _statusList)
                              _filterChip(s.$2, s.$1, s.$3, isStatus: true),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _filterChip('Todas Operadoras', 'todas', _cyan,
                                isStatus: false),
                            for (final op in _operadoras)
                              _filterChip(op, op, _operadoraColor(op),
                                  isStatus: false),
                          ],
                        ),
                        const SizedBox(height: 18),
                        if (filtered.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(36),
                            decoration: BoxDecoration(
                              color: _card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: kAlnBorder),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.sim_card_outlined,
                                    size: 40, color: Colors.white24),
                                const SizedBox(height: 10),
                                Text(
                                  _chips.isEmpty
                                      ? 'Nenhum chip cadastrado ainda.'
                                      : 'Nenhum chip encontrado para os filtros atuais.',
                                  style: alnText(13.5, color: kAlnTextSec),
                                ),
                                if (_chips.isEmpty) ...[
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                        backgroundColor: _cyan),
                                    onPressed: () => _openChipDialog(),
                                    icon: const Icon(Icons.add_rounded,
                                        size: 17, color: Colors.black),
                                    label: Text('Cadastrar Primeiro Chip',
                                        style: alnText(12.5,
                                            weight: FontWeight.w800,
                                            color: Colors.black)),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final cols = constraints.maxWidth >= 1050
                                  ? 3
                                  : (constraints.maxWidth >= 660 ? 2 : 1);
                              final w =
                                  (constraints.maxWidth - (cols - 1) * 14) /
                                      cols;
                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: [
                                  for (final chip in filtered)
                                    _buildChipCard(chip, w),
                                ],
                              );
                            },
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(String title, String value, String subtitle, Color color,
      IconData icon, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: alnText(11, color: kAlnTextSec)),
                const SizedBox(height: 2),
                Text(value,
                    style: alnText(18, weight: FontWeight.w900, color: color)),
                Text(subtitle, style: alnText(10.5, color: Colors.white38)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value, Color color,
      {required bool isStatus}) {
    final selected =
        isStatus ? _statusFilter == value : _operadoraFilter == value;
    return ChoiceChip(
      label: Text(label,
          style: alnText(11.5,
              weight: selected ? FontWeight.w800 : FontWeight.w500,
              color: selected ? color : Colors.white70)),
      selected: selected,
      selectedColor: color.withValues(alpha: 0.18),
      backgroundColor: _card,
      side: BorderSide(
          color: selected ? color.withValues(alpha: 0.65) : kAlnBorder),
      onSelected: (_) => setState(() {
        if (isStatus) {
          _statusFilter = value;
        } else {
          _operadoraFilter = value;
        }
      }),
    );
  }

  Widget _buildChipCard(Map<String, dynamic> chip, double width) {
    final numero = chip['numero']?.toString() ?? '';
    final apelido = chip['apelido']?.toString() ?? '';
    final operadora = chip['operadora']?.toString() ?? 'Vivo';
    final status = chip['status']?.toString() ?? 'ativo';
    final uso = chip['uso']?.toString() ?? 'whatsapp';
    final iccid = chip['iccid']?.toString() ?? '';
    final disp = chip['dispositivo']?.toString() ?? '';
    final titular = chip['titular']?.toString() ?? '';
    final plano = chip['plano']?.toString() ?? '';
    final valor = _asDouble(chip['valorRecarga'] ?? chip['valor_recarga']);
    final ultRec =
        (chip['ultimaRecarga'] ?? chip['ultima_recarga'] ?? '').toString();
    final proxRec =
        (chip['proximaRecarga'] ?? chip['proxima_recarga'] ?? '').toString();
    final obs = chip['observacoes']?.toString() ?? '';

    final opColor = _operadoraColor(operadora);
    final (stLabel, stColor) = _statusMeta(status);

    return Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: stColor.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: opColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: opColor.withValues(alpha: 0.45)),
                ),
                child: Text(operadora.toUpperCase(),
                    style:
                        alnText(10.5, weight: FontWeight.w800, color: opColor)),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                tooltip: 'Alterar status rapidamente',
                color: _card,
                onSelected: (v) => _quickStatusChange(chip, v),
                itemBuilder: (_) => _statusList
                    .map((s) => PopupMenuItem(
                          value: s.$1,
                          child: Row(
                            children: [
                              Icon(Icons.circle, size: 10, color: s.$3),
                              const SizedBox(width: 8),
                              Text(s.$2, style: alnText(12.5)),
                            ],
                          ),
                        ))
                    .toList(),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: stColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: stColor.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(stLabel,
                          style: alnText(10.5,
                              weight: FontWeight.w800, color: stColor)),
                      const SizedBox(width: 3),
                      Icon(Icons.arrow_drop_down_rounded,
                          size: 14, color: stColor),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Copiar número',
                visualDensity: VisualDensity.compact,
                onPressed: () => _copy(numero, 'Número'),
                icon: const Icon(Icons.copy_rounded,
                    size: 16, color: Colors.white54),
              ),
              IconButton(
                tooltip: 'Editar chip',
                visualDensity: VisualDensity.compact,
                onPressed: () => _openChipDialog(existing: chip),
                icon: const Icon(Icons.edit_rounded, size: 16, color: _cyan),
              ),
              IconButton(
                tooltip: 'Excluir chip',
                visualDensity: VisualDensity.compact,
                onPressed: () => _deleteChip(chip),
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 16, color: _red),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => _copy(numero, 'Número'),
            child: Text(numero, style: alnText(16, weight: FontWeight.w900)),
          ),
          if (apelido.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(apelido,
                style: alnText(12.5, weight: FontWeight.w600, color: _cyan)),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _metaPill(Icons.apps_rounded, _usoLabel(uso), _purple),
              if (plano.isNotEmpty)
                _metaPill(Icons.receipt_long_rounded, plano, Colors.white70),
              if (valor > 0)
                _metaPill(Icons.attach_money_rounded, _fmtBrl(valor), _green),
            ],
          ),
          if (disp.isNotEmpty ||
              titular.isNotEmpty ||
              iccid.isNotEmpty ||
              ultRec.isNotEmpty ||
              proxRec.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(color: Colors.white10, height: 1),
            const SizedBox(height: 10),
            if (disp.isNotEmpty)
              _infoLine(Icons.devices_rounded, 'Aparelho: $disp'),
            if (titular.isNotEmpty)
              _infoLine(Icons.person_outline_rounded, 'Titular: $titular'),
            if (iccid.isNotEmpty)
              _infoLine(Icons.qr_code_rounded, 'ICCID: $iccid'),
            if (ultRec.isNotEmpty || proxRec.isNotEmpty)
              _infoLine(
                Icons.event_rounded,
                'Recarga: ${ultRec.isNotEmpty ? 'Últ. $ultRec' : ''}${ultRec.isNotEmpty && proxRec.isNotEmpty ? ' · ' : ''}${proxRec.isNotEmpty ? 'Próx. $proxRec' : ''}',
              ),
          ],
          if (obs.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              obs,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: alnText(11.5, color: kAlnTextSec),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metaPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label, style: alnText(11, weight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  Widget _infoLine(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 13, color: Colors.white38),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: alnText(11.5, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }
}
