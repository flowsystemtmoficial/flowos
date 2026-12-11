import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:flow_os/core/network/convex_client.dart';

/// URLs públicas do ImobGrowth.
class ImobUrls {
  static const appUrl = 'https://imobgrowth.fgaos.com.br';
  static const catalogBase = 'https://sites.fgaos.com.br/imoveis';

  static String site(ImobTenant t) =>
      (t.customDomain ?? '').isNotEmpty ? 'https://${t.customDomain}' : '$catalogBase/${t.slug}';

  static String property(ImobTenant t, ImobProperty p) => '${site(t)}/${p.slug}';
}

Color imobParseColor(String? hex, {Color fallback = const Color(0xFF0EA5E9)}) {
  final h = (hex ?? '').replaceAll('#', '').trim();
  if (h.length != 6) return fallback;
  final v = int.tryParse(h, radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}

String imobColorHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

String? _s(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty || s == 'null') ? null : s;
}

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

class ImobTenant {
  final String id;
  final String slug;
  final String name;
  final String? ownerName;
  final String? email;
  final String? whatsapp;
  final String? creci;
  final String? creciState;
  final String? city;
  final String? logoUrl;
  final String? primaryColor;
  final String? about;
  final String? customDomain;
  final String status;
  final int propertyCount;
  final int publishedCount;
  final String? loginEmail;

  const ImobTenant({
    required this.id,
    required this.slug,
    required this.name,
    this.ownerName,
    this.email,
    this.whatsapp,
    this.creci,
    this.creciState,
    this.city,
    this.logoUrl,
    this.primaryColor,
    this.about,
    this.customDomain,
    this.status = 'active',
    this.propertyCount = 0,
    this.publishedCount = 0,
    this.loginEmail,
  });

  bool get isActive => status == 'active';
  Color get color => imobParseColor(primaryColor);

  factory ImobTenant.fromJson(Map<String, dynamic> j) => ImobTenant(
        id: '${j['_id'] ?? j['id'] ?? ''}',
        slug: '${j['slug'] ?? ''}',
        name: '${j['name'] ?? ''}',
        ownerName: _s(j['ownerName']),
        email: _s(j['email']),
        whatsapp: _s(j['whatsapp']),
        creci: _s(j['creci']),
        creciState: _s(j['creciState']),
        city: _s(j['city']),
        logoUrl: _s(j['logoUrl']),
        primaryColor: _s(j['primaryColor']),
        about: _s(j['about']),
        customDomain: _s(j['customDomain']),
        status: _s(j['status']) ?? 'active',
        propertyCount: _i(j['propertyCount']),
        publishedCount: _i(j['publishedCount']),
        loginEmail: _s(j['loginEmail']),
      );
}

const kImobPurposes = {'sale': 'Venda', 'rent': 'Aluguel'};
const kImobTypes = {
  'apartment': 'Apartamento',
  'house': 'Casa',
  'condo_house': 'Casa em condomínio',
  'studio': 'Studio / Flat',
  'land': 'Terreno',
  'commercial': 'Comercial',
  'farm': 'Sítio / Fazenda',
  'other': 'Outro',
};
const kImobStatuses = {
  'available': 'Disponível',
  'reserved': 'Reservado',
  'sold': 'Vendido',
  'rented': 'Alugado',
  'hidden': 'Oculto no site',
};

class ImobProperty {
  final String id;
  final String slug;
  final String title;
  final String purpose;
  final String propertyType;
  final String status;
  final double price;
  final double condoFee;
  final double iptu;
  final double areaM2;
  final int bedrooms;
  final int suites;
  final int bathrooms;
  final int parkingSpots;
  final String? neighborhood;
  final String? city;
  final String? state;
  final String? address;
  final String? description;
  final List<String> photoUrls;
  final bool featured;

  const ImobProperty({
    required this.id,
    required this.slug,
    required this.title,
    this.purpose = 'sale',
    this.propertyType = 'apartment',
    this.status = 'available',
    this.price = 0,
    this.condoFee = 0,
    this.iptu = 0,
    this.areaM2 = 0,
    this.bedrooms = 0,
    this.suites = 0,
    this.bathrooms = 0,
    this.parkingSpots = 0,
    this.neighborhood,
    this.city,
    this.state,
    this.address,
    this.description,
    this.photoUrls = const [],
    this.featured = false,
  });

  String? get cover => photoUrls.isEmpty ? null : photoUrls.first;
  String get location => [neighborhood, city].whereType<String>().where((e) => e.isNotEmpty).join(' · ');

  factory ImobProperty.fromJson(Map<String, dynamic> j) {
    var photos = j['photoUrls'];
    if (photos is String) {
      try {
        photos = jsonDecode(photos);
      } catch (_) {
        photos = const [];
      }
    }
    return ImobProperty(
      id: '${j['_id'] ?? j['id'] ?? ''}',
      slug: '${j['slug'] ?? ''}',
      title: '${j['title'] ?? ''}',
      purpose: _s(j['purpose']) ?? 'sale',
      propertyType: _s(j['propertyType']) ?? 'apartment',
      status: _s(j['status']) ?? 'available',
      price: _d(j['price']),
      condoFee: _d(j['condoFee']),
      iptu: _d(j['iptu']),
      areaM2: _d(j['areaM2']),
      bedrooms: _i(j['bedrooms']),
      suites: _i(j['suites']),
      bathrooms: _i(j['bathrooms']),
      parkingSpots: _i(j['parkingSpots']),
      neighborhood: _s(j['neighborhood']),
      city: _s(j['city']),
      state: _s(j['state']),
      address: _s(j['address']),
      description: _s(j['description']),
      photoUrls: photos is List ? photos.map((e) => '$e').where((e) => e.isNotEmpty).toList() : const [],
      featured: j['featured'] == true,
    );
  }
}

