import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';

/// Catálogo de planos do site ImobGrowth (/planos), editado em
/// Triforce › ImobGrowth › Precificação. As classes são mutáveis porque a tela
/// edita um rascunho local; use [ImobPlanCatalog.copy] antes de editar.
///
/// Contrato validado no servidor em `servidor/src/imobgrowth/core.js`
/// (`cleanPlanCatalogInput`).
class ImobPlanCatalog {
  double yearlyDiscount;
  List<ImobPlanRow> rows;
  List<ImobSitePlan> plans;
  List<ImobPlanAddon> addons;

  ImobPlanCatalog({
    this.yearlyDiscount = 0.2,
    List<ImobPlanRow>? rows,
    List<ImobSitePlan>? plans,
    List<ImobPlanAddon>? addons,
  })  : rows = rows ?? [],
        plans = plans ?? [],
        addons = addons ?? [];

  factory ImobPlanCatalog.fromJson(Map<String, dynamic> j) => ImobPlanCatalog(
        yearlyDiscount: (j['yearlyDiscount'] as num?)?.toDouble() ?? 0.2,
        rows: [for (final e in (j['rows'] as List? ?? const [])) ImobPlanRow.fromJson(Map<String, dynamic>.from(e as Map))],
        plans: [for (final e in (j['plans'] as List? ?? const [])) ImobSitePlan.fromJson(Map<String, dynamic>.from(e as Map))],
        addons: [for (final e in (j['addons'] as List? ?? const [])) ImobPlanAddon.fromJson(Map<String, dynamic>.from(e as Map))],
      );

  Map<String, dynamic> toJson() => {
        'version': 1,
        'yearlyDiscount': yearlyDiscount,
        'rows': [for (final r in rows) r.toJson()],
        'plans': [for (final p in plans) p.toJson(rows)],
        'addons': [for (final a in addons) a.toJson()],
      };

  ImobPlanCatalog copy() => ImobPlanCatalog.fromJson(jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>);

  /// Igualdade de conteúdo (para "alterações não salvas/publicadas").
  bool sameAs(ImobPlanCatalog? other) => other != null && jsonEncode(toJson()) == jsonEncode(other.toJson());

  ImobSitePlan? plan(String? id) {
    for (final p in plans) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Gera um id único (slug) a partir de [label] entre os [taken].
  static String uniqueId(String label, Iterable<String> taken, {String fallback = 'item'}) {
    var base = imobSlug(label);
    if (base.isEmpty) base = fallback;
    if (base.length > 50) base = base.substring(0, 50);
    final used = taken.toSet();
    var id = base;
    var n = 2;
    while (used.contains(id)) {
      id = '$base-${n++}';
    }
    return id;
  }
}

/// Linha da tabela de recursos do site. [moduleId] liga a linha a um módulo do Banco de Módulos.
class ImobPlanRow {
  String id;
  String? moduleId;
  String label;

  ImobPlanRow({required this.id, this.moduleId, required this.label});

  factory ImobPlanRow.fromJson(Map<String, dynamic> j) => ImobPlanRow(
        id: '${j['id'] ?? ''}',
        moduleId: _nullable(j['moduleId']),
        label: '${j['label'] ?? ''}',
      );

  Map<String, dynamic> toJson() => {'id': id, 'moduleId': moduleId, 'label': label};
}

/// Valor de uma linha num plano: incluído, não incluído ou incluído com observação.
sealed class ImobPlanValue {
  const ImobPlanValue();
  static ImobPlanValue parse(Object? v) {
    if (v is String && v.trim().isNotEmpty) return ImobPlanNote(v.trim());
    return v == true ? const ImobPlanIncluded() : const ImobPlanExcluded();
  }

  Object toJson();
}

class ImobPlanIncluded extends ImobPlanValue {
  const ImobPlanIncluded();
  @override
  Object toJson() => true;
}

class ImobPlanExcluded extends ImobPlanValue {
  const ImobPlanExcluded();
  @override
  Object toJson() => false;
}

class ImobPlanNote extends ImobPlanValue {
  final String note;
  const ImobPlanNote(this.note);
  @override
  Object toJson() => note;
}

class ImobSitePlan {
  String id;
  String name;
  String audience;
  double monthlyPrice;
  double setupPrice;
  String setupNote;
  bool popular;
  Map<String, ImobPlanValue> items;

  ImobSitePlan({
    required this.id,
    required this.name,
    this.audience = '',
    this.monthlyPrice = 0,
    this.setupPrice = 0,
    this.setupNote = '',
    this.popular = false,
    Map<String, ImobPlanValue>? items,
  }) : items = items ?? {};

  factory ImobSitePlan.fromJson(Map<String, dynamic> j) => ImobSitePlan(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        audience: '${j['audience'] ?? ''}',
        monthlyPrice: (j['monthlyPrice'] as num?)?.toDouble() ?? 0,
        setupPrice: (j['setupPrice'] as num?)?.toDouble() ?? 0,
        setupNote: '${j['setupNote'] ?? ''}',
        popular: j['popular'] == true,
        items: {
          for (final e in (j['items'] as Map? ?? const {}).entries) '${e.key}': ImobPlanValue.parse(e.value),
        },
      );

