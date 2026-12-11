import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/auth_provider.dart';
import '../../../core/network/convex_client.dart';

// ─────────────────────────────────────────────────────────────────────────────
// TrackerModel
// ─────────────────────────────────────────────────────────────────────────────
class TrackerModel {
  final String id;
  final String imei;
  final String model;
  final String status; // online, offline, inactive, no_signal
  final double latitude;
  final double longitude;
  final double speed;
  final int? batteryLevel;
  final int? signalStrength;
  final int? lastSeenAt;
  final String plate;
  final String brand;
  final String vehicleModel;
  final String clientEmail;
  final bool ignition; // Current ignition status
  final String? imageUrl;
  /// ID do veículo no banco Convex (gt_vehicles), necessário para buscar o histórico
  final String? vehicleId;
  final int? year;
  final String? color;
  final bool isBlocked;
  final String? simCard;
  final String lifecycleStatus;
  /// True quando há coordenadas GPS reais do rastreador (não fallback).
  final bool hasGpsSignal;

  TrackerModel({
    required this.id,
    required this.imei,
    required this.model,
    required this.status,
    required this.latitude,
    required this.longitude,
    required this.speed,
    this.batteryLevel,
    this.signalStrength,
    this.lastSeenAt,
    required this.plate,
    required this.brand,
    required this.vehicleModel,
    required this.clientEmail,
    required this.ignition,
    this.imageUrl,
    this.vehicleId,
    this.year,
    this.color,
    this.isBlocked = false,
    this.simCard,
    this.lifecycleStatus = 'instalado',
    this.hasGpsSignal = true,
  });

  // ── Getters de status semântico ──────────────────────────────────────────────
  // 'online'   → enviando pings ativamente
  // 'sleeping' → ignição desligada, modo sleep/economia normal
  // 'offline'  → ignição estava ligada e sumiu (problema real)
  bool get isOnline   => status == 'online';
  bool get isSleeping => status == 'sleeping';
  bool get isOffline  => status == 'offline' || status == 'no_signal' || status == 'inactive';

  /// True quando o rastreador está funcional (online OU em descanso)
  bool get isFunctional => isOnline || isSleeping;

