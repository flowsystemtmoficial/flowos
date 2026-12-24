import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// Comunidade (imóveis compartilhados entre clientes) e fila de transferência.
// Servidor: servidor/src/imobgrowth/network.js e team.js.

double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
String _str(dynamic v) => v == null ? '' : '$v'.trim();
List<Map<String, dynamic>> _maps(dynamic v) => [for (final e in (v as List? ?? const [])) Map<String, dynamic>.from(e as Map)];

List<String> _photos(dynamic v) {
  var list = v;
  if (list is String) {
    try {
      list = jsonDecode(list);
    } catch (_) {
      return const [];
    }
  }
  return list is List ? [for (final e in list) if ('$e'.isNotEmpty) '$e'] : const [];
}

/// Imóvel de outra imobiliária, como a rede pode ver (sem endereço nem proprietário).
class ImobNetworkProperty {
  final String id;
  final String title;
  final String purpose;
  final String? seasonUnit;
  final String propertyType;
  final double price;
  final double areaM2;
  final int bedrooms;
  final int suites;
  final int bathrooms;
  final int parkingSpots;
  final String neighborhood;
  final String city;
  final String description;
  final List<String> photoUrls;
  final double commissionPercent;
  final String tenantName;
  final String creci;
  final String whatsapp;

  ImobNetworkProperty.fromJson(Map<String, dynamic> j)
      : id = _str(j['_id'] ?? j['id']),
        title = _str(j['title']),
        purpose = _str(j['purpose']),
        seasonUnit = j['seasonUnit'] as String?,
        propertyType = _str(j['propertyType']),
        price = _num(j['price']),
        areaM2 = _num(j['areaM2'] ?? j['areaM_2']),
        bedrooms = _num(j['bedrooms']).toInt(),
        suites = _num(j['suites']).toInt(),
        bathrooms = _num(j['bathrooms']).toInt(),
        parkingSpots = _num(j['parkingSpots']).toInt(),
        neighborhood = _str(j['neighborhood']),
        city = _str(j['city']),
        description = _str(j['description']),
        photoUrls = _photos(j['photoUrls']),
        commissionPercent = _num(j['commissionPercent']),
        tenantName = _str(j['tenantName']),
        creci = [_str(j['creci']), _str(j['creciState'])].where((e) => e.isNotEmpty).join('/'),
        whatsapp = _str(j['whatsapp']);

  String get location => [neighborhood, city].where((e) => e.isNotEmpty).join(' · ');
}

/// Posição de quem está logado na roleta de leads.
typedef ImobQueue = ({bool enabled, int? position, int total});

class ImobNetworkRepository {
  final ConvexClient _client;
  final String? tenantSlug;
  ImobNetworkRepository(this._client, this.tenantSlug);

  Map<String, dynamic> _args([Map<String, dynamic> data = const {}]) => {...data, 'tenantSlug': ?tenantSlug};

  Future<List<ImobNetworkProperty>> network() async =>
      _maps(await _client.query('imob:listNetwork', _args())).map(ImobNetworkProperty.fromJson).toList();

  /// id do imóvel → parceria (%), só dos compartilhados por este cliente.
  Future<Map<String, double>> myShares() async => {
        for (final j in _maps(await _client.query('imob:listMyShares', _args())))
          _str(j['propertyId']): _num(j['commissionPercent']),
      };

  Future<void> setShare(String propertyId, {required bool shared, String? commissionPercent}) => _client.mutation(
      'imob:setShare', _args({'propertyId': propertyId, 'shared': shared, 'commissionPercent': ?commissionPercent}));

  Future<ImobQueue> queue() async {
    final j = Map<String, dynamic>.from(await _client.query('imob:getQueue', _args()) as Map);
    return (
      enabled: j['enabled'] == true,
      position: j['position'] == null ? null : _num(j['position']).toInt(),
      total: _num(j['total']).toInt(),
    );
  }
}

final imobNetworkRepositoryProvider = Provider<ImobNetworkRepository>(
    (ref) => ImobNetworkRepository(ref.watch(convexClientProvider), ref.watch(imobActingTenantSlugProvider)));

final imobNetworkProvider = FutureProvider.autoDispose<List<ImobNetworkProperty>>(
    (ref) => ref.watch(imobNetworkRepositoryProvider).network());

final imobMySharesProvider =
    FutureProvider.autoDispose<Map<String, double>>((ref) => ref.watch(imobNetworkRepositoryProvider).myShares());

/// Falha (ex.: API antiga) faz o bloco sumir.
final imobQueueProvider =
    FutureProvider.autoDispose<ImobQueue>((ref) => ref.watch(imobNetworkRepositoryProvider).queue());
