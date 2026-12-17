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
    );
  }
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
