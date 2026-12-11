import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import 'aln_page_widgets.dart';

/// Central de Telemetria & Rastreadores do Sentinela GPS dentro do Triforce Operação.
class TriforceSentinelaTrackersScreen extends ConsumerStatefulWidget {
  const TriforceSentinelaTrackersScreen({super.key});

  @override
  ConsumerState<TriforceSentinelaTrackersScreen> createState() =>
      _TriforceSentinelaTrackersScreenState();
}

class _TriforceSentinelaTrackersScreenState
    extends ConsumerState<TriforceSentinelaTrackersScreen> {
  static const _cyan = Color(0xFF00E5FF);
  static const _green = Color(0xFF00E676);
  static const _amber = Color(0xFFF59E0B);
  static const _purple = Color(0xFF8B5CF6);

  bool _isLoading = true;
  bool _isRefreshing = false;
  List<Map<String, dynamic>> _trackers = [];
  List<Map<String, dynamic>> _vehicles = [];
  final _searchCtrl = TextEditingController();
  String _filter = 'todos'; // 'todos' | 'online' | 'estoque' | 'descanso' | 'problema'
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 10),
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

  Future<void> _loadData({bool silent = false}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (!silent) setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      final res = await Future.wait([
        convex.query('gt_trackers:list', {}).catchError((_) => const []),
        convex.query('gt_vehicles:list', {}).catchError((_) => const []),
      ]);

      final trackers = <Map<String, dynamic>>[];
      if (res[0] is List) {
        for (final t in res[0] as List) {
          if (t is Map) trackers.add(Map<String, dynamic>.from(t));
        }
      }
      final vehicles = <Map<String, dynamic>>[];
      if (res[1] is List) {
        for (final v in res[1] as List) {
          if (v is Map) vehicles.add(Map<String, dynamic>.from(v));
        }
      }

      if (!mounted) return;
      setState(() {
        _trackers = trackers;
        _vehicles = vehicles;
      });
    } finally {
      _isRefreshing = false;
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  String _classify(Map<String, dynamic> t) {
    final vId = (t['vehicleId'] ?? t['vehicle_id'])?.toString();
    final lifecycle = '${t['lifecycleStatus'] ?? t['lifecycle_status'] ?? ''}'.toLowerCase();
    final status = '${t['status'] ?? 'offline'}'.toLowerCase();
    if (vId == null || vId.isEmpty || lifecycle == 'estoque') return 'estoque';
    if (status == 'online' || status == 'moving' || status == 'stopped') return 'online';
    if (status == 'sleeping' || status == 'idle') return 'descanso';
    return 'problema';
  }

  Map<String, dynamic>? _findVehicle(Map<String, dynamic> t) {
    final vId = (t['vehicleId'] ?? t['vehicle_id'])?.toString();
    if (vId == null || vId.isEmpty) return null;
    for (final v in _vehicles) {
      if ((v['_id'] ?? v['id'])?.toString() == vId) return v;
    }
    return null;
  }

  String _fmtDate(dynamic raw) {
    if (raw == null) return '-';
    DateTime? d;
    if (raw is num) {
      final n = raw.toInt();
      if (n > 0) d = DateTime.fromMillisecondsSinceEpoch(n < 1000000000000 ? n * 1000 : n);
    } else {
      final s = '$raw'.trim();
      final asNum = num.tryParse(s);
      if (asNum != null) {
        final n = asNum.toInt();
        if (n > 0) d = DateTime.fromMillisecondsSinceEpoch(n < 1000000000000 ? n * 1000 : n);
      } else {
        d = DateTime.tryParse(s);
      }
    }
    if (d == null) return '-';
    final hh = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} $hh:$min';
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copiado!'), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _novoRastreador() async {
    final imeiCtrl = TextEditingController();
    final modelCtrl = TextEditingController(text: 'J16');
    final simCtrl = TextEditingController();
    final opCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: const Text('Novo Rastreador', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: imeiCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'IMEI *', labelStyle: TextStyle(color: Colors.white60)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: modelCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Modelo / Protocolo (ex: J16, GT06)', labelStyle: TextStyle(color: Colors.white60)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: simCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Número do Chip / SIM', labelStyle: TextStyle(color: Colors.white60)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: opCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Operadora (ex: Vivo, Claro, M2M)', labelStyle: TextStyle(color: Colors.white60)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _cyan, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cadastrar'),
          ),
        ],
      ),
    );
    if (ok != true || imeiCtrl.text.trim().isEmpty) return;

    await ref.read(convexClientProvider).mutation('gt_trackers:create', {
      'imei': imeiCtrl.text.trim(),
      'model': modelCtrl.text.trim().isEmpty ? 'J16' : modelCtrl.text.trim(),
      'simCard': simCtrl.text.trim(),
      'simOperator': opCtrl.text.trim(),
    });
    await _loadData();
  }

  Future<void> _vincularVeiculo(Map<String, dynamic> tracker) async {
    final tId = (tracker['_id'] ?? tracker['id'])?.toString() ?? '';
    if (tId.isEmpty) return;
    String? selectedVehicleId = (tracker['vehicleId'] ?? tracker['vehicle_id'])?.toString();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: const Color(0xFF14161D),
          title: Text('Vincular IMEI ${tracker['imei']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 380,
            child: DropdownButtonFormField<String>(
              initialValue: _vehicles.any((v) => (v['_id'] ?? v['id'])?.toString() == selectedVehicleId)
                  ? selectedVehicleId
                  : '',
              dropdownColor: const Color(0xFF1A1D26),
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Veículo', labelStyle: TextStyle(color: Colors.white60)),
              items: [
                const DropdownMenuItem(value: '', child: Text('Sem vínculo (Estoque)')),
                for (final v in _vehicles)
                  DropdownMenuItem(
                    value: (v['_id'] ?? v['id'])?.toString() ?? '',
                    child: Text('${v['plate'] ?? 'Sem placa'} — ${v['model'] ?? ''}', overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setDlg(() => selectedVehicleId = v),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _cyan, foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar vínculo'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    final convex = ref.read(convexClientProvider);
    if (selectedVehicleId == null || selectedVehicleId!.isEmpty) {
      await convex.mutation('gt_trackers:unlinkVehicle', {'id': tId});
    } else {
      await convex.mutation('gt_trackers:linkVehicle', {'id': tId, 'vehicleId': selectedVehicleId});
    }
    await _loadData();
  }

  Future<void> _excluirRastreador(Map<String, dynamic> tracker) async {
    final tId = (tracker['_id'] ?? tracker['id'])?.toString() ?? '';
    if (tId.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: const Text('Excluir rastreador', style: TextStyle(color: Colors.white)),
        content: Text('Remover IMEI ${tracker['imei']}?', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(convexClientProvider).mutation('gt_trackers:remove', {'id': tId});
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final onlineCount = _trackers.where((t) => _classify(t) == 'online').length;
    final estoqueCount = _trackers.where((t) => _classify(t) == 'estoque').length;
    final descansoCount = _trackers.where((t) => _classify(t) == 'descanso').length;
    final problemaCount = _trackers.where((t) => _classify(t) == 'problema').length;

    final filtered = _trackers.where((t) {
      final cls = _classify(t);
      if (_filter != 'todos' && cls != _filter) return false;
      if (q.isEmpty) return true;
      final v = _findVehicle(t);
      final hay = [
        t['imei'],
        t['model'],
        t['simCard'] ?? t['sim_card'],
        t['simOperator'] ?? t['sim_operator'],
        v?['plate'],
        v?['model'],
      ].map((e) => '${e ?? ''}'.toLowerCase()).join(' ');
      return hay.contains(q);
    }).toList();

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      appBar: AppBar(
        backgroundColor: const Color(0xFF14161D),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _cyan.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _cyan.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.sensors_rounded, color: _cyan, size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sentinela GPS • Central de Telemetria', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                  Text('Monitoramento ao vivo de rastreadores, chips M2M e vínculos', style: TextStyle(fontSize: 11, color: Colors.white54)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 14),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: _green.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 7, color: _green),
                SizedBox(width: 5),
                Text('Ao vivo', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _green)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _cyan, foregroundColor: Colors.black),
            onPressed: _novoRastreador,
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('Novo Rastreador', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          ),
          IconButton(icon: const Icon(Icons.refresh, color: _cyan), onPressed: _loadData),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _cyan))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                LayoutBuilder(
                  builder: (context, c) {
                    final cards = [
                      _kpi('Total', '${_trackers.length}', 'Dispositivos', _purple, Icons.memory_rounded),
                      _kpi('Na Rua / Online', '$onlineCount', 'Transmitindo', _green, Icons.wifi_tethering_rounded),
                      _kpi('Em Estoque', '$estoqueCount', 'Prontos p/ uso', _cyan, Icons.inventory_2_rounded),
                      _kpi('Em Descanso', '$descansoCount', 'Modo sleep', _amber, Icons.nights_stay_rounded),
                      _kpi('Sem Sinal / Alerta', '$problemaCount', 'Verificar chip/energia', Colors.redAccent, Icons.warning_amber_rounded),
                    ];
                    if (c.maxWidth >= 760) {
                      return Row(
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(child: cards[i]),
                          ],
                        ],
                      );
                    }
                    final half = (c.maxWidth - 10) / 2;
                    return Wrap(spacing: 10, runSpacing: 10, children: [for (final k in cards) SizedBox(width: half, child: k)]);
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Buscar por IMEI, placa, modelo, chip SIM ou operadora...',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: _cyan),
                    filled: true,
                    fillColor: const Color(0xFF14161D),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08))),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip('todos', 'Todos (${_trackers.length})', _purple),
                    _chip('online', '🟢 Na Rua ($onlineCount)', _green),
                    _chip('estoque', '📦 Estoque ($estoqueCount)', _cyan),
                    _chip('descanso', '🌙 Descanso ($descansoCount)', _amber),
                    _chip('problema', '⚠️ Problema ($problemaCount)', Colors.redAccent),
                  ],
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth >= 980 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
                    const gap = 12.0;
                    final cardW = (c.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final t in filtered)
                          SizedBox(width: cardW, child: _buildTrackerCard(t)),
                      ],
                    );
                  },
                ),
              ],
            ),
    );
  }

  Widget _kpi(String label, String val, String sub, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF14161D),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 5),
          Text(val, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
          Text(sub, style: const TextStyle(fontSize: 10, color: Colors.white38), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _chip(String id, String label, Color color) {
    final active = _filter == id;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: active ? color : Colors.white70)),
      selected: active,
      backgroundColor: const Color(0xFF14161D),
      selectedColor: color.withValues(alpha: 0.18),
      side: BorderSide(color: active ? color : Colors.white.withValues(alpha: 0.1)),
      onSelected: (_) => setState(() => _filter = id),
    );
  }

  Widget _buildTrackerCard(Map<String, dynamic> t) {
    final cls = _classify(t);
    final color = switch (cls) {
      'online' => _green,
      'estoque' => _cyan,
      'descanso' => _amber,
      _ => Colors.redAccent,
    };
    final statusLabel = switch (cls) {
      'online' => 'ONLINE',
      'estoque' => 'ESTOQUE',
      'descanso' => 'DESCANSO',
      _ => 'SEM SINAL',
    };
    final imei = '${t['imei'] ?? '-'}';
    final model = '${t['model'] ?? 'GT06/J16'}';
    final sim = '${t['simCard'] ?? t['sim_card'] ?? ''}';
    final op = '${t['simOperator'] ?? t['sim_operator'] ?? ''}';
    final vehicle = _findVehicle(t);
    final plate = '${vehicle?['plate'] ?? ''}';
    final vModel = '${vehicle?['model'] ?? ''}';
    final lastPing = _fmtDate(t['lastHeartbeat'] ?? t['last_heartbeat'] ?? t['updatedAt'] ?? t['updated_at']);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF14161D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.router_rounded, size: 17, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => _copy(imei, 'IMEI'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('IMEI $imei', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Colors.white), overflow: TextOverflow.ellipsis),
                      Text('$model  •  Último sinal: $lastPing', style: const TextStyle(fontSize: 10.5, color: Colors.white54)),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(6)),
                child: Text(statusLabel, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: color)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFF0E1016), borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plate.isNotEmpty ? '🚗 $plate ${vModel.isNotEmpty ? '— $vModel' : ''}' : '📦 Sem veículo vinculado',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: plate.isNotEmpty ? Colors.white : Colors.white54),
                  overflow: TextOverflow.ellipsis,
                ),
                if (sim.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('📶 SIM: $sim ${op.isNotEmpty ? '($op)' : ''}', style: const TextStyle(fontSize: 11, color: Colors.white60), overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: _cyan, padding: const EdgeInsets.symmetric(horizontal: 8)),
                onPressed: () => _vincularVeiculo(t),
                icon: const Icon(Icons.link_rounded, size: 15),
                label: Text(plate.isNotEmpty ? 'Trocar veículo' : 'Vincular', style: const TextStyle(fontSize: 11.5)),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Copiar IMEI',
                icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white54),
                onPressed: () => _copy(imei, 'IMEI'),
              ),
              IconButton(
                tooltip: 'Excluir rastreador',
                icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                onPressed: () => _excluirRastreador(t),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