String imobBrl(double v) {
  final parts = v.toStringAsFixed(0).split('');
  final buf = StringBuffer();
  for (var i = 0; i < parts.length; i++) {
    if (i > 0 && (parts.length - i) % 3 == 0) buf.write('.');
    buf.write(parts[i]);
  }
  return 'R\$ $buf';
}

/// Acesso à API do ImobGrowth (Convex-emu). [tenantSlug] permite ao admin agir em nome de um cliente.
class ImobGrowthRepository {
  final ConvexClient _client;
  ImobGrowthRepository(this._client);

  Map<String, dynamic> _t(String? tenantSlug, [Map<String, dynamic> args = const {}]) => {
        ...args,
        'tenantSlug': ?tenantSlug,
      };

  // ── Admin (Triforce) ──
  Future<List<ImobTenant>> adminListTenants() async {
    final res = await _client.query('imob:adminListTenants', {});
    return [for (final e in (res as List? ?? const [])) ImobTenant.fromJson(Map<String, dynamic>.from(e as Map))];
  }

  Future<ImobTenant> adminGetTenant(String id) async {
    final res = await _client.query('imob:adminGetTenant', {'id': id});
    return ImobTenant.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobTenant> adminCreateTenant(Map<String, dynamic> data) async {
    final res = await _client.mutation('imob:adminCreateTenant', data);
    return ImobTenant.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobTenant> adminUpdateTenant(String id, Map<String, dynamic> data) async {
    final res = await _client.mutation('imob:adminUpdateTenant', {...data, 'id': id});
    return ImobTenant.fromJson(Map<String, dynamic>.from(res as Map));
  }

  // ── Tenant (app do corretor) ──
  Future<ImobTenant> getMyTenant({String? tenantSlug}) async {
    final res = await _client.query('imob:getMyTenant', _t(tenantSlug));
    return ImobTenant.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobTenant> updateMyTenant(Map<String, dynamic> data, {String? tenantSlug}) async {
    final res = await _client.mutation('imob:updateMyTenant', _t(tenantSlug, data));
    return ImobTenant.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<List<ImobProperty>> listProperties({String? tenantSlug}) async {
    final res = await _client.query('imob:listProperties', _t(tenantSlug));
    return [for (final e in (res as List? ?? const [])) ImobProperty.fromJson(Map<String, dynamic>.from(e as Map))];
  }

  Future<ImobProperty> saveProperty(Map<String, dynamic> data, {String? id, String? tenantSlug}) async {
    final res = id == null
        ? await _client.mutation('imob:createProperty', _t(tenantSlug, data))
        : await _client.mutation('imob:updateProperty', _t(tenantSlug, {...data, 'id': id}));
    return ImobProperty.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> deleteProperty(String id, {String? tenantSlug}) =>
      _client.mutation('imob:deleteProperty', _t(tenantSlug, {'id': id}));

  Future<void> reorderProperties(List<String> ids, {String? tenantSlug}) =>
      _client.mutation('imob:reorderProperties', _t(tenantSlug, {'ids': ids}));

  /// Envia uma imagem e devolve a URL pública (`/uploads/<id>`).
  Future<String> uploadImage(Uint8List bytes, String fileName) async {
    final postUrl = '${await _client.mutation('auth:generateUploadUrl', {})}';
    final ext = fileName.split('.').last.toLowerCase();
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => 'image/jpeg',
    };
    final response = await http.post(Uri.parse(postUrl), headers: {'Content-Type': contentType}, body: bytes);
    if (response.statusCode != 200) throw Exception('Erro ao enviar a imagem.');
    final storageId = jsonDecode(response.body)['storageId'] as String;
    final base = postUrl.replaceFirst(RegExp(r'/api/convex_upload/?$'), '');
    return '$base/uploads/$storageId';
  }
}

final imobGrowthRepositoryProvider =
    Provider<ImobGrowthRepository>((ref) => ImobGrowthRepository(ref.watch(convexClientProvider)));

final imobAdminTenantsProvider =
    FutureProvider.autoDispose<List<ImobTenant>>((ref) => ref.watch(imobGrowthRepositoryProvider).adminListTenants());

/// Slug do tenant que o admin está "gerenciando" dentro do app (null = o próprio usuário logado).
final imobActingTenantSlugProvider = StateProvider<String?>((ref) => null);

final imobMyTenantProvider = FutureProvider.autoDispose<ImobTenant>((ref) {
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getMyTenant(tenantSlug: slug);
});

final imobPropertiesProvider = FutureProvider.autoDispose<List<ImobProperty>>((ref) {
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).listProperties(tenantSlug: slug);
});
