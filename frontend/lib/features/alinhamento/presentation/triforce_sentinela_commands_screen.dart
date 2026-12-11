import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import '../../tracking/domain/tracking_provider.dart';
import '../../tracking/presentation/guardian_commands_screen.dart'
    show getTrackerCommandPayload;
import 'aln_page_widgets.dart';

const Color _bgCard = Color(0xFF101218);
const Color _bgSurface = Color(0xFF161922);
const Color _cyanAccent = Color(0xFF00E5FF);
const Color _emeraldAccent = Color(0xFF10B981);
const Color _purpleAccent = Color(0xFFA855F7);
const Color _amberAccent = Color(0xFFF59E0B);
const Color _redAccent = Color(0xFFEF4444);

class TriforceSentinelaCommandsScreen extends ConsumerStatefulWidget {
  const TriforceSentinelaCommandsScreen({super.key});

  @override
  ConsumerState<TriforceSentinelaCommandsScreen> createState() =>
      _TriforceSentinelaCommandsScreenState();
}

class _TriforceSentinelaCommandsScreenState
    extends ConsumerState<TriforceSentinelaCommandsScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _pollTimer;

  List<Map<String, dynamic>> _vehicles = [];
  List<Map<String, dynamic>> _trackers = [];
  final Set<String> _selectedVehicleIds = {};
  String? _focusedVehicleId;
  List<Map<String, dynamic>> _commandHistory = [];

  bool _isLoading = true;
  bool _isLoadingHistory = false;
  bool _isSending = false;
  String? _batchProgress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => setState(() {}));
    _loadFleet();
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted && _focusedVehicleId != null && !_isSending) {
        _loadHistory(_focusedVehicleId!, silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFleet() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final results = await Future.wait([
        convex.query('gt_vehicles:list', {}),
        convex.query('gt_trackers:list', {}),
      ]);
      if (!mounted) return;
      final vehicles = (results[0] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final trackers = (results[1] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      setState(() {
        _vehicles = vehicles;
        _trackers = trackers;
        _isLoading = false;
        if (_vehicles.isNotEmpty && _focusedVehicleId == null) {
          final firstId = (_vehicles.first['_id'] ?? _vehicles.first['id'])?.toString();
          if (firstId != null) {
            _focusedVehicleId = firstId;
            _selectedVehicleIds.add(firstId);
            _loadHistory(firstId);
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Map<String, dynamic>? _trackerForVehicle(Map<String, dynamic> v) {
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

  Future<void> _loadHistory(String vehicleId, {bool silent = false}) async {
    if (!silent) setState(() => _isLoadingHistory = true);
    try {
      final res = await ref.read(convexClientProvider).query(
        'gt_commands:listByVehicle',
        {'vehicleId': vehicleId, 'limit': 15},
      );
      if (!mounted || _focusedVehicleId != vehicleId) return;
      setState(() {
        _commandHistory = (res as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _isLoadingHistory = false;
      });
    } catch (_) {
      if (!mounted) return;
      if (!silent) setState(() => _isLoadingHistory = false);
    }
  }

  List<Map<String, dynamic>> get _filteredVehicles {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _vehicles;
    return _vehicles.where((v) {
      final plate = (v['plate'] ?? '').toString().toLowerCase();
      final model = '${v['brand'] ?? ''} ${v['model'] ?? ''}'.toLowerCase();
      final imei = (v['imei'] ?? '').toString().toLowerCase();
      final owner = (v['client'] is Map ? v['client']['name'] : '').toString().toLowerCase();
      return plate.contains(q) || model.contains(q) || imei.contains(q) || owner.contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> get _selectedVehicles {
    return _vehicles.where((v) {
      final id = (v['_id'] ?? v['id'])?.toString();
      return id != null && _selectedVehicleIds.contains(id);
    }).toList();
  }

  TrackerModel _toTrackerModel(Map<String, dynamic> v, Map<String, dynamic>? t) {
    final clientEmail =
        (v['client'] is Map ? v['client']['email'] : v['clientEmail'] ?? '')
            .toString();
    return TrackerModel(
      id: (t?['_id'] ?? t?['id'] ?? '').toString(),
      imei: (t?['imei'] ?? v['imei'] ?? '').toString(),
      model: (t?['model'] ?? t?['protocol'] ?? 'J16').toString(),
      status: (t?['status'] ?? 'offline').toString(),
      vehicleId: (v['_id'] ?? v['id'])?.toString(),
      plate: v['plate']?.toString() ?? '',
      brand: v['brand']?.toString() ?? '',
      vehicleModel: v['model']?.toString() ?? '',
      clientEmail: clientEmail,
      simCard: (t?['simNumber'] ?? t?['sim_number'])?.toString(),
      latitude: (v['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (v['longitude'] as num?)?.toDouble() ?? 0,
      speed: (v['speed'] as num?)?.toDouble() ?? 0,
      ignition: v['ignition'] == true,
      isBlocked: v['isBlocked'] == true || v['is_blocked'] == true,
    );
  }

  Future<void> _sendCommand({
    required String commandType,
    required String label,
    String? customPayload,
    bool dangerous = false,
  }) async {
    final targets = _selectedVehicles;
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione pelo menos 1 veículo.'),
          backgroundColor: _amberAccent,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141720),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: (dangerous ? _redAccent : _cyanAccent).withValues(alpha: 0.35),
          ),
        ),
        title: Row(
          children: [
            Icon(
              dangerous ? Icons.warning_amber_rounded : Icons.send_rounded,
              color: dangerous ? _redAccent : _cyanAccent,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Confirmar: $label',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          targets.length == 1
              ? 'Enviar comando "$label" para ${targets.first['plate'] ?? 'veículo'}?'
              : 'Enviar comando "$label" em lote para ${targets.length} veículos selecionados?',
          style: GoogleFonts.inter(color: Colors.white70, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: dangerous ? _redAccent : _cyanAccent,
              foregroundColor: dangerous ? Colors.white : Colors.black,
            ),
            child: const Text('Disparar Agora', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() {
      _isSending = true;
      _batchProgress = '0/${targets.length}';
    });

    final convex = ref.read(convexClientProvider);
    int okCount = 0;
    int skipCount = 0;
    String? lastError;

    for (var i = 0; i < targets.length; i++) {
      final v = targets[i];
      final t = _trackerForVehicle(v);
      final trackerId = (t?['_id'] ?? t?['id'])?.toString() ?? '';
      if (trackerId.isEmpty) {
        skipCount++;
        continue;
      }

      if (mounted) {
        setState(() => _batchProgress = '${i + 1}/${targets.length}');
      }

      final model = _toTrackerModel(v, t);
      final payload = (customPayload != null && customPayload.trim().isNotEmpty)
          ? customPayload.trim()
          : getTrackerCommandPayload(model, commandType);

      try {
        await convex.mutation('gt_commands:send', {
          'trackerId': trackerId,
          'commandType': commandType,
          'payload': payload,
          'notes': 'Triforce Command Center',
        });
        okCount++;
      } catch (e) {
        skipCount++;
        lastError = e.toString();
      }
    }

    if (!mounted) return;
    setState(() {
      _isSending = false;
      _batchProgress = null;
    });

    if (_focusedVehicleId != null) {
      await _loadHistory(_focusedVehicleId!);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          skipCount == 0
              ? 'Comando "$label" enviado para $okCount veículo(s)!'
              : '$okCount enviado(s), $skipCount falhou/sem rastreador${lastError != null ? ' ($lastError)' : ''}',
        ),
        backgroundColor: okCount > 0 ? _emeraldAccent : _redAccent,
      ),
    );
  }

  Future<void> _openCustomCommandDialog() async {
    final ctrl = TextEditingController(text: 'STATUS#');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141720),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: _purpleAccent.withValues(alpha: 0.4)),
        ),
        title: Row(
          children: [
            const Icon(Icons.terminal_rounded, color: _purpleAccent),
            const SizedBox(width: 10),
            Text(
              'Comando GPRS Customizado',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: TextField(
            controller: ctrl,
            style: GoogleFonts.jetBrainsMono(color: Colors.white, fontSize: 13.5),
            decoration: InputDecoration(
              labelText: 'Payload do comando (ex: STATUS#, PARAM#, RELAY,1#)',
              labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _purpleAccent,
              foregroundColor: Colors.white,
            ),
            child: const Text('Enviar', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await _sendCommand(
        commandType: 'custom',
        label: 'Custom (${ctrl.text.trim()})',
        customPayload: ctrl.text.trim(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 1020;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isWide ? 22 : 12,
                isWide ? 16 : 10,
                isWide ? 22 : 12,
                isWide ? 16 : 10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(isWide),
                  const SizedBox(height: 12),
                  _buildKpiStrip(isWide),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator(color: _cyanAccent))
                        : _error != null
                            ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                            : _buildWorkspace(isWide),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isWide) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(
                  colors: [_redAccent, _purpleAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Icon(Icons.terminal_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Central de Comandos · Sentinela GPS',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: isWide ? 20 : 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Disparo remoto individual ou em lote para toda a frota via GPRS',
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isSending && _batchProgress != null)
              Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _amberAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Enviando $_batchProgress...',
                  style: GoogleFonts.inter(
                    color: _amberAccent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            IconButton(
              onPressed: _loadFleet,
              tooltip: 'Atualizar frota',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.06),
              ),
              icon: const Icon(Icons.refresh_rounded, color: _cyanAccent, size: 20),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiStrip(bool isWide) {
    final onlineCount = _trackers.where((t) => t['status'] == 'online' || t['isOnline'] == true).length;
    final blockedCount = _vehicles.where((v) => v['isBlocked'] == true || v['is_blocked'] == true).length;
    final latestCmd = _commandHistory.isNotEmpty ? _commandHistory.first['status']?.toString() ?? '-' : '-';

    final cards = [
      _CmdKpi(
        label: 'Frota Total',
        value: '${_vehicles.length}',
        sub: '$onlineCount online agora',
        icon: Icons.sensors_rounded,
        color: _cyanAccent,
      ),
      _CmdKpi(
        label: 'Selecionados',
        value: '${_selectedVehicleIds.length}',
        sub: _selectedVehicleIds.length > 1 ? 'Modo envio em lote' : 'Alvo individual',
        icon: Icons.checklist_rtl_rounded,
        color: _purpleAccent,
      ),
      _CmdKpi(
        label: 'Motor Bloqueado',
        value: '$blockedCount',
        sub: 'Corte de combustível ativo',
        icon: Icons.lock_rounded,
        color: _redAccent,
      ),
      _CmdKpi(
        label: 'Último Disparo',
        value: latestCmd.toUpperCase(),
        sub: '${_commandHistory.length} no histórico',
        icon: Icons.bolt_rounded,
        color: _emeraldAccent,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 10),
          ],
        ],
      );
    }

    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 165, child: cards[i]),
      ),
    );
  }

  Widget _buildWorkspace(bool isWide) {
    if (!isWide) {
      return Column(
        children: [
          SizedBox(height: 185, child: _buildFleetSelector()),
          const SizedBox(height: 10),
          Expanded(child: _buildCommandConsole()),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 310, child: _buildFleetSelector()),
        const SizedBox(width: 14),
        Expanded(child: _buildCommandConsole()),
      ],
    );
  }

  Widget _buildFleetSelector() {
    final list = _filteredVehicles;
    final allSelected = list.isNotEmpty &&
        list.every((v) => _selectedVehicleIds.contains((v['_id'] ?? v['id'])?.toString()));

    return Container(
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
            child: TextField(
              controller: _searchCtrl,
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Placa, IMEI, modelo ou dono...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                prefixIcon: const Icon(Icons.search, size: 17, color: _cyanAccent),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.04),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      if (allSelected) {
                        _selectedVehicleIds.clear();
                      } else {
                        for (final v in list) {
                          final id = (v['_id'] ?? v['id'])?.toString();
                          if (id != null) _selectedVehicleIds.add(id);
                        }
                      }
                    });
                  },
                  icon: Icon(
                    allSelected ? Icons.deselect_rounded : Icons.select_all_rounded,
                    size: 16,
                    color: _cyanAccent,
                  ),
                  label: Text(
                    allSelected ? 'Desmarcar todos' : 'Selecionar todos (${list.length})',
                    style: const TextStyle(color: _cyanAccent, fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final v = list[i];
                final id = (v['_id'] ?? v['id'])?.toString() ?? '';
                final isChecked = _selectedVehicleIds.contains(id);
                final isFocused = _focusedVehicleId == id;
                final t = _trackerForVehicle(v);
                final isOnline = t?['status'] == 'online' || t?['isOnline'] == true;
                final isBlocked = v['isBlocked'] == true || v['is_blocked'] == true;
                final rawImg = (v['imageUrl'] ?? v['image_url'] ?? '').toString().trim();
                final imgUrl = normalizeUrl(rawImg);

                return InkWell(
                  onTap: () {
                    setState(() {
                      _focusedVehicleId = id;
                      if (!isChecked) _selectedVehicleIds.add(id);
                    });
                    _loadHistory(id);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isFocused ? _bgSurface : Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isFocused
                            ? _cyanAccent.withValues(alpha: 0.7)
                            : isChecked
                                ? _purpleAccent.withValues(alpha: 0.4)
                                : Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: isChecked,
                          activeColor: _cyanAccent,
                          checkColor: Colors.black,
                          onChanged: (val) {
                            setState(() {
                              if (val == true) {
                                _selectedVehicleIds.add(id);
                              } else {
                                _selectedVehicleIds.remove(id);
                              }
                            });
                          },
                        ),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: imgUrl.isNotEmpty
                              ? Image.network(
                                  imgUrl,
                                  width: 36,
                                  height: 36,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Image.asset(
                                    'assets/MOTOS/broz2016.png',
                                    width: 36,
                                    height: 36,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 36,
                                      height: 36,
                                      color: _cyanAccent.withValues(alpha: 0.10),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.two_wheeler_rounded,
                                        color: _cyanAccent,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                )
                              : Image.asset(
                                  'assets/MOTOS/broz2016.png',
                                  width: 36,
                                  height: 36,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 36,
                                    height: 36,
                                    color: _cyanAccent.withValues(alpha: 0.10),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.two_wheeler_rounded,
                                      color: _cyanAccent,
                                      size: 20,
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      v['plate']?.toString() ?? 'Sem placa',
                                      style: GoogleFonts.inter(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isOnline ? _emeraldAccent : Colors.white24,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${v['brand'] ?? ''} ${v['model'] ?? ''}'.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white54, fontSize: 11),
                              ),
                              if (isBlocked)
                                const Text(
                                  'MOTOR BLOQUEADO',
                                  style: TextStyle(
                                    color: _redAccent,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommandConsole() {
    final actions = [
      (
        'block_engine',
        'Bloquear Motor',
        'Corta ignição / bomba de combustível',
        Icons.lock_rounded,
        _redAccent,
        true,
      ),
      (
        'unblock_engine',
        'Desbloquear Motor',
        'Restaura partida normalmente',
        Icons.lock_open_rounded,
        _emeraldAccent,
        false,
      ),
      (
        'status_check',
        'Solicitar Status',
        'Verifica bateria, GPS e sinal GSM',
        Icons.radar_rounded,
        _cyanAccent,
        false,
      ),
      (
        'interval_fast',
        'Modo Rastreio Rápido',
        'Atualização a cada 10s em movimento',
        Icons.speed_rounded,
        const Color(0xFF3B82F6),
        false,
      ),
      (
        'reset_device',
        'Reiniciar Rastreador',
        'Reboot remoto do módulo GPRS',
        Icons.restart_alt_rounded,
        _amberAccent,
        true,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _bgCard.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'DISPARAR COMANDOS GPRS',
                    style: GoogleFonts.inter(
                      color: Colors.white60,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_selectedVehicleIds.length} veículo(s) alvo',
                    style: GoogleFonts.inter(
                      color: _cyanAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ...actions.map((a) {
                    return _CommandActionCard(
                      title: a.$2,
                      subtitle: a.$3,
                      icon: a.$4,
                      color: a.$5,
                      disabled: _isSending,
                      onTap: () => _sendCommand(
                        commandType: a.$1,
                        label: a.$2,
                        dangerous: a.$6,
                      ),
                    );
                  }),
                  _CommandActionCard(
                    title: 'Comando Customizado',
                    subtitle: 'Enviar payload GPRS manual',
                    icon: Icons.terminal_rounded,
                    color: _purpleAccent,
                    disabled: _isSending,
                    onTap: _openCustomCommandDialog,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _bgCard.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.history_rounded, size: 17, color: _cyanAccent),
                    const SizedBox(width: 8),
                    Text(
                      'HISTÓRICO DE COMANDOS DO VEÍCULO EM FOCO',
                      style: GoogleFonts.inter(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: _isLoadingHistory
                      ? const Center(child: CircularProgressIndicator(color: _cyanAccent))
                      : _commandHistory.isEmpty
                          ? Center(
                              child: Text(
                                'Nenhum comando registrado para este veículo.',
                                style: GoogleFonts.inter(color: Colors.white38, fontSize: 13),
                              ),
                            )
                          : ListView.separated(
                              itemCount: _commandHistory.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final cmd = _commandHistory[i];
                                final st = (cmd['status'] ?? 'pending').toString().toLowerCase();
                                final color = switch (st) {
                                  'delivered' || 'executed' || 'sent' => _emeraldAccent,
                                  'failed' || 'cancelled' => _redAccent,
                                  _ => _amberAccent,
                                };
                                final ts = _parseTs(cmd['createdAt'] ?? cmd['created_at']);
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.03),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: color.withValues(alpha: 0.25)),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          st.toUpperCase(),
                                          style: GoogleFonts.inter(
                                            color: color,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${cmd['commandType'] ?? cmd['command_type'] ?? '-'}  (${cmd['payload'] ?? ''})',
                                              style: GoogleFonts.jetBrainsMono(
                                                color: Colors.white,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            if ((cmd['response']?.toString() ?? '').isNotEmpty)
                                              Text(
                                                'Resposta: ${cmd['response']}',
                                                style: const TextStyle(color: _emeraldAccent, fontSize: 11),
                                                overflow: TextOverflow.ellipsis,
                                              )
                                            else if ((cmd['errorMessage'] ?? cmd['error_message']) != null)
                                              Text(
                                                '${cmd['errorMessage'] ?? cmd['error_message']}',
                                                style: const TextStyle(color: _redAccent, fontSize: 11),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (ts != null)
                                        Text(
                                          DateFormat('dd/MM HH:mm:ss').format(ts.toLocal()),
                                          style: GoogleFonts.jetBrainsMono(
                                            color: Colors.white38,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  DateTime? _parseTs(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) {
      final n = raw.toInt();
      if (n <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(n < 1000000000000 ? n * 1000 : n);
    }
    return DateTime.tryParse(raw.toString());
  }
}

class _CmdKpi extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Color color;

  const _CmdKpi({
    required this.label,
    required this.value,
    required this.sub,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10.5), overflow: TextOverflow.ellipsis),
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                Text(sub, style: TextStyle(color: color.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CommandActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool disabled;
  final VoidCallback onTap;

  const _CommandActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: disabled ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 215,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: Colors.white54,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
