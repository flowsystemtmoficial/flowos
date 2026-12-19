import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';

/// Restaurante cliente do Growth Restaurante = uma organização GrillFlow.
/// Vem de `grill:adminListRestaurants` (só admin da plataforma).
class GrillRestaurant {
  final String slug;
  final String name;
  final String? appName;
  final String? createdAt;
  final String? plan;
  final double monthlyFee;
  final String? accessUntil;

  /// em_dia | atrasado | teste | expirado
  final String payment;
  final int sales30d;
  final double revenue30d;
  final double averageTicket;
  final String? lastSaleAt;
  final int activeMenuItems;
  final int activeCustomers;
  final int openCreditCount;
  final double openCreditTotal;

  /// Suspenso pelo admin da plataforma (app bloqueado).
  final bool suspended;

  const GrillRestaurant({
    required this.slug,
    required this.name,
    this.appName,
    this.createdAt,
    this.plan,
    this.monthlyFee = 0,
    this.accessUntil,
    this.payment = 'expirado',
    this.sales30d = 0,
    this.revenue30d = 0,
    this.averageTicket = 0,
    this.lastSaleAt,
    this.activeMenuItems = 0,
    this.activeCustomers = 0,
    this.openCreditCount = 0,
    this.openCreditTotal = 0,
    this.suspended = false,
  });

  bool get isPaying => payment == 'em_dia';
  bool get isLate => payment == 'atrasado';
  bool get isTrial => payment == 'teste';

  /// Sem nenhuma venda fechada nos últimos 30 dias: risco de churn.
  bool get isIdle => sales30d == 0;

  String get displayName => (appName ?? '').trim().isNotEmpty ? appName!.trim() : name;

  factory GrillRestaurant.fromJson(Map<String, dynamic> j) {
    final credit = j['fiadoEmAberto'];
    return GrillRestaurant(
      slug: (j['slug'] ?? '').toString(),
      name: (j['nome'] ?? j['slug'] ?? '').toString(),
      appName: j['appName']?.toString(),
      createdAt: j['criadoEm']?.toString(),
      plan: j['plano']?.toString(),
      monthlyFee: _num(j['mensalidade']),
      accessUntil: j['acessoAte']?.toString(),
      payment: (j['pagamento'] ?? 'expirado').toString(),
      sales30d: _num(j['vendas30d']).toInt(),
      revenue30d: _num(j['receita30d']),
      averageTicket: _num(j['ticketMedio']),
      lastSaleAt: j['ultimaVenda']?.toString(),
      activeMenuItems: _num(j['itensCardapioAtivos']).toInt(),
      activeCustomers: _num(j['clientesAtivos']).toInt(),
      openCreditCount: credit is Map ? _num(credit['qtd']).toInt() : 0,
      openCreditTotal: credit is Map ? _num(credit['total']) : 0,
      suspended: j['suspenso'] == true,
    );
  }
}

/// Nome amigável do plano gravado em `auth_users.grill_os_plan`.
String grillPlanLabel(String? planEnum) => switch (planEnum) {
      'GrillOsPlan.pdvOnly' => 'PDV Básico',
      'GrillOsPlan.allAccess' => 'All Access',
      final String p when p.trim().isNotEmpty => p.trim(),
      _ => 'GrillFlow',
    };

class GrillPlanOption {
  final String key;
  final String value;
  final double price;
  const GrillPlanOption({required this.key, required this.value, required this.price});

  String get label => grillPlanLabel(value);
}

/// Cliente do Growth Restaurante em detalhe (`grill:adminGetRestaurant`): base da tela Gerenciar.
class GrillRestaurantDetail {
  final GrillRestaurant summary;
  final bool suspended;
  final String logoUrl;
  final String loginVideoUrl;
  final String primaryColor;
  final String secondaryColor;
  final String whatsapp;
  final String city;
  final String? loginEmail;
  final String planEnum;
  final String? accessUntil;
  final double tablePrice;

  /// null = usa o valor de tabela do plano.
  final double? monthlyFee;
  final double? setupFee;
  final int? billingDay;
  final String billingNotes;

  /// null = automático (calculado pelas faturas e pela validade do acesso).
  final String? paymentOverride;
  final List<GrillPlanOption> planOptions;

  const GrillRestaurantDetail({
    required this.summary,
    this.suspended = false,
    this.logoUrl = '',
    this.loginVideoUrl = '',
    this.primaryColor = '#FF4500',
    this.secondaryColor = '#FFB300',
    this.whatsapp = '',
    this.city = '',
    this.loginEmail,
    this.planEnum = 'GrillOsPlan.pdvOnly',
    this.accessUntil,
    this.tablePrice = 0,
    this.monthlyFee,
    this.setupFee,
    this.billingDay,
    this.billingNotes = '',
    this.paymentOverride,
    this.planOptions = const [],
  });

