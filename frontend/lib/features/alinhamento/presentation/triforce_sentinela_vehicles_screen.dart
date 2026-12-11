import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import 'aln_page_widgets.dart';

/// Listagem geral de Veículos do Sentinela GPS dentro do FGA OS Admin.
class TriforceSentinelaVehiclesScreen extends ConsumerStatefulWidget {
  const TriforceSentinelaVehiclesScreen({super.key});

  @override
  ConsumerState<TriforceSentinelaVehiclesScreen> createState() =>
      _TriforceSentinelaVehiclesScreenState();
}

class _TriforceSentinelaVehiclesScreenState
    extends ConsumerState<TriforceSentinelaVehiclesScreen> {
  static const _cyan = Color(0xFF00E5FF);
  static const _green = Color(0xFF00E676);
  static const _amber = Color(0xFFF59E0B);
  static const _purple = Color(0xFF8B5CF6);

  bool _isLoading = true;
  bool _isRefreshing = false;
  List<Map<String, dynamic>> _vehicles = [];
  List<Map<String, dynamic>> _trackers = [];
  final _searchCtrl = TextEditingController();
  String _filter = 'todos'; // 'todos' | 'online' | 'descanso' | 'offline' | 'bloqueado' | 'sem_rastreador'
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 15),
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
        convex.query('gt_vehicles:list', {}).catchError((_) => const []),
        convex.query('gt_trackers:list', {}).catchError((_) => const []),
      ]);

      final vehicles = <Map<String, dynamic>>[];
      if (res[0] is List) {
        for (final v in res[0] as List) {
          if (v is Map) vehicles.add(Map<String, dynamic>.from(v));
        }
      }
      final trackers = <Map<String, dynamic>>[];
      if (res[1] is List) {
        for (final t in res[1] as List) {
          if (t is Map) trackers.add(Map<String, dynamic>.from(t));
        }
      }

      if (!mounted) return;
      setState(() {
        _vehicles = vehicles;
        _trackers = trackers;
      });
    } finally {
      _isRefreshing = false;
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  Map<String, dynamic>? _findTracker(Map<String, dynamic> v) {
    final vId = (v['_id'] ?? v['id'])?.toString();
    final vImei = (v['imei'] ?? '').toString();
    for (final t in _trackers) {
      final tvId = (t['vehicleId'] ?? t['vehicle_id'])?.toString();
      final tImei = (t['imei'] ?? '').toString();
      if ((vId != null && tvId == vId) || (vImei.isNotEmpty && tImei == vImei)) {
        return t;
      }
    }
    return null;
  }

  String _classify(Map<String, dynamic> v, Map<String, dynamic>? t) {
    if (v['isBlocked'] == true || v['blocked'] == true) return 'bloqueado';
    if (t == null) return 'sem_rastreador';
    final status = '${t['status'] ?? 'offline'}'.toLowerCase();
    if (status == 'online' || status == 'moving' || status == 'stopped') return 'online';
    if (status == 'sleeping' || status == 'idle') return 'descanso';
    return 'offline';
  }

  Future<void> _deleteVehicle(Map<String, dynamic> v) async {
    final vId = (v['_id'] ?? v['id'])?.toString();
    if (vId == null || vId.isEmpty) return;
    final plate = (v['plate'] ?? 'SEM PLACA').toString().toUpperCase();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: const Text('Excluir Veículo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Text(
          'Deseja excluir o veículo $plate? Se houver rastreador vinculado, ele voltará para o estoque.',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref.read(convexClientProvider).mutation('gt_vehicles:remove', {'id': vId});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Veículo $plate excluído!'), backgroundColor: _green),
      );
      _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir veículo: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    var onlineCount = 0;
    var descansoCount = 0;
    var offlineCount = 0;
    var blockedCount = 0;
    var noTrackerCount = 0;

    final enriched = <({Map<String, dynamic> vehicle, Map<String, dynamic>? tracker, String kind})>[];
    for (final v in _vehicles) {
      final t = _findTracker(v);
      final kind = _classify(v, t);
      switch (kind) {
        case 'online':
          onlineCount++;
          break;
        case 'descanso':
          descansoCount++;
          break;
        case 'bloqueado':
          blockedCount++;
          break;
        case 'sem_rastreador':
          noTrackerCount++;
          break;
        default:
          offlineCount++;
      }
      enriched.add((vehicle: v, tracker: t, kind: kind));
    }

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = enriched.where((item) {
      if (_filter != 'todos' && item.kind != _filter) return false;
      if (q.isEmpty) return true;
      final v = item.vehicle;
      final t = item.tracker;
      final client = v['client'] is Map ? v['client'] as Map : const {};
      final hay = [
        v['plate'],
        v['brand'],
        v['model'],
        v['year'],
        v['color'],
        v['imei'],
        t?['imei'],
        client['name'],
        client['email'],
        v['clientEmail'],
      ].map((e) => '${e ?? ''}'.toLowerCase()).join(' ');
      return hay.contains(q);
    }).toList();

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      mostrarAssistente: false,
      appBar: AppBar(
        backgroundColor: const Color(0xFF10131A),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _cyan.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.directions_car_rounded, color: _cyan, size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sentinela GPS • Frota de Veículos',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                  Text(
                    'Listagem geral de todos os veículos cadastrados, donos e status',
                    style: TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh_rounded, color: _cyan),
            onPressed: _loadData,
          ),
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
                      _kpi('Total', '${_vehicles.length}', 'Veículos', _purple, Icons.directions_car_filled_rounded),
                      _kpi('Online', '$onlineCount', 'Transmitindo', _green, Icons.wifi_tethering_rounded),
                      _kpi('Descanso', '$descansoCount', 'Modo sleep', _amber, Icons.nights_stay_rounded),
                      _kpi('Offline', '$offlineCount', 'Sem sinal', Colors.redAccent, Icons.signal_wifi_off_rounded),
                      _kpi('Bloqueados', '$blockedCount', 'Corte ativo', const Color(0xFFEF4444), Icons.lock_rounded),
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
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [for (final k in cards) SizedBox(width: half, child: k)],
                    );
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Buscar por placa, marca, modelo, proprietário, e-mail ou IMEI...',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: _cyan),
                    filled: true,
                    fillColor: const Color(0xFF14161D),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip('todos', 'Todos (${_vehicles.length})', _purple),
                    _chip('online', '🟢 Online ($onlineCount)', _green),
                    _chip('descanso', '🌙 Descanso ($descansoCount)', _amber),
                    _chip('offline', '🔴 Offline ($offlineCount)', Colors.redAccent),
                    _chip('bloqueado', '🔒 Bloqueados ($blockedCount)', const Color(0xFFEF4444)),
                    if (noTrackerCount > 0)
                      _chip('sem_rastreador', '📦 Sem Rastreador ($noTrackerCount)', _cyan),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtered.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: const Color(0xFF14161D),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: const Center(
                      child: Text(
                        'Nenhum veículo encontrado para o filtro atual.',
                        style: TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth >= 980 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
                      const gap = 12.0;
                      final cardW = (c.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final item in filtered)
                            SizedBox(
                              width: cardW,
                              child: _buildVehicleCard(item.vehicle, item.tracker, item.kind),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
    );
  }

  Widget _buildVehicleCard(
    Map<String, dynamic> v,
    Map<String, dynamic>? t,
    String kind,
  ) {
    final plate = (v['plate'] ?? 'SEM PLACA').toString().toUpperCase();
    final brandModel = [v['brand'], v['model']]
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .join(' ');
    final year = (v['year'] ?? '').toString();
    final colorName = (v['color'] ?? '').toString();
    final imageUrl = (v['imageUrl'] ?? v['photoUrl'] ?? '').toString().trim();
    final imei = (t?['imei'] ?? v['imei'] ?? '').toString().trim();
    final client = v['client'] is Map ? v['client'] as Map : const {};
    final ownerName = (client['name'] ?? '').toString().trim();
    final ownerEmail = (client['email'] ?? v['clientEmail'] ?? '').toString().trim();
    final speed = (t?['speed'] as num?)?.toDouble() ?? 0.0;

    final (statusLabel, statusColor) = switch (kind) {
      'online' => ('Online', _green),
      'descanso' => ('Descanso', _amber),
      'bloqueado' => ('Bloqueado', const Color(0xFFEF4444)),
      'sem_rastreador' => ('Sem Rastreador', _cyan),
      _ => ('Offline', Colors.redAccent),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF14161D),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _vehicleIconBox(statusColor),
                      )
                    : _vehicleIconBox(statusColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plate,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      brandModel.isNotEmpty ? brandModel : 'Modelo não informado',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    if (year.isNotEmpty || colorName.isNotEmpty)
                      Text(
                        [if (year.isNotEmpty) year, if (colorName.isNotEmpty) colorName].join(' • '),
                        style: const TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(color: statusColor, fontSize: 10.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: Colors.white10),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.person_outline_rounded, size: 14, color: Colors.white54),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  ownerName.isNotEmpty
                      ? '$ownerName${ownerEmail.isNotEmpty ? ' ($ownerEmail)' : ''}'
                      : (ownerEmail.isNotEmpty ? ownerEmail : 'Sem proprietário vinculado'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.sensors_rounded, size: 14, color: _cyan),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  imei.isNotEmpty
                      ? 'IMEI: $imei${kind == 'online' ? ' • ${speed.toStringAsFixed(0)} km/h' : ''}'
                      : 'Sem IMEI vinculado',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                ),
              ),
              if (imei.isNotEmpty)
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: imei));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('IMEI copiado!'), duration: Duration(seconds: 2)),
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.copy_rounded, size: 14, color: _cyan),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.go('/alinhamento/operacao/plataformas/sentinela/mapa'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _cyan,
                    side: BorderSide(color: _cyan.withValues(alpha: 0.35)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.map_rounded, size: 14),
                  label: const Text('Mapa', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.go('/alinhamento/operacao/plataformas/sentinela/comandos'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _amber,
                    side: BorderSide(color: _amber.withValues(alpha: 0.35)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.terminal_rounded, size: 14),
                  label: const Text('Comandos', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Excluir veículo',
                onPressed: () => _deleteVehicle(v),
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _vehicleIconBox(Color color) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(Icons.two_wheeler_rounded, color: color, size: 24),
    );
  }

  Widget _kpi(String title, String value, String sub, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF14161D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600)),
                Text(value, style: TextStyle(color: color, fontSize: 19, fontWeight: FontWeight.w900)),
                Text(sub, style: const TextStyle(color: Colors.white38, fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String key, String label, Color color) {
    final selected = _filter == key;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => setState(() => _filter = key),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : Colors.white70,
        ),
      ),
      backgroundColor: const Color(0xFF14161D),
      selectedColor: color.withValues(alpha: 0.22),
      side: BorderSide(color: selected ? color : Colors.white12),
    );
  }
}
