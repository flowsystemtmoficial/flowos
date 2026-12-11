import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../domain/tracking_provider.dart';

typedef TrackerSsePayload = ({
  String vehicleId,
  double latitude,
  double longitude,
  double speed,
  bool ignition,
  int timestamp,
});

final trackerSseUpdatesProvider =
    StateProvider<Map<String, TrackerSsePayload>>((ref) => {});

final trackerSseActiveProvider = StateProvider<bool>((ref) => false);

/// Conecta ao endpoint SSE e mescla updates em tempo real no provider.
final trackerSseListenerProvider = Provider.autoDispose<void>((ref) {
  final isAuth = ref.watch(authStateProvider);
  if (!isAuth) return;

  final trackers = ref.watch(installedTrackingStreamProvider).valueOrNull ?? [];
  final vehicleIds = trackers
      .map((t) => t.vehicleId)
      .whereType<String>()
      .toList();
  if (vehicleIds.isEmpty) return;

  final convex = ref.watch(convexClientProvider);
  final token = ref.watch(authTokenProvider) ?? '';

  StreamSubscription? sub;
  http.Client? client;

  Future<void> connect() async {
    ref.read(trackerSseActiveProvider.notifier).state = true;
    client = http.Client();
    final baseUrl = convex.url.replaceAll(RegExp(r'/api/?$'), '');
    final uri = Uri.parse(
      '$baseUrl/api/tracker/stream?vehicleIds=${vehicleIds.join(',')}',
    );
    final request = http.Request('GET', uri);
    if (token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    try {
      final response = await client!.send(request);
      if (response.statusCode != 200) {
        debugPrint('[SSE] Falha ${response.statusCode}, fallback para polling');
        ref.read(trackerSseActiveProvider.notifier).state = false;
        return;
      }

      sub = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
        if (!line.startsWith('data: ')) return;
        try {
          final data = jsonDecode(line.substring(6)) as Map<String, dynamic>;
          final vehicleId = data['vehicleId'] as String?;
          if (vehicleId == null) return;
          final update = (
            vehicleId: vehicleId,
            latitude: (data['latitude'] as num).toDouble(),
            longitude: (data['longitude'] as num).toDouble(),
            speed: (data['speed'] as num?)?.toDouble() ?? 0.0,
            ignition: data['ignition'] as bool? ?? false,
            timestamp: (data['timestamp'] as num?)?.toInt() ??
                DateTime.now().millisecondsSinceEpoch,
          );
          ref.read(trackerSseUpdatesProvider.notifier).update((state) {
            return {...state, vehicleId: update};
          });
        } catch (e) {
          debugPrint('[SSE] Parse error: $e');
        }
      }, onError: (e) {
        debugPrint('[SSE] Stream error (fallback polling): $e');
        ref.read(trackerSseActiveProvider.notifier).state = false;
      }, onDone: () {
        ref.read(trackerSseActiveProvider.notifier).state = false;
      });
    } catch (e) {
      debugPrint('[SSE] Connect error (fallback polling): $e');
      ref.read(trackerSseActiveProvider.notifier).state = false;
    }
  }

  connect();

  ref.onDispose(() {
    sub?.cancel();
    client?.close();
    ref.read(trackerSseActiveProvider.notifier).state = false;
  });
});

/// Mescla updates SSE com a lista de trackers do polling.
final mergedTrackingStreamProvider =
    Provider.autoDispose<AsyncValue<List<TrackerModel>>>((ref) {
  ref.watch(trackerSseListenerProvider);
  final base = ref.watch(installedTrackingStreamProvider);
  final sseUpdates = ref.watch(trackerSseUpdatesProvider);

  return base.whenData((trackers) {
    if (sseUpdates.isEmpty) return trackers;
    return trackers.map((t) {
      final vid = t.vehicleId;
      if (vid == null || !sseUpdates.containsKey(vid)) return t;
      final u = sseUpdates[vid]!;
      return t.copyWith(
        latitude: u.latitude,
        longitude: u.longitude,
        speed: u.speed,
        ignition: u.ignition,
        status: 'online',
        hasGpsSignal: true,
      );
    }).toList();
  });
});