  factory GrillRestaurantDetail.fromJson(Map<String, dynamic> j) {
    final b = Map<String, dynamic>.from((j['billing'] as Map?) ?? const {});
    double? opt(Object? v) => v == null ? null : _num(v);
    return GrillRestaurantDetail(
      summary: GrillRestaurant.fromJson(j),
      suspended: '${j['status'] ?? 'active'}' == 'suspended',
      logoUrl: '${j['logoUrl'] ?? ''}',
      loginVideoUrl: '${j['loginVideoUrl'] ?? ''}',
      primaryColor: '${j['primaryColor'] ?? '#FF4500'}',
      secondaryColor: '${j['secondaryColor'] ?? '#FFB300'}',
      whatsapp: '${j['whatsapp'] ?? ''}',
      city: '${j['city'] ?? ''}',
      loginEmail: j['loginEmail']?.toString(),
      planEnum: '${j['planEnum'] ?? 'GrillOsPlan.pdvOnly'}',
      accessUntil: j['acessoAte']?.toString(),
      tablePrice: _num(j['tablePrice']),
      monthlyFee: opt(b['monthlyFee']),
      setupFee: opt(b['setupFee']),
      billingDay: b['billingDay'] == null ? null : _num(b['billingDay']).toInt(),
      billingNotes: '${b['notes'] ?? ''}',
      paymentOverride: b['paymentOverride']?.toString(),
      planOptions: [
        for (final p in (j['planOptions'] as List? ?? const []))
          GrillPlanOption(
            key: '${(p as Map)['key']}',
            value: '${p['value']}',
            price: _num(p['price']),
          ),
      ],
    );
  }
}

/// Detalhe de um restaurante para a tela Gerenciar (só admin da plataforma).
final grillRestaurantDetailProvider = FutureProvider.autoDispose.family<GrillRestaurantDetail, String>((ref, slug) async {
  final res = await ref.watch(convexClientProvider).query('grill:adminGetRestaurant', {'slug': slug});
  return GrillRestaurantDetail.fromJson(Map<String, dynamic>.from(res as Map));
});

/// Grava só os campos enviados em [fields] e devolve o restaurante atualizado.
Future<GrillRestaurantDetail> grillAdminUpdateRestaurant(
  WidgetRef ref,
  String slug,
  Map<String, dynamic> fields,
) async {
  final res = await ref.read(convexClientProvider).mutation('grill:adminUpdateRestaurant', {'slug': slug, ...fields});
  return GrillRestaurantDetail.fromJson(Map<String, dynamic>.from(res as Map));
}

class GrillOperationSummary {
  final int total;
  final int paying;
  final int trial;
  final int late;
  final int expired;
  final double mrr;
  final int sales30d;
  final double clientsRevenue30d;
  final int idle30d;

  const GrillOperationSummary({
    this.total = 0,
    this.paying = 0,
    this.trial = 0,
    this.late = 0,
    this.expired = 0,
    this.mrr = 0,
    this.sales30d = 0,
    this.clientsRevenue30d = 0,
    this.idle30d = 0,
  });

  factory GrillOperationSummary.fromJson(Map<String, dynamic> j) => GrillOperationSummary(
        total: _num(j['restaurantesTotal']).toInt(),
        paying: _num(j['restaurantesPagantes']).toInt(),
        trial: _num(j['emTeste']).toInt(),
        late: _num(j['atrasados']).toInt(),
        expired: _num(j['expirados']).toInt(),
        mrr: _num(j['mrr']),
        sales30d: _num(j['vendas30d']).toInt(),
        clientsRevenue30d: _num(j['receitaDosClientes30d']),
        idle30d: _num(j['semVender30d']).toInt(),
      );
}

class GrillOperation {
  final GrillOperationSummary summary;
  final List<GrillRestaurant> restaurants;

  const GrillOperation({this.summary = const GrillOperationSummary(), this.restaurants = const []});

  factory GrillOperation.fromJson(Map<String, dynamic> j) => GrillOperation(
        summary: GrillOperationSummary.fromJson(Map<String, dynamic>.from((j['resumo'] as Map?) ?? const {})),
        restaurants: [
          for (final e in (j['restaurantes'] as List? ?? const []))
            GrillRestaurant.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
      );
}

double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

/// Operação real do GrillFlow vista pelo Growth Restaurante (clientes, MRR, vendas).
final grillOperationProvider = FutureProvider.autoDispose<GrillOperation>((ref) async {
  final res = await ref.watch(convexClientProvider).query('grill:adminListRestaurants', {});
  return GrillOperation.fromJson(Map<String, dynamic>.from((res as Map?) ?? const {}));
});
