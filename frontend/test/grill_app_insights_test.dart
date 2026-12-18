import 'package:flutter_test/flutter_test.dart';

import 'package:flow_os/features/grillflow/data/grill_app_insights.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';

final now = DateTime(2026, 12, 18, 12);

GrillRestaurant r(
  String slug, {
  String payment = 'em_dia',
  String? plan,
  double fee = 70,
  int sales = 10,
  double revenue = 1000,
  int menu = 20,
  String? until,
  double creditTotal = 0,
}) =>
    GrillRestaurant(
      slug: slug,
      name: slug,
      payment: payment,
      plan: plan,
      monthlyFee: fee,
      sales30d: sales,
      revenue30d: revenue,
      activeMenuItems: menu,
      accessUntil: until,
      openCreditCount: creditTotal > 0 ? 1 : 0,
      openCreditTotal: creditTotal,
    );

void main() {
  test('appPlanKey: acesso total é premium, o resto é basic', () {
    expect(appPlanKey('GrillOsPlan.allAccess'), 'premium');
    expect(appPlanKey('GrillOsPlan.pdvOnly'), 'basic');
    expect(appPlanKey(null), 'basic');
  });

  test('computeAppRevenue: MRR só de quem está em dia; atrasados viram MRR em risco', () {
    final rev = computeAppRevenue([
      r('a', plan: 'GrillOsPlan.pdvOnly', fee: 70),
      r('b', plan: 'GrillOsPlan.allAccess', fee: 99.9),
      r('c', payment: 'atrasado', fee: 70),
      r('d', payment: 'teste', until: '2026-12-20T12:00:00', fee: 0),
      r('e', payment: 'teste', until: '2027-01-30T12:00:00', fee: 0),
      r('f', payment: 'expirado', fee: 0),
    ], now: now);

    expect(rev.total, 6);
    expect(rev.paying, 2);
    expect(rev.trial, 2);
    expect(rev.late, 1);
    expect(rev.expired, 1);
    expect(rev.mrr, closeTo(169.9, 0.001));
    expect(rev.mrrAtRisk, 70);
    expect(rev.byPlan['premium']!.mrr, closeTo(99.9, 0.001));
    expect(rev.byPlan['basic']!.restaurants, 1);
    expect(rev.trialsEnding.map((e) => e.slug), ['d']);
    expect(rev.paidShare, closeTo(3 / 6, 0.001));
  });

  test('computeAppRevenue sem restaurantes não divide por zero', () {
    final rev = computeAppRevenue(const [], now: now);
    expect(rev.paidShare, 0);
    expect(rev.mrr, 0);
  });

  test('appRisks aponta os sinais de churn e fica vazio para restaurante saudável', () {
    expect(appRisks(r('ok'), now: now), isEmpty);
    expect(appRisks(r('x', payment: 'atrasado'), now: now), contains('pagamento atrasado'));
    expect(appRisks(r('x', payment: 'expirado', sales: 0), now: now), containsAll(['acesso expirado', 'sem vendas em 30 dias']));
    expect(appRisks(r('x', menu: 2), now: now), contains('cardápio com poucos itens'));
    expect(appRisks(r('x', creditTotal: 800, revenue: 1000), now: now), contains('fiado alto'));
    expect(appRisks(r('x', creditTotal: 100, revenue: 1000), now: now), isNot(contains('fiado alto')));
    expect(appRisks(r('x', payment: 'teste', until: '2026-12-19T00:00:00', sales: 0), now: now), contains('teste acaba em breve'));
    // Teste novo ainda sem venda não é "parado".
    expect(appRisks(r('x', payment: 'teste', until: '2027-01-30T00:00:00', sales: 0), now: now), isNot(contains('sem vendas em 30 dias')));
  });

  test('appHealth: bom, atenção e crítico', () {
    final good = computeAppRevenue([r('a'), r('b')], now: now);
    expect(appHealth(revenue: good, openErrors: 0), AppHealth.good);
    expect(appHealth(revenue: good, openErrors: 3), AppHealth.attention);
    expect(appHealth(revenue: good, openErrors: 30), AppHealth.critical);

    final lateOne = computeAppRevenue([r('a'), r('b'), r('c'), r('d'), r('e', payment: 'atrasado')], now: now);
    expect(appHealth(revenue: lateOne, openErrors: 0), AppHealth.attention);

    final lost = computeAppRevenue([r('a'), r('b', payment: 'expirado'), r('c', payment: 'atrasado')], now: now);
    expect(appHealth(revenue: lost, openErrors: 0), AppHealth.critical);

    expect(appHealth(revenue: computeAppRevenue(const [], now: now), openErrors: 0), AppHealth.good);
  });

  test('AppOrg.brandScore conta nome, logo, cores e vídeo configurados', () {
    expect(const AppOrg(slug: 'a', name: 'A', appName: 'A').brandScore, 0);
    final full = AppOrg.fromJson({
      'slug': 'b',
      'name': 'Braga',
      'appName': 'Braga Grill',
      'logoUrl': 'https://x/logo.png',
      'primaryColor': '#112233',
      'loginVideoUrl': 'https://x/v.mp4',
    });
    expect(full.brandScore, 4);
    expect(AppOrg.fromJson({'slug': 'c', 'name': 'C', 'appName': 'C', 'primaryColor': '#ff4500'}).hasCustomColors, isFalse);
  });

  test('appErrorsByDay: 14 dias, do mais antigo ao de hoje, ignora fora da janela', () {
    final logs = [
      AppErrorLog(id: '1', message: 'a', lastSeenAt: DateTime(2026, 12, 18, 9)),
      AppErrorLog(id: '2', message: 'b', lastSeenAt: DateTime(2026, 12, 18, 20)),
      AppErrorLog(id: '3', message: 'c', lastSeenAt: DateTime(2026, 12, 5)),
      AppErrorLog(id: '4', message: 'd', lastSeenAt: DateTime(2026, 11, 1)),
      const AppErrorLog(id: '5', message: 'e'),
    ];
    final days = appErrorsByDay(logs, now: now);
    expect(days, hasLength(14));
    expect(days.first.day, DateTime(2026, 12, 5));
    expect(days.last.day, DateTime(2026, 12, 18));
    expect(days.last.count, 2);
    expect(days.first.count, 1);
    expect(days.fold<int>(0, (s, d) => s + d.count), 3);
  });

  test('AppErrorLog lê o JSON do servidor', () {
    final e = AppErrorLog.fromJson({
      '_id': 'x',
      'message': 'falhou',
      'occurrenceCount': 7,
      'organizationName': 'Braga',
      'lastSeenAt': '2026-12-18T10:00:00Z',
    });
    expect(e.occurrences, 7);
    expect(e.organization, 'Braga');
    expect(e.status, 'open');
  });
}
