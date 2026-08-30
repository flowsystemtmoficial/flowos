import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/widgets/flow_header.dart';
import '../domain/tracking_provider.dart';
import '../data/tracking_sse_service.dart';

class GuardianGeofencesScreen extends ConsumerStatefulWidget {
  const GuardianGeofencesScreen({super.key});

  @override
  ConsumerState<GuardianGeofencesScreen> createState() => _GuardianGeofencesScreenState();
}

class _GuardianGeofencesScreenState extends ConsumerState<GuardianGeofencesScreen> {
  final _nameController = TextEditingController(text: 'Casa');
  final _radiusController = TextEditingController(text: '500');
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _radiusController.dispose();
    super.dispose();
  }

  List<List<double>> _circlePolygon(double lat, double lng, double radiusMeters, {int points = 32}) {
    const earthRadius = 6371000.0;
    final coords = <List<double>>[];
    for (var i = 0; i <= points; i++) {
      final angle = 2 * math.pi * i / points;
      final dx = radiusMeters * math.cos(angle);
      final dy = radiusMeters * math.sin(angle);
      final newLat = lat + (dy / earthRadius) * (180 / math.pi);
      final newLng = lng + (dx / earthRadius) * (180 / math.pi) / math.cos(lat * math.pi / 180);
      coords.add([newLng, newLat]);
    }
    return coords;
  }

  Future<void> _createGeofence(TrackerModel tracker) async {
    if (tracker.vehicleId == null || !tracker.hasGpsSignal) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veículo precisa de posição GPS para criar área segura.')),
      );
      return;
    }

    final radius = double.tryParse(_radiusController.text.trim()) ?? 500;
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      final coords = _circlePolygon(tracker.latitude, tracker.longitude, radius);
      await convex.mutation('gt_geofences:create', {
        'vehicleId': tracker.vehicleId,
        'name': name,
        'coordinates': coords,
        'notifyEnter': true,
        'notifyExit': true,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Área "$name" criada com sucesso.')),
        );
        ref.invalidate(_geofencesProvider(tracker.vehicleId!));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao criar área: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trackersAsync = ref.watch(mergedTrackingStreamProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: FlowHeader(
        title: 'ÁREAS SEGURAS',
        icon: Icons.fence_rounded,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: trackersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFF00F0FF))),
        error: (e, _) => Center(child: Text('Erro: $e', style: const TextStyle(color: Colors.white70))),
        data: (trackers) {
          if (trackers.isEmpty) {
            return const Center(
              child: Text('Nenhum veículo instalado.', style: TextStyle(color: FlowTheme.textSecondary)),
            );
          }
          final tracker = trackers.first;
          final vehicleId = tracker.vehicleId;
          if (vehicleId == null) {
            return const Center(child: Text('Veículo não vinculado.', style: TextStyle(color: Colors.white70)));
          }

          final geofencesAsync = ref.watch(_geofencesProvider(vehicleId));

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, kToolbarHeight + 48, 16, 32),
            children: [
              Text(
                'Veículo: ${tracker.plate}',
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Nome da área',
                  labelStyle: const TextStyle(color: Colors.white54),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.06),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _radiusController,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Raio (metros) em torno da posição atual',
                  labelStyle: const TextStyle(color: Colors.white54),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.06),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _isSaving ? null : () => _createGeofence(tracker),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF00F0FF),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _isSaving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Criar área circular na posição atual', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 24),
              const Text('Áreas configuradas', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              geofencesAsync.when(
                loading: () => const LinearProgressIndicator(color: Color(0xFF00F0FF)),
                error: (e, _) => Text('Erro: $e', style: const TextStyle(color: Colors.redAccent)),
                data: (list) {
                  if (list.isEmpty) {
                    return const Text('Nenhuma área configurada.', style: TextStyle(color: Colors.white38));
                  }
                  return Column(
                    children: list.map((g) {
                      return Card(
                        color: const Color(0xFF0F1115),
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            g['active'] == true ? Icons.check_circle : Icons.pause_circle,
                            color: const Color(0xFF00F0FF),
                          ),
                          title: Text(g['name'] as String? ?? 'Área', style: const TextStyle(color: Colors.white)),
                          subtitle: Text(
                            'Estado: ${g['lastState'] ?? g['last_state'] ?? 'unknown'}',
                            style: const TextStyle(color: Colors.white38, fontSize: 12),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                            onPressed: () async {
                              final id = g['_id'] as String?;
                              if (id == null) return;
                              await ref.read(convexClientProvider).mutation('gt_geofences:remove', {'id': id});
                              ref.invalidate(_geofencesProvider(vehicleId));
                            },
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

final _geofencesProvider = FutureProvider.autoDispose.family<List<Map<String, dynamic>>, String>((ref, vehicleId) async {
  final raw = await ref.watch(convexClientProvider).query('gt_geofences:listByVehicle', {'vehicleId': vehicleId});
  if (raw is! List) return [];
  return raw.cast<Map<String, dynamic>>();
});