  ImobPlanValue value(String rowId) => items[rowId] ?? const ImobPlanExcluded();

  /// Só grava as linhas que ainda existem.
  Map<String, dynamic> toJson(List<ImobPlanRow> rows) => {
        'id': id,
        'name': name,
        'audience': audience,
        'monthlyPrice': _money(monthlyPrice),
        'setupPrice': _money(setupPrice),
        'setupNote': setupNote,
        'popular': popular,
        'items': {for (final r in rows) r.id: value(r.id).toJson()},
      };

  /// Valor mensal exibido no site para o ciclo anual (arredondado como no site).
  double yearlyPerMonth(double discount) => (monthlyPrice * (1 - discount)).roundToDouble();
}

const kImobAddonBillings = {'mensal': 'por mês', 'unico': 'pagamento único', 'consulta': 'sob consulta'};
const kImobAddonIcons = ['globe', 'palette', 'rocket', 'sparkles', 'shield', 'chart', 'users', 'phone'];

class ImobPlanAddon {
  String id;
  String? moduleId;
  String label;
  String description;
  double price;
  String billing;
  String icon;
  String? href;

  ImobPlanAddon({
    required this.id,
    this.moduleId,
    required this.label,
    this.description = '',
    this.price = 0,
    this.billing = 'consulta',
    this.icon = 'sparkles',
    this.href,
  });

  factory ImobPlanAddon.fromJson(Map<String, dynamic> j) => ImobPlanAddon(
        id: '${j['id'] ?? ''}',
        moduleId: _nullable(j['moduleId']),
        label: '${j['label'] ?? ''}',
        description: '${j['description'] ?? ''}',
        price: (j['price'] as num?)?.toDouble() ?? 0,
        billing: kImobAddonBillings.containsKey(j['billing']) ? '${j['billing']}' : 'consulta',
        icon: kImobAddonIcons.contains(j['icon']) ? '${j['icon']}' : 'sparkles',
        href: _nullable(j['href']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'moduleId': moduleId,
        'label': label,
        'description': description,
        'price': _money(price),
        'billing': billing,
        'icon': icon,
        'href': href,
      };
}

/// Estado do catálogo no servidor: rascunho + versão publicada no site.
class ImobPlanCatalogState {
  final ImobPlanCatalog draft;
  final ImobPlanCatalog? published;
  final DateTime? publishedAt;
  final String? publishedBy;

  const ImobPlanCatalogState({required this.draft, this.published, this.publishedAt, this.publishedBy});

  factory ImobPlanCatalogState.fromJson(Map<String, dynamic> j) => ImobPlanCatalogState(
        draft: ImobPlanCatalog.fromJson(Map<String, dynamic>.from(j['draft'] as Map? ?? const {})),
        published: j['published'] is Map ? ImobPlanCatalog.fromJson(Map<String, dynamic>.from(j['published'] as Map)) : null,
        publishedAt: DateTime.tryParse('${j['publishedAt'] ?? ''}')?.toLocal(),
        publishedBy: _nullable(j['publishedBy']),
      );

  bool get hasUnpublished => !draft.sameAs(published);
}

class ImobPlanCatalogRepository {
  final ConvexClient _client;
  ImobPlanCatalogRepository(this._client);

  ImobPlanCatalogState _state(Object? res) => ImobPlanCatalogState.fromJson(Map<String, dynamic>.from(res as Map));

  Future<ImobPlanCatalogState> get() async => _state(await _client.query('imob:adminGetPlanCatalog', {}));

  Future<ImobPlanCatalogState> save(ImobPlanCatalog catalog) async =>
      _state(await _client.mutation('imob:adminSavePlanCatalog', {'catalog': catalog.toJson()}));

  /// Salva e publica no site numa só chamada.
  Future<ImobPlanCatalogState> publish(ImobPlanCatalog catalog) async =>
      _state(await _client.mutation('imob:adminPublishPlanCatalog', {'catalog': catalog.toJson()}));
}

final imobPlanCatalogRepositoryProvider =
    Provider<ImobPlanCatalogRepository>((ref) => ImobPlanCatalogRepository(ref.watch(convexClientProvider)));

final imobPlanCatalogProvider = FutureProvider.autoDispose<ImobPlanCatalogState>(
  (ref) => ref.watch(imobPlanCatalogRepositoryProvider).get(),
);

String imobSlug(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final buf = StringBuffer();
  for (final ch in text.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    buf.write(i >= 0 ? to[i] : ch);
  }
  return buf
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

String? _nullable(Object? v) {
  final s = '${v ?? ''}'.trim();
  return s.isEmpty ? null : s;
}

double _money(double v) => (v * 100).roundToDouble() / 100;
