import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth/auth_service.dart';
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
  final double? startLatitude;
  final double? startLongitude;
  final double? endLatitude;
  final double? endLongitude;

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

  final currentUser = ref.watch(currentUserProvider);
  final userEmail = currentUser?.email.toLowerCase().trim() ?? '';
  final isAssis = userEmail == 'franciscoassis@gmail.com';

  final convex = ref.watch(convexClientProvider);
  
  // Debug para confirmar a URL no momento da consulta
  print('[TrackingProvider] Iniciando stream. Conectado ao banco: ${convex.url}');
  
  yield* convex
      .watchQuery('gt_trackers:list', {}, interval: const Duration(seconds: 10))
      .asyncMap((trackersData) async {
        print('[TrackingProvider] Recebeu ${trackersData?.length} rastreadores do Convex.');
        if (trackersData == null || trackersData is! List) return <TrackerModel>[];

        final List<TrackerModel> list = [];

        for (var t in trackersData) {
          final trackerImei = t['imei'] as String? ?? 'Sem IMEI';
          final vehicle = t['vehicle'];

          final client = vehicle?['client'] as Map?;
          final clientEmail = client?['email'] as String? ?? '';
          
          if (isAssis && clientEmail.toLowerCase().trim() != userEmail) {
            continue;
          }
          final plate = vehicle?['plate'] as String? ?? 'Sem Veículo';
          final brand = vehicle?['brand'] as String? ?? 'Desconhecida';
          final vehicleModel = vehicle?['model'] as String? ?? 'Desconhecido';
          final vehicleId = vehicle?['_id'] as String?;

          double lat = -23.55052; // Default (São Paulo)
          double lng = -46.633308;

          final rawLat = t['lastLatitude'];
          final rawLng = t['lastLongitude'];

          if (rawLat != null && rawLng != null) {
            lat = (rawLat as num).toDouble();
            lng = (rawLng as num).toDouble();
          } else {
            // Tenta fallback do mock se houver
            final mock = mockLocations[plate];
            if (mock != null) {
              lat = (mock['lat'] as num).toDouble();
              lng = (mock['lng'] as num).toDouble();
            } else {
              print('[TrackingProvider] IMEI $trackerImei sem coordenadas e sem mock. Usando default.');
            }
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
          ));
        }

        print('[TrackingProvider] Concluído. Total filtrado para o mapa: ${list.length} veículos.');
        return list;
      });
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
  // 1. Verifica se a coordenada está muito próxima de algum mock
  for (var entry in mockLocations.entries) {
    final mockLat = entry.value['lat'] as double;
    final mockLng = entry.value['lng'] as double;
    final diffLat = (pos.latitude - mockLat).abs();
    final diffLng = (pos.longitude - mockLng).abs();
    if (diffLat < 0.0001 && diffLng < 0.0001) {
      return entry.value['address'] as String;
    }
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

// Provider para obter a URL da imagem de fundo do local (Street View ou Static Map do Google)
final streetViewImageProvider = FutureProvider.family.autoDispose<String, ({double latitude, double longitude})>((ref, pos) async {
  const apiKey = 'AIzaSyDMd6E1EffyWCQG9lCOrnRxI3hB_r5WzSA';
  
  if (pos.latitude == 0.0 && pos.longitude == 0.0) {
    return 'https://images.unsplash.com/photo-1494522855154-9297ac14b55f?q=80&w=600&auto=format&fit=crop';
  }

  try {
    // 1. Consulta metadados do Street View para ver se há imagem disponível
    final metaUrl = Uri.parse('https://maps.googleapis.com/maps/api/streetview/metadata?location=${pos.latitude},${pos.longitude}&key=$apiKey');
    final response = await http.get(metaUrl);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['status'] == 'OK') {
        // Há Street View disponível! Retorna a imagem do Street View
        return 'https://maps.googleapis.com/maps/api/streetview?size=600x400&location=${pos.latitude},${pos.longitude}&fov=90&key=$apiKey';
      }
    }
  } catch (e) {
    print('[StreetViewImageProvider] Erro ao buscar metadados: $e');
  }

  // 2. Fallback: Se não houver Street View, usa a API de mapa estático (Static Maps)
  return 'https://maps.googleapis.com/maps/api/staticmap?center=${pos.latitude},${pos.longitude}&zoom=17&size=600x400&maptype=roadmap&markers=color:red%7C${pos.latitude},${pos.longitude}&key=$apiKey';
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
      double totalDistanceMeters = 0.0;
      double totalUsageMinutes = 0.0;

      for (final t in trips) {
        if (t.maxSpeed > maxSpeed) {
          maxSpeed = t.maxSpeed;
        }
        totalDistanceMeters += t.distance;
        
        final durationMs = t.endTime != null 
            ? (t.endTime! - t.startTime)
            : (DateTime.now().millisecondsSinceEpoch - t.startTime);
        if (durationMs > 0) {
          totalUsageMinutes += durationMs / (1000 * 60);
        }
      }

      final totalDistanceKm = totalDistanceMeters / 1000.0;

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
        distance: double.parse(totalDistanceKm.toStringAsFixed(1)),
        usageTime: usageString,
        maxSpeed: double.parse(maxSpeed.toStringAsFixed(0)),
      );
    },
    loading: () => const DailySummary.empty(),
    error: (err, stack) => const DailySummary.empty(),
  );
});
