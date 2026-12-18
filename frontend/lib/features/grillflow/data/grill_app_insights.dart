import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';

/// Dados e análises da tela Growth Restaurante App (Triforce): o app GrillFlow em Flutter visto como
/// produto: receita, uso por restaurante, erros reportados pelo app e white label.
/// Receita e uso vêm de [grillOperationProvider]; erros de `app_errors:*`; marca de `grill:listOrganizations`.

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

// ─── Marca (white label) ─────────────────────────────────────────────────────

const _kDefaultPrimary = '#FF4500';
const _kDefaultSecondary = '#FFB300';

/// Organização GrillFlow com os campos de white label (`grill:listOrganizations`).
class AppOrg {
  final String slug;
  final String name;
  final String appName;
  final String logoUrl;
  final String primaryColor;
  final String secondaryColor;
  final String packageId;
  final String versionName;
  final int versionCode;
  final String loginVideoUrl;

  const AppOrg({
    required this.slug,
    required this.name,
    this.appName = '',
    this.logoUrl = '',
    this.primaryColor = _kDefaultPrimary,
    this.secondaryColor = _kDefaultSecondary,
    this.packageId = '',
    this.versionName = '1.0.0',
    this.versionCode = 1,
    this.loginVideoUrl = '',
  });

  bool get hasCustomName =>
      appName.trim().isNotEmpty && appName.trim() != name.trim();
  bool get hasLogo => logoUrl.trim().isNotEmpty;
  bool get hasCustomColors =>
      primaryColor.toUpperCase() != _kDefaultPrimary ||
      secondaryColor.toUpperCase() != _kDefaultSecondary;
  bool get hasLoginVideo => loginVideoUrl.trim().isNotEmpty;

  /// Itens de marca configurados (0 a 4): nome, logo, cores e vídeo de login.
  int get brandScore => [
    hasCustomName,
    hasLogo,
    hasCustomColors,
    hasLoginVideo,
  ].where((b) => b).length;

  factory AppOrg.fromJson(Map<String, dynamic> j) => AppOrg(
    slug: '${j['slug'] ?? ''}',
    name: '${j['name'] ?? j['slug'] ?? ''}',
    appName: '${j['appName'] ?? ''}',
    logoUrl: '${j['logoUrl'] ?? ''}',
    primaryColor: '${j['primaryColor'] ?? _kDefaultPrimary}',
    secondaryColor: '${j['secondaryColor'] ?? _kDefaultSecondary}',
    packageId: '${j['packageId'] ?? ''}',
    versionName: '${j['versionName'] ?? '1.0.0'}',
    versionCode: _int(j['versionCode']),
    loginVideoUrl: '${j['loginVideoUrl'] ?? ''}',
  );
}

final grillAppOrgsProvider = FutureProvider.autoDispose<List<AppOrg>>((
  ref,
) async {
  final res = await ref
      .watch(convexClientProvider)
      .query('grill:listOrganizations', {});
  return [
    for (final e in (res as List? ?? const []))
      AppOrg.fromJson(Map<String, dynamic>.from(e as Map)),
  ];
});

// ─── Erros do app ────────────────────────────────────────────────────────────

class AppErrorLog {
  final String id;
  final String message;
  final String errorType;
  final int occurrences;
  final String status;
  final String? organization;
  final String? route;
  final String? appVersion;
  final String? platform;
  final DateTime? lastSeenAt;
  final DateTime? createdAt;

  const AppErrorLog({
    required this.id,
    required this.message,
    this.errorType = '',
    this.occurrences = 1,
    this.status = 'open',
    this.organization,
    this.route,
    this.appVersion,
    this.platform,
    this.lastSeenAt,
    this.createdAt,
  });

  factory AppErrorLog.fromJson(Map<String, dynamic> j) => AppErrorLog(
    id: '${j['_id'] ?? ''}',
    message: '${j['message'] ?? ''}',
    errorType: '${j['errorType'] ?? ''}',
    occurrences: _int(j['occurrenceCount']).clamp(1, 1 << 30),
    status: '${j['status'] ?? 'open'}',
    organization: j['organizationName'] as String?,
    route: j['currentRoute'] as String?,
    appVersion: j['appVersion'] as String?,
    platform: j['platform'] as String?,
    lastSeenAt: _date(j['lastSeenAt']),
    createdAt: _date(j['createdAt']),
  );
}

/// Erros abertos reportados pelo app GrillFlow (source_app = grillflow), os mais frequentes primeiro.
final grillAppErrorsProvider = FutureProvider.autoDispose<List<AppErrorLog>>((
  ref,
) async {
  final res = await ref.watch(convexClientProvider).query('app_errors:list', {
    'status': 'open',
    'sourceApp': 'grillflow',
    'sort': 'count',
    'limit': 200,
  });
  return [
    for (final e in (res as List? ?? const []))
      AppErrorLog.fromJson(Map<String, dynamic>.from(e as Map)),
  ];
});

/// Pilha de chamadas de um erro (carregada ao expandir). Nulo se não houver.
final grillAppErrorStackProvider = FutureProvider.autoDispose
    .family<String?, String>((ref, id) async {
      final res = await ref.watch(convexClientProvider).query(
        'app_errors:get',
        {'id': id},
      );
      final stack = (res as Map?)?['stack'];
      return stack == null || '$stack'.trim().isEmpty ? null : '$stack';
    });