  TrackerModel copyWith({
    double? latitude,
    double? longitude,
    double? speed,
    bool? ignition,
    String? status,
    String? imageUrl,
    String? vehicleId,
    int? year,
    String? color,
    bool? isBlocked,
    String? simCard,
    String? lifecycleStatus,
    bool? hasGpsSignal,
  }) {
    return TrackerModel(
      id: id,
      imei: imei,
      model: model,
      status: status ?? this.status,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      speed: speed ?? this.speed,
      batteryLevel: batteryLevel,
      signalStrength: signalStrength,
      lastSeenAt: lastSeenAt,
      plate: plate,
      brand: brand,
      vehicleModel: vehicleModel,
      clientEmail: clientEmail,
      ignition: ignition ?? this.ignition,
      imageUrl: imageUrl ?? this.imageUrl,
      vehicleId: vehicleId ?? this.vehicleId,
      year: year ?? this.year,
      color: color ?? this.color,
      isBlocked: isBlocked ?? this.isBlocked,
      simCard: simCard ?? this.simCard,
      lifecycleStatus: lifecycleStatus ?? this.lifecycleStatus,
      hasGpsSignal: hasGpsSignal ?? this.hasGpsSignal,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Modelo de ponto do histórico de rota
// ─────────────────────────────────────────────────────────────────────────────
class HistoryPoint {
  final double latitude;
  final double longitude;
  final double speed;
  final int timestamp;

  const HistoryPoint({
    required this.latitude,
    required this.longitude,
    required this.speed,
    required this.timestamp,
  });

  factory HistoryPoint.fromMap(Map<dynamic, dynamic> map) {
    return HistoryPoint(
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      speed: (map['speed'] as num?)?.toDouble() ?? 0.0,
      timestamp: (map['timestamp'] as num).toInt(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Modelo de parada detectada
// ─────────────────────────────────────────────────────────────────────────────
class StopEvent {
  final double lat;
  final double lng;
  final int startTime;
  final int endTime;
  final String durationString;

  const StopEvent({
    required this.lat,
    required this.lng,
    required this.startTime,
    required this.endTime,
    required this.durationString,
  });

  factory StopEvent.fromMap(Map<dynamic, dynamic> map) {
    return StopEvent(
      lat: (map['lat'] as num).toDouble(),
      lng: (map['lng'] as num).toDouble(),
      startTime: (map['startTime'] as num).toInt(),
      endTime: (map['endTime'] as num).toInt(),
      durationString: map['durationString'] as String,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Enum de períodos de histórico
// ─────────────────────────────────────────────────────────────────────────────
enum HistoryPeriod {
  today,
  yesterday,
  custom,
}

class TripModel {
  final String id;
  final String vehicleId;
  final String trackerId;
  final int startTime;
  final int? endTime;
  final double distance; // metros (Traccar / gt_trips)
  final double maxSpeed;
  final String status;
  final double? startLatitude;
  final double? startLongitude;
  final double? endLatitude;
  final double? endLongitude;

  /// Distância em quilômetros para exibição na UI.
  double get distanceKm => distance / 1000.0;

  TripModel({
    required this.id,
    required this.vehicleId,
    required this.trackerId,
    required this.startTime,
    this.endTime,
    required this.distance,
    required this.maxSpeed,
    required this.status,
    this.startLatitude,
    this.startLongitude,
    this.endLatitude,
    this.endLongitude,
  });

  factory TripModel.fromMap(Map<dynamic, dynamic> map) {
    return TripModel(
      id: map['_id'] as String,
      vehicleId: map['vehicleId'] as String,
      trackerId: map['trackerId'] as String,
      startTime: (map['startTime'] as num).toInt(),
      endTime: (map['endTime'] as num?)?.toInt(),
      distance: (map['distance'] as num?)?.toDouble() ?? 0.0,
      maxSpeed: (map['maxSpeed'] as num?)?.toDouble() ?? 0.0,
      status: map['status'] as String? ?? 'completed',
      startLatitude: map['startLatitude'] != null ? (map['startLatitude'] as num).toDouble() : null,
      startLongitude: map['startLongitude'] != null ? (map['startLongitude'] as num).toDouble() : null,
      endLatitude: map['endLatitude'] != null ? (map['endLatitude'] as num).toDouble() : null,
      endLongitude: map['endLongitude'] != null ? (map['endLongitude'] as num).toDouble() : null,
    );
  }
}

extension HistoryPeriodLabel on HistoryPeriod {
  String get label {
    switch (this) {
      case HistoryPeriod.today:
        return 'Hoje';
      case HistoryPeriod.yesterday:
        return 'Ontem';
      case HistoryPeriod.custom:
        return 'Selecionar Data';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Intervalo de polling: 5s em foreground (mapa aberto), 10s em background
// ─────────────────────────────────────────────────────────────────────────────
final trackingPollFastProvider = StateProvider<bool>((ref) => false);

// ─────────────────────────────────────────────────────────────────────────────
// trackingStreamProvider — stream de rastreadores em tempo real
// ─────────────────────────────────────────────────────────────────────────────
List<TrackerModel> parseTrackersFromConvex(dynamic trackersData) {
  if (trackersData == null || trackersData is! List) return <TrackerModel>[];

  final List<TrackerModel> list = [];

  for (var t in trackersData) {
    final trackerImei = t['imei'] as String? ?? 'Sem IMEI';
    final vehicle = t['vehicle'];

    final client = vehicle?['client'] as Map?;
    final clientEmail = client?['email'] as String? ?? '';

    final plate = vehicle?['plate'] as String? ?? 'Sem Veículo';
    final brand = vehicle?['brand'] as String? ?? 'Desconhecida';
    final vehicleModel = vehicle?['model'] as String? ?? 'Desconhecido';
    final vehicleId = vehicle?['_id'] as String?;

    final rawLat = t['lastLatitude'];
    final rawLng = t['lastLongitude'];
    final hasGpsSignal = rawLat != null && rawLng != null;
    final lat = hasGpsSignal ? (rawLat as num).toDouble() : 0.0;
    final lng = hasGpsSignal ? (rawLng as num).toDouble() : 0.0;

    if (!hasGpsSignal) {
      print('[TrackingProvider] IMEI $trackerImei sem coordenadas GPS.');
    }

    final speed = (t['lastSpeed'] as num?)?.toDouble() ?? 0.0;

    final bool ignition;
    final rawIgnition = t['lastIgnition'];
    if (rawIgnition != null) {
      ignition = rawIgnition as bool;
    } else {
      ignition = t['status'] == 'online' && speed > 2;
    }

    print('[TrackingProvider] SUCESSO: Veículo adicionado à lista. Lat: $lat, Lng: $lng');

    list.add(TrackerModel(
      id: t['_id'] as String,
      imei: t['imei'] as String? ?? '',
      model: t['model'] as String? ?? 'Tracker',
      status: t['status'] as String? ?? 'offline',
      latitude: lat,
      longitude: lng,
      speed: speed,
      batteryLevel: (t['batteryLevel'] as num?)?.toInt(),
      signalStrength: (t['signalStrength'] as num?)?.toInt(),
      lastSeenAt: (t['lastSeenAt'] as num?)?.toInt(),
      plate: plate,
      brand: brand,
      vehicleModel: vehicleModel,
      clientEmail: clientEmail,
      ignition: ignition,
      imageUrl: vehicle?['imageUrl'] as String?,
      vehicleId: vehicleId ?? (t['vehicleId'] as String?),
      year: vehicle?['year'] != null ? (vehicle?['year'] as num).toInt() : null,
      color: vehicle?['color'] as String?,
      isBlocked: t['isBlocked'] as bool? ?? false,
      simCard: t['simCard'] as String?,
      lifecycleStatus: t['lifecycleStatus'] as String? ?? t['lifecycle_status'] as String? ?? 'instalado',
      hasGpsSignal: hasGpsSignal,
    ));
  }

  print('[TrackingProvider] Concluído. Total filtrado para o mapa: ${list.length} veículos.');
  return list;
}

final trackingStreamProvider = StreamProvider.autoDispose<List<TrackerModel>>((ref) async* {
  final isAuth = ref.watch(authStateProvider);

  if (!isAuth) {
    print('[TrackingProvider] Não autenticado. Encerrando stream.');
    yield [];
    return;
  }

  final convex = ref.watch(convexClientProvider);
  print('[TrackingProvider] Iniciando stream. Conectado ao banco: ${convex.url}');

  while (true) {
    // ref.read evita reiniciar o stream ao alternar 5s/10s no mapa
    final pollInterval = ref.read(trackingPollFastProvider)
        ? const Duration(seconds: 5)
        : const Duration(seconds: 10);

    try {
      final trackersData = await convex.query('gt_trackers:list', {});
      print('[TrackingProvider] Recebeu ${trackersData is List ? trackersData.length : 0} rastreadores do Convex.');
      yield parseTrackersFromConvex(trackersData);
    } catch (e) {
      print('[TrackingProvider] Erro ao buscar rastreadores: $e');
    }

    await Future.delayed(pollInterval);
  }
});

// ─────────────────────────────────────────────────────────────────────────────
// installedTrackingStreamProvider — stream de rastreadores ativos/instalados
// ─────────────────────────────────────────────────────────────────────────────
final installedTrackingStreamProvider = Provider.autoDispose<AsyncValue<List<TrackerModel>>>((ref) {
  return ref.watch(trackingStreamProvider).whenData(
    (list) => list.where((t) => t.lifecycleStatus == 'instalado' || (t.plate.isNotEmpty && t.plate != 'Sem Veículo')).toList(),
  );
});

// ─────────────────────────────────────────────────────────────────────────────
// selectedTrackerIdProvider — ID do rastreador selecionado na UI
// ─────────────────────────────────────────────────────────────────────────────
final selectedTrackerIdProvider = StateProvider<String?>((ref) => null);

Future<String?> readPrimaryTrackerIdCore({
  String? userEmail,
  Future<Map<String, dynamic>?> Function()? fetchUserContext,
}) async {
  final prefs = await SharedPreferences.getInstance();
  var email = userEmail ?? '';
  if (email.isEmpty) {
    email = prefs.getString('auth_user_email') ?? '';
  }
  if (email.isNotEmpty) {
    final local = prefs.getString('tracker_${email}_main_tracker_id');
    if (local != null && local.isNotEmpty) return local;
  }

  if (fetchUserContext != null) {
    try {
      final ctx = await fetchUserContext();
      final serverId = ctx?['user']?['primaryTrackerId'] as String?;
      if (serverId != null && serverId.isNotEmpty) {
        if (email.isNotEmpty) {
          await prefs.setString('tracker_${email}_main_tracker_id', serverId);
        }
        return serverId;
      }
    } catch (_) {}
  }

  return null;
}

Future<String?> readPrimaryTrackerId(Ref ref) => readPrimaryTrackerIdCore(
  userEmail: ref.read(currentUserProvider)?.email,
  fetchUserContext: () => ref.read(userContextProvider.future),
);

Future<void> applyPrimaryTrackerSelection({
  required List<TrackerModel> trackers,
  required String? selectedId,
  required void Function(String id) onSelect,
  required Future<String?> Function() resolvePrimaryId,
}) async {
  if (trackers.isEmpty) return;
  if (selectedId != null && trackers.any((t) => t.id == selectedId)) return;

  final primaryId = await resolvePrimaryId();
  final targetId = (primaryId != null && trackers.any((t) => t.id == primaryId))
      ? primaryId
      : trackers.first.id;

  if (selectedId != targetId) {
    onSelect(targetId);
  }
}

Future<void> applyPrimaryTrackerSelectionRef(Ref ref, List<TrackerModel> trackers) {
  return applyPrimaryTrackerSelection(
    trackers: trackers,
    selectedId: ref.read(selectedTrackerIdProvider),
    onSelect: (id) => ref.read(selectedTrackerIdProvider.notifier).state = id,
    resolvePrimaryId: () => readPrimaryTrackerId(ref),
  );
}

TrackerModel? pickActiveTracker(List<TrackerModel> trackers, String? selectedId) {
  if (trackers.isEmpty) return null;
  if (selectedId != null) {
    return trackers.firstWhere(
      (t) => t.id == selectedId,
      orElse: () => trackers.first,
    );
  }
  return trackers.first;
}

/// Veículo ativo considerando seleção manual ou veículo principal do perfil.
final activeTrackerProvider = Provider.autoDispose<TrackerModel?>((ref) {
  final trackers = ref.watch(installedTrackingStreamProvider).valueOrNull ?? [];
  final selectedId = ref.watch(selectedTrackerIdProvider);
  return pickActiveTracker(trackers, selectedId);
});

// ─────────────────────────────────────────────────────────────────────────────
// historyPeriodProvider — Período selecionado no seletor de histórico
// ─────────────────────────────────────────────────────────────────────────────
final historyPeriodProvider = StateProvider<HistoryPeriod>(
  (ref) => HistoryPeriod.today,
);

// ─────────────────────────────────────────────────────────────────────────────
// customHistoryDateProvider — Data personalizada quando o usuário usa o picker
// ─────────────────────────────────────────────────────────────────────────────
final customHistoryDateProvider = StateProvider<DateTime?>(
  (ref) => null,
);

// ─────────────────────────────────────────────────────────────────────────────
// selectedTripIdProvider — Trip (Viagem) selecionada para exibir no mapa
// ─────────────────────────────────────────────────────────────────────────────
final selectedTripIdProvider = StateProvider<String?>((ref) => null);

// ─────────────────────────────────────────────────────────────────────────────
// vehicleTripsProvider — Lista de viagens (gt_trips) do veículo no período
// ─────────────────────────────────────────────────────────────────────────────
final vehicleTripsProvider = FutureProvider.autoDispose<List<TripModel>>((ref) async {
  final convex = ref.watch(convexClientProvider);
  final selectedId = ref.watch(selectedTrackerIdProvider);
  final vehicleId = ref.watch(trackingStreamProvider.select((asyncTrackers) {
    final trackers = asyncTrackers.valueOrNull ?? [];
    if (trackers.isEmpty) return null;
    final tracker = selectedId == null
        ? trackers.first
        : trackers.firstWhere(
            (t) => t.id == selectedId,
            orElse: () => trackers.first,
          );
    return tracker.vehicleId;
  }));

  if (vehicleId == null) return [];

  // Busca as viagens deste veículo
  try {
    final raw = await convex.query(
      'gt_trips:listByVehicle',
      {'vehicleId': vehicleId},
    );
    if (raw == null || raw is! List) return [];
    
    // Por enquanto, apenas retornamos todas as trips, mas podemos filtrar por data localmente
    // se quisermos manter a navegação por "Hoje / Ontem"
    final trips = raw.map((e) => TripModel.fromMap(e as Map)).toList();
    
    final period = ref.watch(historyPeriodProvider);
    final customDate = ref.watch(customHistoryDateProvider);
    final DateTime referenceDate;
    switch (period) {
      case HistoryPeriod.today:
        referenceDate = DateTime.now();
        break;
      case HistoryPeriod.yesterday:
        referenceDate = DateTime.now().subtract(const Duration(days: 1));
        break;
      case HistoryPeriod.custom:
        if (customDate == null) return [];
        referenceDate = customDate;
        break;
    }
    
    final startOfDay = DateTime(referenceDate.year, referenceDate.month, referenceDate.day, 0, 0, 0).millisecondsSinceEpoch;
    final endOfDay = DateTime(referenceDate.year, referenceDate.month, referenceDate.day, 23, 59, 59, 999).millisecondsSinceEpoch;
    
    final filteredTrips = trips.where((t) => t.startTime >= startOfDay && t.startTime <= endOfDay).toList();
    return filteredTrips;
  } catch (e) {
    print('Erro ao buscar trips: $e');
    return [];
  }
});

// ─────────────────────────────────────────────────────────────────────────────
// vehicleHistoryProvider — FutureProvider que chama gt_history:getVehicleHistory
// É invalidado automaticamente quando o veículo, período ou data customizada mudam.
// ─────────────────────────────────────────────────────────────────────────────
final vehicleHistoryProvider = FutureProvider.autoDispose<List<HistoryPoint>>((ref) async {
  final convex = ref.watch(convexClientProvider);
  final selectedId = ref.watch(selectedTrackerIdProvider);
  final vehicleId = ref.watch(trackingStreamProvider.select((asyncTrackers) {
    final trackers = asyncTrackers.valueOrNull ?? [];
    if (trackers.isEmpty) return null;
    final tracker = selectedId == null
        ? trackers.first
        : trackers.firstWhere(
            (t) => t.id == selectedId,
            orElse: () => trackers.first,
          );
    return tracker.vehicleId;
  }));

  final period = ref.watch(historyPeriodProvider);
  final customDate = ref.watch(customHistoryDateProvider);

  if (vehicleId == null) {
    print('[HistoryProvider] vehicleId nulo ou rastreador não encontrado. Pulando busca de histórico.');
    return [];
  }

  // Calcula o intervalo de tempo baseado no período selecionado
  final DateTime referenceDate;
  switch (period) {
    case HistoryPeriod.today:
      referenceDate = DateTime.now();
      break;
    case HistoryPeriod.yesterday:
      referenceDate = DateTime.now().subtract(const Duration(days: 1));
      break;
    case HistoryPeriod.custom:
      if (customDate == null) return [];
      referenceDate = customDate;
      break;
  }

  final startOfDay = DateTime(
    referenceDate.year,
    referenceDate.month,
    referenceDate.day,
    0, 0, 0,
  );
  final endOfDay = DateTime(
    referenceDate.year,
    referenceDate.month,
    referenceDate.day,
    23, 59, 59, 999,
  );

  try {
    print('[HistoryProvider] Buscando histórico para vehicleId=$vehicleId, período: ${period.label}');
    final selectedTripId = ref.watch(selectedTripIdProvider);

    if (selectedTripId != null) {
      // Busca apenas a rota da viagem específica
      final raw = await convex.query(
        'gt_trips:getTripRoute',
        {'tripId': selectedTripId},
      );
      if (raw == null || raw['route'] is! List) return [];
      final points = (raw['route'] as List).map((e) => HistoryPoint.fromMap(e as Map)).toList();
      return points;
    }

    final raw = await convex.query(
      'gt_history:getVehicleHistory',
      {
        'vehicleId': vehicleId,
        'timestampRange': {
          'start': startOfDay.millisecondsSinceEpoch,
          'end': endOfDay.millisecondsSinceEpoch,
        },
      },
    );

    if (raw == null || raw is! List) return [];
    final points = raw.map((e) => HistoryPoint.fromMap(e as Map)).toList();
    print('[HistoryProvider] Retornados ${points.length} pontos de rota.');
    return points;
  } catch (e) {
    print('[HistoryProvider] Erro ao buscar histórico: $e');
    return [];
  }
});

// ─────────────────────────────────────────────────────────────────────────────
// vehicleStopsProvider — Detecta paradas do veículo via gt_history:getVehicleStops
// Dependências: mesmo vehicleId, period e customDate do historyProvider
// ─────────────────────────────────────────────────────────────────────────────
final vehicleStopsProvider = FutureProvider.autoDispose<List<StopEvent>>((ref) async {
  final convex = ref.watch(convexClientProvider);
  final selectedId = ref.watch(selectedTrackerIdProvider);
  final vehicleId = ref.watch(trackingStreamProvider.select((asyncTrackers) {
    final trackers = asyncTrackers.valueOrNull ?? [];
    if (trackers.isEmpty) return null;
    final tracker = selectedId == null
        ? trackers.first
        : trackers.firstWhere(
            (t) => t.id == selectedId,
            orElse: () => trackers.first,
          );
    return tracker.vehicleId;
  }));

  final period = ref.watch(historyPeriodProvider);
  final customDate = ref.watch(customHistoryDateProvider);

  if (vehicleId == null) return [];

  final DateTime referenceDate;
  switch (period) {
    case HistoryPeriod.today:
      referenceDate = DateTime.now();
      break;
    case HistoryPeriod.yesterday:
      referenceDate = DateTime.now().subtract(const Duration(days: 1));
      break;
    case HistoryPeriod.custom:
      if (customDate == null) return [];
      referenceDate = customDate;
      break;
  }

  final startOfDay = DateTime(referenceDate.year, referenceDate.month, referenceDate.day, 0, 0, 0);
  final endOfDay = DateTime(referenceDate.year, referenceDate.month, referenceDate.day, 23, 59, 59, 999);

  try {
    print('[StopsProvider] Buscando paradas para vehicleId=$vehicleId, período: ${period.label}');
    final raw = await convex.query(
      'gt_history:getVehicleStops',
      {
        'vehicleId': vehicleId,
        'timestampRange': {
          'start': startOfDay.millisecondsSinceEpoch,
          'end': endOfDay.millisecondsSinceEpoch,
        },
      },
    );

    if (raw == null || raw is! List) return [];
    final stops = raw.map((e) => StopEvent.fromMap(e as Map)).toList();
    print('[StopsProvider] Retornadas ${stops.length} paradas detectadas.');
    return stops;
  } catch (e) {
    print('[StopsProvider] Erro ao buscar paradas: $e');
    return [];
  }
});

// Cache global em memória para guardar endereços já geocodificados por coordenada arredondada
final Map<String, String> _geocodeCache = {};

// Provider para geocodificação reversa usando API do Nominatim com cache
final geocodeProvider = FutureProvider.family.autoDispose<String, ({double latitude, double longitude})>((ref, pos) async {
  if (pos.latitude == 0.0 && pos.longitude == 0.0) {
    return 'Sem sinal GPS';
  }

  // Coordenadas arredondadas para 4 casas decimais (~11m de precisão) para chave do cache
  final roundedLatStr = pos.latitude.toStringAsFixed(4);
  final roundedLngStr = pos.longitude.toStringAsFixed(4);
  final cacheKey = '$roundedLatStr,$roundedLngStr';

  // 2. Verifica se já está no cache local
  if (_geocodeCache.containsKey(cacheKey)) {
    return _geocodeCache[cacheKey]!;
  }

  // 3. Faz a geocodificação reversa
  try {
    final url = Uri.parse(
      'https://nominatim.openstreetmap.org/reverse?format=json&lat=${pos.latitude}&lon=${pos.longitude}&zoom=18&addressdetails=1'
    );
    final response = await http.get(url, headers: {
      'User-Agent': 'SentinelaGPS/1.0 (Flutter App)',
      'Accept-Language': 'pt-BR',
    });

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final address = data['address'];
      if (address != null) {
        final road = address['road'] ?? address['pedestrian'] ?? address['suburb'] ?? address['neighbourhood'] ?? '';
        final houseNumber = address['house_number'] ?? '';
        final city = address['city'] ?? address['town'] ?? address['village'] ?? address['municipality'] ?? '';
        final state = address['state'] ?? '';

        if (road.isNotEmpty) {
          final formatted = houseNumber.isNotEmpty 
              ? '$road, $houseNumber - $city, $state'
              : '$road - $city, $state';
          _geocodeCache[cacheKey] = formatted;
          return formatted;
        }
      }
      
      final displayName = data['display_name'];
      if (displayName != null) {
        final String displayNameStr = displayName as String;
        _geocodeCache[cacheKey] = displayNameStr;
        return displayNameStr;
      }
    }
  } catch (e) {
    print('[GeocodeProvider] Erro ao geocodificar: $e');
  }

  return 'Endereço não disponível';
});

// Provider para obter a URL da imagem de fundo do local (Static Map do Google)
String buildVehicleStaticMapUrl({
  required double latitude,
  required double longitude,
  int width = 640,
  int height = 320,
  int zoom = 16,
  String mapType = 'roadmap',
}) {
  if (latitude == 0.0 && longitude == 0.0) return '';

  const apiKey = 'AIzaSyBInNJ8moA9_tEXtmh6yGRuZF2iOF24LYg';
  final marker = 'markers=color:0x00f0ff%7C$latitude,$longitude';
  return 'https://maps.googleapis.com/maps/api/staticmap'
      '?size=${width}x$height'
      '&maptype=$mapType'
      '&zoom=$zoom'
      '&$marker'
      '&key=$apiKey';
}

String buildTripStaticMapUrl(
  TripModel trip, {
  int width = 640,
  int height = 320,
  String mapType = 'satellite',
  String pathColor = '0x00f0ff',
}) {
  if (trip.startLatitude == null || trip.startLongitude == null) return '';

  const apiKey = 'AIzaSyBInNJ8moA9_tEXtmh6yGRuZF2iOF24LYg';
  final startMarker = 'markers=color:green%7Clabel:A%7C${trip.startLatitude},${trip.startLongitude}';
  final endMarker = trip.endLatitude != null && trip.endLongitude != null
      ? '&markers=color:red%7Clabel:B%7C${trip.endLatitude},${trip.endLongitude}'
      : '';
  final pathLine = trip.endLatitude != null && trip.endLongitude != null
      ? '&path=color:$pathColor|weight:4|${trip.startLatitude},${trip.startLongitude}|${trip.endLatitude},${trip.endLongitude}'
      : '';

  return 'https://maps.googleapis.com/maps/api/staticmap'
      '?size=${width}x$height'
      '&maptype=$mapType'
      '&$startMarker'
      '$endMarker'
      '$pathLine'
      '&key=$apiKey';
}

final latestVehicleTripProvider = FutureProvider.autoDispose<TripModel?>((ref) async {
  final convex = ref.watch(convexClientProvider);
  final selectedId = ref.watch(selectedTrackerIdProvider);
  final vehicleId = ref.watch(trackingStreamProvider.select((asyncTrackers) {
    final trackers = asyncTrackers.valueOrNull ?? [];
    if (trackers.isEmpty) return null;
    final tracker = selectedId == null
        ? trackers.first
        : trackers.firstWhere(
            (t) => t.id == selectedId,
            orElse: () => trackers.first,
          );
    return tracker.vehicleId;
  }));

  if (vehicleId == null) return null;

  try {
    final raw = await convex.query('gt_trips:listByVehicle', {'vehicleId': vehicleId});
    if (raw == null || raw is! List || raw.isEmpty) return null;

    final trips = raw.map((e) => TripModel.fromMap(e as Map)).toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));

    for (final trip in trips) {
      if (trip.startLatitude != null && trip.startLongitude != null) {
        return trip;
      }
    }
    return trips.first;
  } catch (e) {
    print('[LatestTripProvider] Erro: $e');
    return null;
  }
});

final streetViewImageProvider = FutureProvider.family.autoDispose<String, ({double latitude, double longitude})>((ref, pos) async {
  final url = buildVehicleStaticMapUrl(
    latitude: pos.latitude,
    longitude: pos.longitude,
    mapType: 'satellite',
    zoom: 18,
  );
  if (url.isNotEmpty) return url;
  return 'https://images.unsplash.com/photo-1494522855154-9297ac14b55f?q=80&w=600&auto=format&fit=crop';
});

// Modelo para o resumo diário
class DailySummary {
  final double distance; // em km
  final String usageTime; // ex: "1h 15m"
  final double maxSpeed; // em km/h

  const DailySummary({
    required this.distance,
    required this.usageTime,
    required this.maxSpeed,
  });

  const DailySummary.empty()
      : distance = 0.0,
        usageTime = '0m',
        maxSpeed = 0.0;
}

// Provider que calcula o resumo diário a partir das viagens (trips) do veículo
final dailySummaryProvider = Provider.autoDispose<DailySummary>((ref) {
  final tripsAsync = ref.watch(vehicleTripsProvider);
  
  return tripsAsync.when(
    data: (trips) {
      if (trips.isEmpty) {
        return const DailySummary.empty();
      }

      // 1. Velocidade Máxima e Distância
      double maxSpeed = 0.0;
      double totalDistanceKm = 0.0;
      double totalUsageMinutes = 0.0;

      for (final t in trips) {
        if (t.maxSpeed > maxSpeed) {
          maxSpeed = t.maxSpeed;
        }
        totalDistanceKm += t.distanceKm;
        
        final durationMs = t.endTime != null 
            ? (t.endTime! - t.startTime)
            : (DateTime.now().millisecondsSinceEpoch - t.startTime);
        if (durationMs > 0) {
          totalUsageMinutes += durationMs / (1000 * 60);
        }
      }

      final totalDistanceKmRounded =
          double.parse(totalDistanceKm.toStringAsFixed(1));

      String usageString = '0m';
      if (totalUsageMinutes > 0) {
        final hours = (totalUsageMinutes / 60).floor();
        final minutes = (totalUsageMinutes % 60).round();
        if (hours > 0) {
          usageString = '${hours}h ${minutes}m';
        } else {
          usageString = '${minutes}m';
        }
      }

      return DailySummary(
        distance: totalDistanceKmRounded,
        usageTime: usageString,
        maxSpeed: double.parse(maxSpeed.toStringAsFixed(0)),
      );
    },
    loading: () => const DailySummary.empty(),
    error: (err, stack) => const DailySummary.empty(),
  );
});

// ─────────────────────────────────────────────────────────────────────────────
// Comandos recentes por veículo
// ─────────────────────────────────────────────────────────────────────────────
class CommandModel {
  final String id;
  final String commandType;
  final String status;
  final String? errorMessage;
  final int createdAt;

  const CommandModel({
    required this.id,
    required this.commandType,
    required this.status,
    this.errorMessage,
    required this.createdAt,
  });

  factory CommandModel.fromMap(Map<dynamic, dynamic> map) {
    return CommandModel(
      id: map['_id'] as String? ?? map['id'] as String? ?? '',
      commandType: map['commandType'] as String? ?? map['command_type'] as String? ?? '',
      status: map['status'] as String? ?? 'pending',
      errorMessage: map['errorMessage'] as String? ?? map['error_message'] as String?,
      createdAt: (map['createdAt'] as num?)?.toInt() ??
          (map['created_at'] as DateTime?)?.millisecondsSinceEpoch ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }

  String get label {
    switch (commandType) {
      case 'block_engine':
        return 'Bloquear motor';
      case 'unblock_engine':
        return 'Desbloquear motor';
      case 'request_location':
        return 'Solicitar localização';
      case 'set_interval':
        return 'Intervalo de ping';
      default:
        return commandType;
    }
  }
}

final vehicleCommandsProvider =
    StreamProvider.autoDispose.family<List<CommandModel>, String>((ref, vehicleId) async* {
  final convex = ref.watch(convexClientProvider);

  while (true) {
    List<CommandModel> commands = [];
    try {
      final raw = await convex.query('gt_commands:listByVehicle', {
        'vehicleId': vehicleId,
        'limit': 5,
      });
      if (raw is List) {
        commands = raw.map((e) => CommandModel.fromMap(e as Map)).toList();
      }
    } catch (e) {
      print('[CommandsProvider] Erro: $e');
    }
    yield commands;
    final hasPending = commands.any((c) => c.status == 'pending');
    await Future.delayed(Duration(seconds: hasPending ? 15 : 60));
  }
});

// ─────────────────────────────────────────────────────────────────────────────
// Alertas recentes
// ─────────────────────────────────────────────────────────────────────────────
class AlertModel {
  final String id;
  final String alertType;
  final String message;
  final String severity;
  final int createdAt;

  const AlertModel({
    required this.id,
    required this.alertType,
    required this.message,
    required this.severity,
    required this.createdAt,
  });

  factory AlertModel.fromMap(Map<dynamic, dynamic> map) {
    return AlertModel(
      id: map['_id'] as String? ?? '',
      alertType: map['alertType'] as String? ?? map['alert_type'] as String? ?? '',
      message: map['message'] as String? ?? '',
      severity: map['severity'] as String? ?? 'info',
      createdAt: (map['createdAt'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }
}

final recentAlertsProvider = FutureProvider.autoDispose<List<AlertModel>>((ref) async {
  final convex = ref.watch(convexClientProvider);
  try {
    final raw = await convex.query('gt_alerts:list', {});
    if (raw is! List) return [];
    return raw.take(8).map((e) => AlertModel.fromMap(e as Map)).toList();
  } catch (e) {
    print('[AlertsProvider] Erro: $e');
    return [];
  }
});
