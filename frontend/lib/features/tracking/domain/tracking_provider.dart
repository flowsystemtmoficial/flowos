import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth/clerk_service.dart';
import '../../../core/services/convex_service.dart';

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
  });

  TrackerModel copyWith({
    double? latitude,
    double? longitude,
    double? speed,
    bool? ignition,
    String? status,
    String? imageUrl,
    String? vehicleId,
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
  final double distance;
  final double maxSpeed;
  final String status;

  TripModel({
    required this.id,
    required this.vehicleId,
    required this.trackerId,
    required this.startTime,
    this.endTime,
    required this.distance,
    required this.maxSpeed,
    required this.status,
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
// Mock locations (emulação caso telemetria esteja vazia)
// ─────────────────────────────────────────────────────────────────────────────
final Map<String, Map<String, dynamic>> mockLocations = {
  "MZJ-4821": {"lat": -23.55052, "lng": -46.633308, "address": "Av. Paulista, 1000"},
  "PKR-1103": {"lat": -23.55202, "lng": -46.635108, "address": "Rua Augusta, 450"},
  "ABT-9944": {"lat": -23.54892, "lng": -46.631208, "address": "Rua Pamplona, 900"},
  "NVX-7712": {"lat": -23.55522, "lng": -46.637508, "address": "Alameda Lorena, 1200"},
  "TRS-5531": {"lat": -23.54602, "lng": -46.628008, "address": "Av. Nove de Julho, 2100"},
};

// ─────────────────────────────────────────────────────────────────────────────
// trackingStreamProvider — stream de rastreadores em tempo real
// ─────────────────────────────────────────────────────────────────────────────
final trackingStreamProvider = StreamProvider.autoDispose<List<TrackerModel>>((ref) async* {
  final isAuth = ref.watch(authStateProvider);

  if (!isAuth) {
    print('[TrackingProvider] Não autenticado. Encerrando stream.');
    yield [];
    return;
  }

  final convexService = ConvexService.instance;
  
  String? email;
  try {
    final contextData = await convexService.query('api:getUserContext', {});
    email = contextData?['user']?['email'] as String?;
  } catch (e) {
    print('[TrackingProvider] Erro ao obter getUserContext: $e');
  }

  print('[TrackingProvider] Stream iniciada para e-mail: $email');

  if (email == null) {
    print('[TrackingProvider] E-mail nulo. Encerrando stream.');
    yield [];
    return;
  }

  yield* convexService
      .watchQuery('gt_trackers:list', {}, interval: const Duration(seconds: 1))
      .asyncMap((trackersData) async {
        print('[TrackingProvider] Recebeu ${trackersData?.length} rastreadores do Convex.');
        if (trackersData == null || trackersData is! List) return <TrackerModel>[];

        print('[TrackingProvider] Buscando veículos em gt_vehicles:list...');
        final List<dynamic> vehiclesData = await convexService.query('gt_vehicles:list', {}) ?? [];
        print('[TrackingProvider] Recebeu ${vehiclesData.length} veículos do Convex.');

        final List<TrackerModel> list = [];

        for (var t in trackersData) {
          final trackerImei = t['imei'] as String? ?? 'Sem IMEI';
          final vehicleId = t['vehicleId'] as String?;

          print('[TrackingProvider] Analisando rastreador IMEI: $trackerImei | vehicleId no rastreador: $vehicleId');

          if (vehicleId == null) {
            print('[TrackingProvider] Pulo: Este rastreador não possui vehicleId vinculado no banco.');
            continue;
          }

          final vehicle = vehiclesData.firstWhere(
            (v) => v['_id'] == vehicleId,
            orElse: () => null,
          );

          if (vehicle == null) {
            print('[TrackingProvider] Pulo: Veículo ID $vehicleId correspondente não encontrado em gt_vehicles:list.');
            continue;
          }

          final client = vehicle['client'] as Map?;
          final clientEmail = client?['email'] as String?;

          print('[TrackingProvider] Veículo encontrado: Placa ${vehicle['plate']}. Dono: ${client?['name']} | E-mail: $clientEmail');

          if (clientEmail != email) {
            print('[TrackingProvider] Pulo: E-mail do dono ($clientEmail) não bate com o do login ($email).');
            continue;
          }

          final plate = vehicle['plate'] as String? ?? 'Sem Placa';
          final mock = mockLocations[plate] ?? {
            'lat': -23.55052,
            'lng': -46.633308,
          };

          final lat = (t['lastLatitude'] as num?)?.toDouble() ?? mock['lat'] as double;
          final lng = (t['lastLongitude'] as num?)?.toDouble() ?? mock['lng'] as double;
          final speed = (t['lastSpeed'] as num?)?.toDouble() ?? 0.0;
          
          // ── Leitura de ignição REAL do banco ─────────────────────────────────
          // CORREÇÃO: Antes usava `speed > 5` como proxy de ignição, o que causava
          // oscilação entre LIGADO/DESLIGADO. Agora lê o valor real enviado pelo
          // rastreador e salvo em `lastIgnition` pelo servidor TCP.
          // Fallback: se o campo ainda não existir (rastreadores antigos), considera
          // ligado se estiver online e com velocidade.
          final bool ignition;
          final rawIgnition = t['lastIgnition'];
          if (rawIgnition != null) {
            ignition = rawIgnition as bool;
          } else {
            // Fallback para rastreadores que ainda não têm o campo no banco
            ignition = t['status'] == 'online' && speed > 2;
          }

          print('[TrackingProvider] SUCESSO: Veículo vinculado e adicionado à lista. Lat: $lat, Lng: $lng');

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
            brand: vehicle['brand'] as String? ?? '',
            vehicleModel: vehicle['model'] as String? ?? '',
            clientEmail: clientEmail ?? '',
            ignition: ignition,
            imageUrl: vehicle['imageUrl'] as String?,
            vehicleId: vehicleId, // ← Campo novo: expõe o ID do veículo
          ));
        }

        print('[TrackingProvider] Concluído. Total filtrado para o mapa: ${list.length} veículos.');
        return list;
      });
});

// ─────────────────────────────────────────────────────────────────────────────
// selectedTrackerIdProvider — ID do rastreador selecionado na UI
// ─────────────────────────────────────────────────────────────────────────────
final selectedTrackerIdProvider = StateProvider<String?>((ref) => null);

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
  final selectedId = ref.watch(selectedTrackerIdProvider);
  final vehicleId = ref.watch(trackingStreamProvider.select((asyncTrackers) {
    final trackers = asyncTrackers.valueOrNull ?? [];
    if (selectedId == null || trackers.isEmpty) return null;
    final tracker = trackers.firstWhere(
      (t) => t.id == selectedId,
      orElse: () => trackers.first,
    );
    return tracker.vehicleId;
  }));

  if (vehicleId == null) return [];

  // Busca as viagens deste veículo
  try {
    final raw = await ConvexService.instance.query(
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
  final selectedId = ref.watch(selectedTrackerIdProvider);
  final vehicleId = ref.watch(trackingStreamProvider.select((asyncTrackers) {
    final trackers = asyncTrackers.valueOrNull ?? [];
    if (selectedId == null || trackers.isEmpty) return null;
    final tracker = trackers.firstWhere(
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
      final raw = await ConvexService.instance.query(
        'gt_trips:getTripRoute',
        {'tripId': selectedTripId},
      );
      if (raw == null || raw['route'] is! List) return [];
      final points = (raw['route'] as List).map((e) => HistoryPoint.fromMap(e as Map)).toList();
      return points;
    }

    final raw = await ConvexService.instance.query(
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
  final selectedId = ref.watch(selectedTrackerIdProvider);
  final vehicleId = ref.watch(trackingStreamProvider.select((asyncTrackers) {
    final trackers = asyncTrackers.valueOrNull ?? [];
    if (selectedId == null || trackers.isEmpty) return null;
    final tracker = trackers.firstWhere(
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
    final raw = await ConvexService.instance.query(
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