/// Quantos erros (grupos) tiveram a última ocorrência em cada um dos últimos [days] dias, do mais antigo ao de hoje.
List<({DateTime day, int count})> appErrorsByDay(
  List<AppErrorLog> logs, {
  int days = 14,
  DateTime? now,
}) {
  final today = DateTime(
    (now ?? DateTime.now()).year,
    (now ?? DateTime.now()).month,
    (now ?? DateTime.now()).day,
  );
  final buckets = <DateTime, int>{
    for (var i = days - 1; i >= 0; i--) today.subtract(Duration(days: i)): 0,
  };
  for (final l in logs) {
    final at = l.lastSeenAt;
    if (at == null) continue;
    final d = DateTime(at.year, at.month, at.day);
    if (buckets.containsKey(d)) buckets[d] = buckets[d]! + 1;
  }
  return [for (final e in buckets.entries) (day: e.key, count: e.value)];
}

// ─── Receita e funil ─────────────────────────────────────────────────────────

/// Plano do restaurante: `premium` (acesso total) ou `basic` (só PDV). Valores de `auth_users.grill_os_plan`.
String appPlanKey(String? plan) =>
    (plan ?? '').contains('allAccess') ? 'premium' : 'basic';

class AppPlanStat {
  final int restaurants;
  final double mrr;
  const AppPlanStat(this.restaurants, this.mrr);
}

class AppRevenue {
  final int total;
  final int paying;
  final int trial;
  final int late;
  final int expired;
  final double mrr;

  /// Mensalidade dos restaurantes atrasados: receita que some se não renovarem.
  final double mrrAtRisk;

  /// Pagantes em dia por plano.
  final Map<String, AppPlanStat> byPlan;

  /// Restaurantes em teste cujo acesso acaba em até 3 dias.
  final List<GrillRestaurant> trialsEnding;

  const AppRevenue({
    this.total = 0,
    this.paying = 0,
    this.trial = 0,
    this.late = 0,
    this.expired = 0,
    this.mrr = 0,
    this.mrrAtRisk = 0,
    this.byPlan = const {},
    this.trialsEnding = const [],
  });

  /// Quem já pagou alguma vez (em dia ou atrasado) sobre o total cadastrado. 0 sem restaurantes.
  double get paidShare => total == 0 ? 0 : (paying + late) / total;
}

AppRevenue computeAppRevenue(
  List<GrillRestaurant> restaurants, {
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  var mrr = 0.0, atRisk = 0.0;
  final byPlan = <String, ({int n, double mrr})>{};
  final ending = <GrillRestaurant>[];
  for (final r in restaurants) {
    if (r.isPaying) {
      mrr += r.monthlyFee;
      final k = appPlanKey(r.plan);
      final cur = byPlan[k] ?? (n: 0, mrr: 0.0);
      byPlan[k] = (n: cur.n + 1, mrr: cur.mrr + r.monthlyFee);
    } else if (r.isLate) {
      atRisk += r.monthlyFee;
    } else if (r.isTrial) {
      final until = DateTime.tryParse(r.accessUntil ?? '');
      if (until != null && until.difference(t) <= const Duration(days: 3))
        ending.add(r);
    }
  }
  return AppRevenue(
    total: restaurants.length,
    paying: restaurants.where((r) => r.isPaying).length,
    trial: restaurants.where((r) => r.isTrial).length,
    late: restaurants.where((r) => r.isLate).length,
    expired: restaurants.where((r) => r.payment == 'expirado').length,
    mrr: mrr,
    mrrAtRisk: atRisk,
    byPlan: {
      for (final e in byPlan.entries)
        e.key: AppPlanStat(e.value.n, e.value.mrr),
    },
    trialsEnding: ending,
  );
}

// ─── Uso e risco por restaurante ─────────────────────────────────────────────

const kAppMinMenuItems = 5;

/// Sinais de atenção de um restaurante no app. Lista vazia = nada a fazer.
List<String> appRisks(GrillRestaurant r, {DateTime? now}) {
  final t = now ?? DateTime.now();
  final until = DateTime.tryParse(r.accessUntil ?? '');
  return [
    if (r.isLate) 'pagamento atrasado',
    if (r.payment == 'expirado') 'acesso expirado',
    if (r.isTrial &&
        until != null &&
        until.difference(t) <= const Duration(days: 3))
      'teste acaba em breve',
    if (r.isIdle && !r.isTrial) 'sem vendas em 30 dias',
    if (r.activeMenuItems < kAppMinMenuItems) 'cardápio com poucos itens',
    if (r.openCreditTotal > 0 && r.openCreditTotal > r.revenue30d * 0.5)
      'fiado alto',
  ];
}

// ─── Saúde ───────────────────────────────────────────────────────────────────

enum AppHealth { good, attention, critical }

/// Crítico: 40% ou mais dos restaurantes atrasados/expirados, ou 30+ erros abertos.
/// Atenção: algum atrasado/expirado, teste acabando ou erro aberto.
AppHealth appHealth({required AppRevenue revenue, required int openErrors}) {
  final lost = revenue.late + revenue.expired;
  if ((revenue.total > 0 && lost / revenue.total >= 0.4) || openErrors >= 30)
    return AppHealth.critical;
  if (lost > 0 || revenue.trialsEnding.isNotEmpty || openErrors > 0)
    return AppHealth.attention;
  return AppHealth.good;
}
