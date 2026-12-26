import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imob_offline.dart';
import 'package:flow_os/features/imobgrowth/data/imob_plan_catalog.dart';

/// URLs públicas do ImobGrowth.
class ImobUrls {
  static const appUrl = 'https://imobgrowthos.com.br';
  static const catalogBase = 'https://imobgrowthos.com.br/imoveis';
  static const apiBase = 'https://api.fgaos.com.br';

  static String site(ImobTenant t) =>
      (t.customDomain ?? '').isNotEmpty ? 'https://${t.customDomain}' : '$catalogBase/${t.slug}';

  static String property(ImobTenant t, ImobProperty p) => '${site(t)}/${p.slug}';

  static String selection(ImobTenant t, String token) => '${site(t)}/selecao/$token';

  static String contract(ImobTenant t, String token) => '${site(t)}/contrato/$token';

  /// Link de indicação do cliente (slug) ou do parceiro (`p.…`).
  static String referral(String code) => '$appUrl/indicacao/$code';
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

/// O servidor serializa TIMESTAMPTZ como epoch em milissegundos (`toConvex`); aceita texto ISO também.
DateTime? _date(dynamic v) =>
    v is num ? DateTime.fromMillisecondsSinceEpoch(v.toInt()) : DateTime.tryParse('${v ?? ''}')?.toLocal();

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
  final String? appDomain;

  // Marca do app white-label
  final String? appName;
  final String? secondaryColor;
  final String? loginVideoUrl;
  final String themeMode; // dark | light

  final String status;
  final int propertyCount;
  final int publishedCount;
  final String? loginEmail;

  // Plano e cobrança (Triforce)
  final String? planName;
  final String? planId;
  final double monthlyFee;
  final double setupFee;
  final int? billingDay;
  final String? startedAt;
  final String? trialEndsAt;
  final String paymentStatus;
  final String? canceledAt;
  final String? billingNotes;

  // Atividade e resultado
  final String? lastSeenAt;
  final String? createdAt;
  final int recentPropertyCount;
  final int leadsMonth;
  final int whatsappClicksMonth;
  final int leadsTotal;
  final String? lastLeadAt;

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
    this.appDomain,
    this.appName,
    this.secondaryColor,
    this.loginVideoUrl,
    this.themeMode = 'dark',
    this.status = 'active',
    this.propertyCount = 0,
    this.publishedCount = 0,
    this.loginEmail,
    this.planName,
    this.planId,
    this.monthlyFee = 0,
    this.setupFee = 0,
    this.billingDay,
    this.startedAt,
    this.trialEndsAt,
    this.paymentStatus = 'em_dia',
    this.canceledAt,
    this.billingNotes,
    this.lastSeenAt,
    this.createdAt,
    this.recentPropertyCount = 0,
    this.leadsMonth = 0,
    this.whatsappClicksMonth = 0,
    this.leadsTotal = 0,
    this.lastLeadAt,
    this.termsAccepted = false,
    this.memberId,
    this.isManager = true,
    this.erpEnabled = false,
    this.requireApproval = false,
    this.onboardingDoneSteps = const [],
  });

  /// Termo de adesão atual confirmado (só em `adminListTenants`).
  final bool termsAccepted;

  /// Etapas do plano de onboarding já marcadas no Triforce (texto de cada uma).
  final List<String> onboardingDoneSteps;

  /// Quem está logado dentro da imobiliária (só em `getMyTenant`).
  final String? memberId;
  final bool isManager;

  /// ERP de aluguéis liberado para quem está logado (plano + papel).
  final bool erpEnabled;

  /// Imóvel novo de corretor precisa da aprovação do gestor.
  final bool requireApproval;

  bool get isActive => status == 'active';
  bool get isCanceled => paymentStatus == 'cancelado';

  /// Conta para o MRR: ativo, não cancelado e não cortesia.
  bool get isPaying => isActive && paymentStatus != 'cancelado' && paymentStatus != 'cortesia';
  Color get color => imobParseColor(primaryColor);

  factory ImobTenant.fromJson(Map<String, dynamic> j) => ImobTenant(
        memberId: _s(j['memberId']),
        isManager: j['isManager'] != false,
        erpEnabled: j['erpEnabled'] == true,
        requireApproval: j['requireApproval'] == true,
        onboardingDoneSteps: [for (final e in (j['onboardingDone'] as List? ?? const [])) '$e'],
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
        appDomain: _s(j['appDomain']),
        appName: _s(j['appName']),
        secondaryColor: _s(j['secondaryColor']),
        loginVideoUrl: _s(j['loginVideoUrl']),
        themeMode: _s(j['themeMode']) == 'light' ? 'light' : 'dark',
        status: _s(j['status']) ?? 'active',
        propertyCount: _i(j['propertyCount']),
        publishedCount: _i(j['publishedCount']),
        loginEmail: _s(j['loginEmail']),
        planName: _s(j['planName']),
        planId: _s(j['planId']),
        monthlyFee: _d(j['monthlyFee']),
        setupFee: _d(j['setupFee']),
        billingDay: j['billingDay'] == null ? null : _i(j['billingDay']),
        startedAt: _s(j['startedAt']),
        trialEndsAt: _s(j['trialEndsAt']),
        paymentStatus: _s(j['paymentStatus']) ?? 'em_dia',
        canceledAt: _s(j['canceledAt']),
        billingNotes: _s(j['billingNotes']),
        lastSeenAt: _s(j['lastSeenAt']),
        createdAt: _s(j['createdAt']),
        recentPropertyCount: _i(j['recentPropertyCount']),
        leadsMonth: _i(j['leadsMonth']),
        whatsappClicksMonth: _i(j['whatsappClicksMonth']),
        leadsTotal: _i(j['leadsTotal']),
        lastLeadAt: _s(j['lastLeadAt']),
        termsAccepted: j['termsAcceptedAt'] != null,
      );
}

/// Plano do corretor (`imob:getMyPlan`) com o catálogo publicado.
/// [plan] é null para plano personalizado (só [planName]) ou sem plano.
class ImobMyPlan {
  final String? planId;
  final String? planName;
  final double monthlyFee;
  final double setupFee;
  final int? billingDay;
  final String? startedAt;
  final String? trialEndsAt;
  final String paymentStatus;
  final ImobSitePlan? plan;
  final List<ImobSitePlan> otherPlans;
  final List<ImobPlanRow> rows;
  final List<ImobPlanAddon> addons;
  final double yearlyDiscount;

  const ImobMyPlan({
    this.planId,
    this.planName,
    this.monthlyFee = 0,
    this.setupFee = 0,
    this.billingDay,
    this.startedAt,
    this.trialEndsAt,
    this.paymentStatus = 'em_dia',
    this.plan,
    this.otherPlans = const [],
    this.rows = const [],
    this.addons = const [],
    this.yearlyDiscount = 0,
  });

  bool get hasPlan => plan != null || (planName ?? '').isNotEmpty;
  String get displayName => plan?.name ?? planName ?? 'Sem plano';

  static Map<String, dynamic> _m(Object? e) => Map<String, dynamic>.from(e as Map);

  factory ImobMyPlan.fromJson(Map<String, dynamic> j) => ImobMyPlan(
        planId: _s(j['planId']),
        planName: _s(j['planName']),
        monthlyFee: _d(j['monthlyFee']),
        setupFee: _d(j['setupFee']),
        billingDay: j['billingDay'] == null ? null : _i(j['billingDay']),
        startedAt: _s(j['startedAt']),
        trialEndsAt: _s(j['trialEndsAt']),
        paymentStatus: _s(j['paymentStatus']) ?? 'em_dia',
        plan: j['plan'] is Map ? ImobSitePlan.fromJson(_m(j['plan'])) : null,
        otherPlans: [for (final e in (j['otherPlans'] as List? ?? const [])) ImobSitePlan.fromJson(_m(e))],
        rows: [for (final e in (j['rows'] as List? ?? const [])) ImobPlanRow.fromJson(_m(e))],
        addons: [for (final e in (j['addons'] as List? ?? const [])) ImobPlanAddon.fromJson(_m(e))],
        yearlyDiscount: _d(j['yearlyDiscount']),
      );
}

/// `imob:getMyFeedInfo`: quantos imóveis já estão prontos para o feed dos portais e o que falta nos outros.
class ImobFeedInfo {
  final String feedPath;
  final int ready;
  final List<({String title, List<String> reasons})> pending;
  /// Imóveis que vão no feed, mas o portal pode recusar.
  final List<({String title, List<String> reasons})> warnings;
  const ImobFeedInfo({required this.feedPath, required this.ready, required this.pending, this.warnings = const []});

  String get url => '${ImobUrls.apiBase}$feedPath';

  factory ImobFeedInfo.fromJson(Map<String, dynamic> j) => ImobFeedInfo(
        feedPath: _s(j['feedPath']) ?? '',
        ready: _i(j['ready']),
        pending: _listings(j['pending']),
        warnings: _listings(j['warnings']),
      );

  static List<({String title, List<String> reasons})> _listings(dynamic raw) => [
        for (final e in (raw as List? ?? const []))
          (
            title: _s((e as Map)['title']) ?? 'Imóvel',
            reasons: [for (final r in (e['reasons'] as List? ?? const [])) '$r'],
          ),
      ];
}

/// Endereços de entrada de leads do cliente (null enquanto não ativado).
class ImobIntegrations {
  final String? olxPath;
  final String? inboundPath;
  const ImobIntegrations({this.olxPath, this.inboundPath});

  String? get olxUrl => olxPath == null ? null : '${ImobUrls.apiBase}$olxPath';
  String? get inboundUrl => inboundPath == null ? null : '${ImobUrls.apiBase}$inboundPath';

  factory ImobIntegrations.fromJson(Map<String, dynamic> j) =>
      ImobIntegrations(olxPath: _s(j['olxPath']), inboundPath: _s(j['inboundPath']));
}

/// `imob:adminKpis`: indicadores do negócio ImobGrowth (Triforce).
class ImobKpis {
  final Map<String, dynamic> raw;
  const ImobKpis(this.raw);

  double _n(String k) => _d(raw[k]);
  double get mrr => _n('mrr');
  double get arpu => _n('arpu');
  double get lateValue => _n('lateValue');
  int get payingCount => _i(raw['payingCount']);
  int get activeCount => _i(raw['activeCount']);
  int get trialingCount => _i(raw['trialingCount']);
  int get lateCount => _i(raw['lateCount']);
  int get atRiskCount => _i(raw['atRiskCount']);
  int get canceled30Count => _i(raw['canceled30Count']);
  double? get churn30Pct => raw['churn30Pct'] == null ? null : _n('churn30Pct');
  double? get activationPct => raw['activationPct'] == null ? null : _n('activationPct');
  double? get trialConversionPct => raw['trialConversionPct'] == null ? null : _n('trialConversionPct');
  Map<String, dynamic> get funnel => Map<String, dynamic>.from(raw['funnel'] as Map? ?? const {});
  List<({String month, double total})> get collected => [
        for (final e in (raw['collected'] as List? ?? const []))
          (month: '${(e as Map)['month']}', total: _d(e['total'])),
      ];
}

/// Resposta de `imob:createMyPix`: PIX da próxima mensalidade, ou a data em que ela poderá ser paga.
class ImobPixCharge {
  final bool payable;
  final String? dueDate;
  final String? referenceMonth;
  final double amount;
  final String? pixCode;
  final String? pixQrBase64;

  const ImobPixCharge({
    required this.payable,
    this.dueDate,
    this.referenceMonth,
    this.amount = 0,
    this.pixCode,
    this.pixQrBase64,
  });

  factory ImobPixCharge.fromJson(Map<String, dynamic> j) => ImobPixCharge(
        payable: j['payable'] == true,
        dueDate: _s(j['dueDate']),
        referenceMonth: _s(j['referenceMonth']),
        amount: _d(j['amount']),
        pixCode: _s(j['pixCode']),
        pixQrBase64: _s(j['pixQrBase64']),
      );
}

const kImobPaymentStatuses = {
  'em_dia': 'Em dia',
  'atrasado': 'Atrasado',
  'cortesia': 'Cortesia',
  'cancelado': 'Cancelado',
};

/// Etapa do funil de atendimentos (cada imobiliária monta o seu na web).
class ImobStage {
  final String key;
  final String name;
  final Color color;
  final String kind; // open | won | lost
  final bool removed;
  const ImobStage(this.key, this.name, this.color, [this.kind = 'open', this.removed = false]);

  factory ImobStage.fromJson(Map<String, dynamic> j) => ImobStage(
        _s(j['key']) ?? '',
        _s(j['name']) ?? '',
        Color(0xFF000000 | (int.tryParse((_s(j['color']) ?? '').replaceFirst('#', ''), radix: 16) ?? 0x94A3B8)),
        _s(j['kind']) ?? 'open',
        j['removed'] == true,
      );
}

/// Funil do cliente. As etapas excluídas só servem para nomear o histórico.
class ImobStages {
  final List<ImobStage> all;
  const ImobStages(this.all);

  /// Usado enquanto o funil carrega.
  static const fallback = ImobStages([
    ImobStage('novo', 'Novo', Color(0xFF38BDF8)),
    ImobStage('em_contato', 'Em contato', Color(0xFFF59E0B)),
    ImobStage('visita', 'Visita', Color(0xFFA78BFA)),
    ImobStage('proposta', 'Proposta', Color(0xFFF472B6)),
    ImobStage('fechado', 'Fechado', Color(0xFF34D399), 'won'),
    ImobStage('perdido', 'Perdido', Color(0xFF94A3B8), 'lost'),
  ]);

  List<ImobStage> get active => [for (final s in all) if (!s.removed) s];
  List<ImobStage> get _open => [for (final s in active) if (s.kind == 'open') s];

  /// Primeira etapa: onde os leads novos entram.
  String get entry => _open.isEmpty ? 'novo' : _open.first.key;

  /// Para onde o contato novo vai quando é respondido (null = funil com uma etapa só).
  String? get next => _open.length > 1 ? _open[1].key : null;

  ImobStage? find(String? key) {
    for (final s in all) {
      if (s.key == key) return s;
    }
    return null;
  }

  String label(String? key) => find(key)?.name ?? key ?? '';
  Color? color(String? key) => find(key)?.color;

  /// Coluna em que o lead aparece.
  String columnOf(ImobLead l) => active.any((s) => s.key == l.status) ? l.status : entry;
  bool isOpen(ImobLead l) => find(l.status)?.kind != 'won' && find(l.status)?.kind != 'lost';
}

/// Motivos de perda aceitos pelo servidor.
const kImobLostReasons = {
  'preco': 'Preço',
  'credito': 'Crédito reprovado',
  'outro_lugar': 'Comprou em outro lugar',
  'sem_resposta': 'Parou de responder',
  'desistiu': 'Desistiu',
  'outro': 'Outro',
};

class ImobLead {
  final String id;
  final String? name;
  final String? phone;
  final String? email;
  final String? message;
  final String source; // form | whatsapp_click | manual | olx | integracao | whatsapp | importado
  final String? lostReason;
  final String status;
  final String? notes;
  final String? propertyTitle;
  final String? propertySlug;
  final String? propertyCover;
  final DateTime? createdAt;
  final String? assignedTo;
  final String? assignedName;

  /// sale | rent, informado no atendimento digitado; senão vale o do imóvel.
  final String? purpose;
  final String? propertyPurpose;
  final String? channel;

  /// Último movimento no histórico do atendimento (a listagem é quem informa).
  final DateTime? lastActivityAt;

  /// Há visita ou retorno agendado para frente.
  final bool hasNextTask;

  const ImobLead({
    required this.id,
    this.name,
    this.phone,
    this.email,
    this.message,
    this.source = 'form',
    this.status = 'novo',
    this.notes,
    this.propertyTitle,
    this.propertySlug,
    this.propertyCover,
    this.createdAt,
    this.assignedTo,
    this.assignedName,
    this.purpose,
    this.propertyPurpose,
    this.channel,
    this.lostReason,
    this.lastActivityAt,
    this.hasNextTask = false,
  });

  /// Dias sem movimento, a partir de 3. Nulo se há próxima atividade ou a API não informou.
  int? get idleDays {
    if (hasNextTask || lastActivityAt == null) return null;
    final days = DateTime.now().difference(lastActivityAt!).inDays;
    return days >= 3 ? days : null;
  }

  String? get dealPurpose => purpose ?? propertyPurpose;

  bool get isClick => source == 'whatsapp_click';

  factory ImobLead.fromJson(Map<String, dynamic> j) => ImobLead(
        id: '${j['_id'] ?? j['id'] ?? ''}',
        name: _s(j['name']),
        phone: _s(j['phone']),
        email: _s(j['email']),
        message: _s(j['message']),
        source: _s(j['source']) ?? 'form',
        status: _s(j['status']) ?? 'novo',
        notes: _s(j['notes']),
        propertyTitle: _s(j['propertyTitle']),
        propertySlug: _s(j['propertySlug']),
        propertyCover: _s(j['propertyCover']),
        createdAt: _date(j['createdAt']),
        assignedTo: _s(j['assignedTo']),
        assignedName: _s(j['assignedName']),
        purpose: _s(j['purpose']),
        propertyPurpose: _s(j['propertyPurpose']),
        channel: _s(j['channel']),
        lostReason: _s(j['lostReason']),
        lastActivityAt: _date(j['lastActivityAt']),
        hasNextTask: j['hasNextTask'] == true,
      );
}

/// Visita ou retorno agendado.
class ImobTask {
  final String id;
  final String? leadId;
  final String kind; // visit | followup
  final String title;
  final DateTime? dueAt;
  final DateTime? doneAt;
  final String? leadName;
  final String? leadPhone;
  final String? propertyTitle;

  const ImobTask({
    required this.id,
    this.leadId,
    this.kind = 'followup',
    this.title = '',
    this.dueAt,
    this.doneAt,
    this.leadName,
    this.leadPhone,
    this.propertyTitle,
  });

  bool get isVisit => kind == 'visit';
  bool get isDone => doneAt != null;
  bool get isLate => !isDone && (dueAt?.isBefore(DateTime.now()) ?? false);

  factory ImobTask.fromJson(Map<String, dynamic> j) => ImobTask(
        id: '${j['_id'] ?? j['id'] ?? ''}',
        leadId: _s(j['leadId']),
        kind: _s(j['kind']) ?? 'followup',
        title: _s(j['title']) ?? '',
        dueAt: _date(j['dueAt']),
        doneAt: _date(j['doneAt']),
        leadName: _s(j['leadName']),
        leadPhone: _s(j['leadPhone']),
        propertyTitle: _s(j['propertyTitle']),
      );
}

/// Item da linha do tempo do lead.
class ImobLeadEvent {
  final String kind; // created | status | note | task_created | task_done
  final String? detail;
  final DateTime? createdAt;
  const ImobLeadEvent({required this.kind, this.detail, this.createdAt});

  String label(ImobStages stages) => switch (kind) {
        'created' => 'Cadastrado por você',
        'status' => 'Movido para ${stages.label(detail)}',
        'task_created' => 'Agendado: ${detail ?? ''}',
        'task_done' => 'Concluído: ${detail ?? ''}',
        'contact' => 'Contato com o cliente',
        _ => detail ?? '',
      };

  factory ImobLeadEvent.fromJson(Map<String, dynamic> j) => ImobLeadEvent(
        kind: _s(j['kind']) ?? 'note',
        detail: _s(j['detail']),
        createdAt: _date(j['createdAt']),
      );
}

/// Ficha completa do lead.
class ImobLeadDetail {
  final ImobLead lead;
  final List<ImobLeadEvent> events;
  final List<ImobTask> tasks;
  const ImobLeadDetail({required this.lead, required this.events, required this.tasks});

  factory ImobLeadDetail.fromJson(Map<String, dynamic> j) => ImobLeadDetail(
        lead: ImobLead.fromJson(Map<String, dynamic>.from(j['lead'] as Map)),
        events: [for (final e in (j['events'] as List? ?? const [])) ImobLeadEvent.fromJson(Map<String, dynamic>.from(e as Map))],
        tasks: [for (final e in (j['tasks'] as List? ?? const [])) ImobTask.fromJson(Map<String, dynamic>.from(e as Map))],
      );
}

/// Pessoa da equipe com o desempenho do mês.
class ImobMember {
  final String userId;
  final String name;
  final String email;
  final bool isBroker;
  final bool active;
  final bool inRotation;
  final bool canErp;
  final int leadsMonth;
  final int waiting;
  final int wonMonth;
  final int lateTasks;

  const ImobMember({
    required this.userId,
    required this.name,
    this.email = '',
    this.isBroker = true,
    this.active = true,
    this.inRotation = true,
    this.canErp = false,
    this.leadsMonth = 0,
    this.waiting = 0,
    this.wonMonth = 0,
    this.lateTasks = 0,
  });

  factory ImobMember.fromJson(Map<String, dynamic> j) => ImobMember(
        userId: '${j['userId'] ?? ''}',
        name: _s(j['name']) ?? _s(j['email']) ?? 'Sem nome',
        email: _s(j['email']) ?? '',
        isBroker: j['role'] == 'imobgrowth_corretor',
        active: j['active'] == true,
        inRotation: j['inRotation'] == true,
        canErp: j['canErp'] == true,
        leadsMonth: _i(j['leadsMonth']),
        waiting: _i(j['waiting']),
        wonMonth: _i(j['wonMonth']),
        lateTasks: _i(j['lateTasks']),
      );
}

class ImobTeam {
  final List<ImobMember> members;
  final bool rotation;
  final int? maxUsers;

  /// Prazo para responder antes do repasse; null = desligado.
  final int? slaMinutes;
  const ImobTeam({this.members = const [], this.rotation = false, this.maxUsers, this.slaMinutes});

  factory ImobTeam.fromJson(Map<String, dynamic> j) => ImobTeam(
        members: [for (final e in (j['members'] as List? ?? const [])) ImobMember.fromJson(Map<String, dynamic>.from(e as Map))],
        rotation: j['rotation'] == true,
        maxUsers: j['maxUsers'] == null ? null : _i(j['maxUsers']),
        slaMinutes: j['slaMinutes'] == null ? null : _i(j['slaMinutes']),
      );
}

/// Login recém-criado ou com senha redefinida.
class ImobAccess {
  final String email;
  final String tempPassword;
  const ImobAccess({required this.email, required this.tempPassword});

  factory ImobAccess.fromJson(Map<String, dynamic> j) =>
      ImobAccess(email: '${j['email'] ?? ''}', tempPassword: '${j['tempPassword'] ?? ''}');
}

/// Contato do suporte definido pelo admin no Triforce.
class ImobSupportInfo {
  final String? whatsapp;
  final String? photoUrl;
  final String? name;
  const ImobSupportInfo({this.whatsapp, this.photoUrl, this.name});

  bool get hasWhatsapp => whatsapp != null && whatsapp!.isNotEmpty;

  factory ImobSupportInfo.fromJson(Map<String, dynamic> j) =>
      ImobSupportInfo(whatsapp: _s(j['whatsapp']), photoUrl: _s(j['photoUrl']), name: _s(j['name']));
}

/// Chamado de suporte aberto pelo corretor.
class ImobTicket {
  final String id;
  final String subject;
  final String message;
  final String status; // open | answered | closed
  final String? adminReply;
  final DateTime? repliedAt;
  final DateTime? createdAt;
  // Só no Triforce (admin)
  final String? tenantName;
  final String? tenantWhatsapp;

  const ImobTicket({
    required this.id,
    required this.subject,
    required this.message,
    this.status = 'open',
    this.adminReply,
    this.repliedAt,
    this.createdAt,
    this.tenantName,
    this.tenantWhatsapp,
  });

  factory ImobTicket.fromJson(Map<String, dynamic> j) => ImobTicket(
        id: '${j['_id'] ?? j['id'] ?? ''}',
        subject: _s(j['subject']) ?? '',
        message: _s(j['message']) ?? '',
        status: _s(j['status']) ?? 'open',
        adminReply: _s(j['adminReply']),
        repliedAt: _date(j['repliedAt']),
        createdAt: _date(j['createdAt']),
        tenantName: _s(j['tenantName']),
        tenantWhatsapp: _s(j['tenantWhatsapp']),
      );
}

const kImobTicketStatuses = {'open': 'Aberto', 'answered': 'Respondido', 'closed': 'Encerrado'};

const kImobPurposes = {'sale': 'Venda', 'rent': 'Aluguel', 'season': 'Temporada'};
const kImobSeasonUnits = {'day': 'Por diária', 'week': 'Por semana', 'month': 'Por mês'};

/// Período do preço: aluguel é mensal; temporada, o que o imóvel definir; venda não tem.
String imobPricePeriod(String purpose, [String? seasonUnit]) => switch (purpose) {
      'rent' => '/mês',
      'season' => seasonUnit == 'month' ? '/mês' : seasonUnit == 'week' ? '/semana' : '/diária',
      _ => '',
    };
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

/// Mesmas chaves do servidor (core.js) e do site.
const kImobAmenities = {
  'pool': 'Piscina',
  'barbecue': 'Churrasqueira',
  'gym': 'Academia',
  'playground': 'Playground',
  'party_room': 'Salão de festas',
  'gourmet': 'Espaço gourmet',
  'balcony': 'Varanda',
  'yard': 'Quintal',
  'elevator': 'Elevador',
  'doorman': 'Portaria 24h',
  'furnished': 'Mobiliado',
  'pets': 'Aceita pets',
  'air': 'Ar-condicionado',
  'gated': 'Condomínio fechado',
  'sea_view': 'Vista para o mar',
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
  final List<String> amenities;
  final String? neighborhood;
  final String? city;
  final String? state;
  final String? address;
  final String? zipCode;
  final String? description;
  final List<String> photoUrls;
  final bool featured;

  /// Interesse dos últimos 30 dias (formulários e cliques no WhatsApp).
  final int leads30d;
  final int whatsapp30d;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool exclusive;

  /// Cadastrado por corretor e ainda não liberado pelo gestor (não aparece no site).
  final bool pendingApproval;
  final String? seasonUnit;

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
    this.amenities = const [],
    this.neighborhood,
    this.city,
    this.state,
    this.address,
    this.zipCode,
    this.description,
    this.photoUrls = const [],
    this.featured = false,
    this.leads30d = 0,
    this.whatsapp30d = 0,
    this.createdAt,
    this.updatedAt,
    this.exclusive = false,
    this.pendingApproval = false,
    this.seasonUnit,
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
      amenities: j['amenities'] is List ? (j['amenities'] as List).map((e) => '$e').toList() : const [],
      neighborhood: _s(j['neighborhood']),
      city: _s(j['city']),
      state: _s(j['state']),
      address: _s(j['address']),
      zipCode: _s(j['zipCode']),
      description: _s(j['description']),
      photoUrls: photos is List ? photos.map((e) => '$e').where((e) => e.isNotEmpty).toList() : const [],
      featured: j['featured'] == true,
      leads30d: _i(j['leads30d']),
      whatsapp30d: _i(j['whatsapp30d']),
      createdAt: _date(j['createdAt']),
      updatedAt: _date(j['updatedAt']),
      exclusive: j['exclusive'] == true,
      pendingApproval: j['pendingApproval'] == true,
      seasonUnit: _s(j['seasonUnit']),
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

/// Imóvel na visão cruzada do Triforce (todos os clientes).
class ImobPropertyRow {
  final ImobProperty property;
  final String tenantName;
  final String tenantSlug;
  final int leadCount;
  const ImobPropertyRow({required this.property, required this.tenantName, required this.tenantSlug, this.leadCount = 0});

  factory ImobPropertyRow.fromJson(Map<String, dynamic> j) => ImobPropertyRow(
        property: ImobProperty.fromJson(j),
        tenantName: _s(j['tenantName']) ?? '',
        tenantSlug: _s(j['tenantSlug']) ?? '',
        leadCount: _i(j['leadCount']),
      );
}

class ImobPropertyPage {
  final int total;
  final List<ImobPropertyRow> items;
  const ImobPropertyPage({this.total = 0, this.items = const []});
}

/// Resumo do mercado calculado sobre a base viva de imóveis.
class ImobMarketSummary {
  final Map<String, int> totals;
  final Map<String, int> byStatus;
  final Map<String, int> byPurpose;
  final Map<String, int> byType;
  final List<Map<String, dynamic>> topNeighborhoods;
  final List<Map<String, dynamic>> byTenant;
  final String generatedAt;
  const ImobMarketSummary({
    this.totals = const {},
    this.byStatus = const {},
    this.byPurpose = const {},
    this.byType = const {},
    this.topNeighborhoods = const [],
    this.byTenant = const [],
    this.generatedAt = '',
  });

  int get total => totals['total'] ?? 0;

  static Map<String, int> _counts(dynamic v) => {
        for (final e in (v as List? ?? const []))
          if (e is Map) '${e['key']}': _i(e['n']),
      };
  static List<Map<String, dynamic>> _rows(dynamic v) =>
      [for (final e in (v as List? ?? const [])) if (e is Map) Map<String, dynamic>.from(e)];

  factory ImobMarketSummary.fromJson(Map<String, dynamic> j) => ImobMarketSummary(
        totals: {for (final e in ((j['totals'] as Map?) ?? const {}).entries) '${e.key}': _i(e.value)},
        byStatus: _counts(j['byStatus']),
        byPurpose: _counts(j['byPurpose']),
        byType: _counts(j['byType']),
        topNeighborhoods: _rows(j['topNeighborhoods']),
        byTenant: _rows(j['byTenant']),
        generatedAt: _s(j['generatedAt']) ?? '',
      );
}

/// Estado real da integração ImobApp → Imob Sites (todos os corretores somados).
class ImobIntegrationStatus {
  final Map<String, int> properties;
  final Map<String, int> tenants;
  final Map<String, int> leads;
  final String? lastPropertyUpdate;
  final String? lastLeadAt;
  const ImobIntegrationStatus({
    this.properties = const {},
    this.tenants = const {},
    this.leads = const {},
    this.lastPropertyUpdate,
    this.lastLeadAt,
  });

  int get inApp => properties['inApp'] ?? 0;
  int get onSite => properties['onSite'] ?? 0;
  int get blockedBySite => properties['blockedBySite'] ?? 0;
  int get hidden => properties['hidden'] ?? 0;
  int get noPhoto => properties['noPhoto'] ?? 0;
  int get noPrice => properties['noPrice'] ?? 0;
  int get tenantsWithSite => tenants['withSite'] ?? 0;
  int get tenantsSiteOff => tenants['siteOff'] ?? 0;
  int get leadsTotal => leads['total'] ?? 0;
  int get leads30d => leads['last30d'] ?? 0;
  int get whatsapp30d => leads['whatsapp30d'] ?? 0;

  static Map<String, int> _ints(dynamic v) => {
        for (final e in ((v as Map?) ?? const {}).entries)
          if (e.value is num || e.value is String) '${e.key}': _i(e.value),
      };

  factory ImobIntegrationStatus.fromJson(Map<String, dynamic> j) {
    final p = (j['properties'] as Map?) ?? const {};
    final l = (j['leads'] as Map?) ?? const {};
    return ImobIntegrationStatus(
      properties: _ints(p),
      tenants: _ints(j['tenants']),
      leads: _ints(l),
      lastPropertyUpdate: _s(p['lastPropertyUpdate']),
      lastLeadAt: _s(l['lastLeadAt']),
    );
  }
}

/// Resultado do teste de ponta a ponta do catálogo público (mesmas funções que servem o site).
class ImobCatalogTest {
  final bool ok;
  final String slug, reason;
  final int expected, served, ms;
  const ImobCatalogTest({
    this.ok = false,
    this.slug = '',
    this.reason = '',
    this.expected = 0,
    this.served = 0,
    this.ms = 0,
  });

  factory ImobCatalogTest.fromJson(Map<String, dynamic> j) => ImobCatalogTest(
        ok: j['ok'] == true,
        slug: _s(j['slug']) ?? '',
        reason: _s(j['reason']) ?? '',
        expected: _i(j['expected']),
        served: _i(j['served']),
        ms: _i(j['ms']),
      );
}

/// Acesso à API do ImobGrowth (Convex-emu). [tenantSlug] permite ao admin agir em nome de um cliente.
class ImobGrowthRepository {
  final ConvexClient _client;
  final String? Function()? _userEmail;
  ImobGrowthRepository(this._client, {String? Function()? userEmail}) : _userEmail = userEmail;

  /// Consulta que também vale sem sinal. No modo admin do Triforce nada é guardado.
  Future<dynamic> _cached(String path, String? tenantSlug, [Map<String, dynamic> args = const {}]) {
    Future<dynamic> live() => _client.query(path, _t(tenantSlug, args));
    final email = _userEmail?.call();
    if (email == null || tenantSlug != null) return live();
    return ImobOffline.query('$email|$path|${jsonEncode(args)}', live);
  }

  Map<String, dynamic> _t(String? tenantSlug, [Map<String, dynamic> args = const {}]) => {
        ...args,
        'tenantSlug': ?tenantSlug,
      };

  // ── Admin (Triforce) ──
  Future<List<ImobTenant>> adminListTenants() async {
    final res = await _client.query('imob:adminListTenants', {});
    return [for (final e in (res as List? ?? const [])) ImobTenant.fromJson(Map<String, dynamic>.from(e as Map))];
  }

  Future<ImobPropertyPage> adminListAllProperties({
    String? tenantSlug,
    String? status,
    String? purpose,
    String? propertyType,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    final res = await _client.query('imob:adminListAllProperties', {
      'tenantSlug': ?tenantSlug,
      'status': ?status,
      'purpose': ?purpose,
      'propertyType': ?propertyType,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      'limit': limit,
      'offset': offset,
    });
    final m = Map<String, dynamic>.from(res as Map);
    return ImobPropertyPage(
      total: _i(m['total']),
      items: [for (final e in (m['items'] as List? ?? const [])) ImobPropertyRow.fromJson(Map<String, dynamic>.from(e as Map))],
    );
  }

  Future<ImobMarketSummary> adminMarketSummary() async {
    final res = await _client.query('imob:adminMarketSummary', {});
    return ImobMarketSummary.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobIntegrationStatus> adminIntegrationStatus() async {
    final res = await _client.query('imob:adminIntegrationStatus', {});
    return ImobIntegrationStatus.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobCatalogTest> adminTestCatalog() async {
    final res = await _client.query('imob:adminTestCatalog', {});
    return ImobCatalogTest.fromJson(Map<String, dynamic>.from(res as Map));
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

  Future<void> adminSetOnboardingStep(String id, String step, bool done) async {
    await _client.mutation('imob:adminSetOnboardingStep', {'id': id, 'step': step, 'done': done});
  }

  /// Reseta a senha do login do cliente. Devolve (email, senha temporária), exibida uma única vez.
  Future<({String email, String tempPassword})> adminResetPassword(String id) async {
    final res = Map<String, dynamic>.from(await _client.mutation('imob:adminResetPassword', {'id': id}) as Map);
    return (email: '${res['email'] ?? ''}', tempPassword: '${res['tempPassword'] ?? ''}');
  }

  // ── Tenant (app do corretor) ──
  Future<void> appHeartbeat(Map<String, dynamic> data) async {
    await _client.mutation('imob:appHeartbeat', data);
  }

  Future<ImobTenant> getMyTenant({String? tenantSlug}) async {
    final res = await _cached('imob:getMyTenant', tenantSlug);
    return ImobTenant.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobMyPlan> getMyPlan({String? tenantSlug}) async {
    final res = await _client.query('imob:getMyPlan', _t(tenantSlug));
    return ImobMyPlan.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobFeedInfo> getMyFeedInfo({String? tenantSlug}) async {
    final res = await _client.query('imob:getMyFeedInfo', _t(tenantSlug));
    return ImobFeedInfo.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobKpis> adminKpis() async {
    final res = await _client.query('imob:adminKpis', {});
    return ImobKpis(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobPixCharge> createMyPix({String? tenantSlug}) async {
    final res = await _client.mutation('imob:createMyPix', _t(tenantSlug));
    return ImobPixCharge.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// `{code, items: [{name, status}]}` do cliente logado.
  Future<Map<String, dynamic>> getMyReferrals({String? tenantSlug}) async =>
      Map<String, dynamic>.from(await _client.query('imob:getMyReferrals', _t(tenantSlug)) as Map);

  Future<Map<String, dynamic>> adminListReferrals() async =>
      Map<String, dynamic>.from(await _client.query('imob:adminListReferrals', {}) as Map);

  Future<void> adminSaveReferralPartner({required String name, String whatsapp = ''}) =>
      _client.mutation('imob:adminSaveReferralPartner', {'name': name, 'whatsapp': whatsapp});

  /// `{id, paid: true}` ou `{tenantId, referrerTenantId | partnerId}`.
  Future<void> adminSetReferral(Map<String, dynamic> data) => _client.mutation('imob:adminSetReferral', data);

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

  Future<void> approveProperty(String id, bool approve, {String? tenantSlug}) =>
      _client.mutation('imob:approveProperty', _t(tenantSlug, {'id': id, 'approve': approve}));

  Future<void> setRequireApproval(bool required, {String? tenantSlug}) =>
      _client.mutation('imob:setRequireApproval', _t(tenantSlug, {'required': required}));

  Future<void> reorderProperties(List<String> ids, {String? tenantSlug}) =>
      _client.mutation('imob:reorderProperties', _t(tenantSlug, {'ids': ids}));

  Future<List<ImobLead>> listLeads({String? tenantSlug}) async {
    final res = await _cached('imob:listLeads', tenantSlug);
    return [for (final e in (res as List? ?? const [])) ImobLead.fromJson(Map<String, dynamic>.from(e as Map))];
  }

  Future<ImobStages> getStages({String? tenantSlug}) async {
    final res = Map<String, dynamic>.from(await _cached('imob:getStages', tenantSlug) as Map);
    return ImobStages([
      for (final e in (res['stages'] as List? ?? const [])) ImobStage.fromJson(Map<String, dynamic>.from(e as Map)),
    ]);
  }

  Future<void> updateLead(String id, {String? status, String? notes, String? lostReason, String? tenantSlug}) =>
      _client.mutation('imob:updateLead', _t(tenantSlug, {'id': id, 'status': ?status, 'notes': ?notes, 'lostReason': ?lostReason}));

  /// O corretor abriu o WhatsApp do cliente: conta como primeira resposta.
  Future<void> registerContact(String id, {String? tenantSlug}) =>
      _client.mutation('imob:registerContact', _t(tenantSlug, {'id': id}));

  Future<ImobLeadDetail> getLead(String id, {String? tenantSlug}) async {
    final res = await _cached('imob:getLead', tenantSlug, {'id': id});
    return ImobLeadDetail.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Devolve o id do atendimento criado.
  Future<String> createLead(Map<String, dynamic> data, {String? tenantSlug}) async {
    final res = await _client.mutation('imob:createLead', _t(tenantSlug, data)) as Map;
    return '${res['_id'] ?? res['id'] ?? ''}';
  }

  Future<void> updateLeadContact(String id, Map<String, dynamic> data, {String? tenantSlug}) =>
      _client.mutation('imob:updateLeadContact', _t(tenantSlug, {...data, 'id': id}));

  Future<void> addLeadNote(String id, String text, {String? tenantSlug}) =>
      _client.mutation('imob:addLeadNote', _t(tenantSlug, {'id': id, 'text': text}));

  /// Sem período, só as tarefas em aberto; com [from] e [to], tudo do período.
  Future<List<ImobTask>> listTasks({DateTime? from, DateTime? to, String? tenantSlug}) async {
    final res = await _cached(
      'imob:listTasks',
      tenantSlug,
      {'from': ?from?.toUtc().toIso8601String(), 'to': ?to?.toUtc().toIso8601String()},
    );
    return [for (final e in (res as List? ?? const [])) ImobTask.fromJson(Map<String, dynamic>.from(e as Map))];
  }

  Future<void> createTask({String? leadId, required String kind, required String title, required DateTime dueAt, String? tenantSlug}) =>
      _client.mutation('imob:createTask', _t(tenantSlug, {
        'leadId': ?leadId,
        'kind': kind,
        'title': title,
        'dueAt': dueAt.toUtc().toIso8601String(),
      }));

  Future<void> setTaskDone(String id, {bool done = true, String? tenantSlug}) =>
      _client.mutation('imob:setTaskDone', _t(tenantSlug, {'id': id, 'done': done}));

  Future<void> deleteTask(String id, {String? tenantSlug}) =>
      _client.mutation('imob:deleteTask', _t(tenantSlug, {'id': id}));

  // ── Equipe ──
  Future<ImobTeam> getTeam({String? tenantSlug}) async {
    final res = await _client.query('imob:getTeam', _t(tenantSlug));
    return ImobTeam.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobAccess> addMember({required String name, required String email, String? tenantSlug}) async {
    final res = await _client.mutation('imob:addMember', _t(tenantSlug, {'name': name, 'email': email}));
    return ImobAccess.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ImobAccess> resetMemberPassword(String userId, {String? tenantSlug}) async {
    final res = await _client.mutation('imob:resetMemberPassword', _t(tenantSlug, {'userId': userId}));
    return ImobAccess.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> updateMember(String userId, {bool? inRotation, bool? active, bool? canErp, String? tenantSlug}) =>
      _client.mutation('imob:updateMember', _t(tenantSlug, {'userId': userId, 'inRotation': ?inRotation, 'active': ?active, 'canErp': ?canErp}));

  Future<void> setRotation(bool enabled, {String? tenantSlug}) =>
      _client.mutation('imob:setRotation', _t(tenantSlug, {'enabled': enabled}));

  Future<void> setRotationSla(int minutes, {String? tenantSlug}) =>
      _client.mutation('imob:setRotationSla', _t(tenantSlug, {'minutes': minutes}));

  Future<void> assignLead(String leadId, String? userId, {String? tenantSlug}) =>
      _client.mutation('imob:assignLead', _t(tenantSlug, {'id': leadId, 'userId': userId ?? ''}));

  // ── Integrações ──
  Future<ImobIntegrations> getIntegrations({String? tenantSlug}) async {
    final res = await _client.query('imob:getIntegrations', _t(tenantSlug));
    return ImobIntegrations.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<void> createLeadToken({bool rotate = false, String? tenantSlug}) =>
      _client.mutation('imob:createLeadToken', _t(tenantSlug, {'rotate': rotate}));

  // ── Suporte ──
  Future<ImobSupportInfo> getSupportInfo({String? tenantSlug}) async {
    final res = await _client.query('imob:getSupportInfo', _t(tenantSlug));
    return ImobSupportInfo.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<List<ImobTicket>> listMyTickets({String? tenantSlug}) async {
    final res = await _client.query('imob:listMyTickets', _t(tenantSlug));
    return [for (final e in (res as List? ?? const [])) ImobTicket.fromJson(Map<String, dynamic>.from(e as Map))];
  }

  Future<void> createTicket(String subject, String message, {String? tenantSlug}) =>
      _client.mutation('imob:createTicket', _t(tenantSlug, {'subject': subject, 'message': message}));

  /// Triforce: define o WhatsApp (e a foto) que os corretores veem na tela de Suporte.
  Future<ImobSupportInfo> adminSaveSupportSettings({String? whatsapp, String? photoUrl, String? displayName}) async {
    final res = await _client.mutation('imob:adminSaveSupportSettings', {
      'whatsapp': whatsapp ?? '',
      'photoUrl': photoUrl,
      'displayName': displayName,
    });
    return ImobSupportInfo.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<List<ImobTicket>> adminListTickets({String status = 'all'}) async {
    final res = await _client.query('imob:adminListTickets', {'status': status});
    return [for (final e in (res as List? ?? const [])) ImobTicket.fromJson(Map<String, dynamic>.from(e as Map))];
  }

  Future<void> adminReplyTicket(String id, {String? reply, String? status}) =>
      _client.mutation('imob:adminReplyTicket', {'id': id, 'reply': ?reply, 'status': ?status});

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

final imobGrowthRepositoryProvider = Provider<ImobGrowthRepository>((ref) {
  // Saiu ou trocou de conta: apaga o que estava guardado no aparelho.
  ref.listen(currentUserProvider, (previous, next) {
    if (previous != null && previous.email != next?.email) ImobOffline.clear();
  });
  return ImobGrowthRepository(ref.watch(convexClientProvider), userEmail: () => ref.read(currentUserProvider)?.email);
});

/// Atualização automática: reexecuta o provider a cada [every] enquanto houver tela ouvindo.
/// Durante o refresh o valor anterior continua na tela (sem piscar o loading).
void _imobAutoRefresh(Ref ref, {Duration every = const Duration(seconds: 30)}) {
  final timer = Timer.periodic(every, (_) {
    // Não consome rede/CPU com o app em segundo plano.
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
}

final imobMyReferralsProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getMyReferrals(tenantSlug: slug);
});

final imobAdminReferralsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(imobGrowthRepositoryProvider).adminListReferrals(),
);

final imobAdminTenantsProvider = FutureProvider.autoDispose<List<ImobTenant>>((ref) {
  _imobAutoRefresh(ref);
  return ref.watch(imobGrowthRepositoryProvider).adminListTenants();
});

/// Slug do tenant que o admin está "gerenciando" dentro do app (null = o próprio usuário logado).
final imobActingTenantSlugProvider = StateProvider<String?>((ref) => null);

/// Última cor do corretor (persistida): evita o "flash" azul padrão enquanto o tenant carrega.
class ImobAccentCache {
  ImobAccentCache._();
  static const _key = 'imob_last_accent';
  static Color? color;

  static Future<void> load() async {
    try {
      final hex = (await SharedPreferences.getInstance()).getString(_key);
      if (hex != null && hex.isNotEmpty) color = imobParseColor(hex);
    } catch (_) {}
  }

  static Future<void> save(String? hex) async {
    if (hex == null || hex.isEmpty) return;
    color = imobParseColor(hex);
    try {
      await (await SharedPreferences.getInstance()).setString(_key, hex);
    } catch (_) {}
  }
}

final imobMyTenantProvider = FutureProvider.autoDispose<ImobTenant>((ref) async {
  _imobAutoRefresh(ref, every: const Duration(seconds: 30));
  final slug = ref.watch(imobActingTenantSlugProvider);
  final tenant = await ref.watch(imobGrowthRepositoryProvider).getMyTenant(tenantSlug: slug);
  if (slug == null) ImobAccentCache.save(tenant.primaryColor);
  return tenant;
});

final imobMyPlanProvider = FutureProvider.autoDispose<ImobMyPlan>((ref) {
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getMyPlan(tenantSlug: slug);
});

final imobFeedInfoProvider = FutureProvider.autoDispose<ImobFeedInfo>((ref) {
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getMyFeedInfo(tenantSlug: slug);
});

final imobKpisProvider = FutureProvider.autoDispose<ImobKpis>((ref) {
  return ref.watch(imobGrowthRepositoryProvider).adminKpis();
});

final imobPropertiesProvider = FutureProvider.autoDispose<List<ImobProperty>>((ref) {
  _imobAutoRefresh(ref);
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).listProperties(tenantSlug: slug);
});

final imobStagesProvider = FutureProvider.autoDispose<ImobStages>((ref) {
  _imobAutoRefresh(ref, every: const Duration(seconds: 60));
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getStages(tenantSlug: slug);
});

final imobFunnelProvider = Provider.autoDispose<ImobStages>(
  (ref) => ref.watch(imobStagesProvider).valueOrNull ?? ImobStages.fallback,
);

final imobLeadsProvider = FutureProvider.autoDispose<List<ImobLead>>((ref) {
  _imobAutoRefresh(ref, every: const Duration(seconds: 60));
  // Ao voltar para o app, busca na hora em vez de esperar o próximo ciclo.
  final resume = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(resume.dispose);
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).listLeads(tenantSlug: slug);
});

final imobSupportInfoProvider = FutureProvider.autoDispose<ImobSupportInfo>((ref) {
  _imobAutoRefresh(ref, every: const Duration(seconds: 60));
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getSupportInfo(tenantSlug: slug);
});

final imobTicketsProvider = FutureProvider.autoDispose<List<ImobTicket>>((ref) {
  _imobAutoRefresh(ref, every: const Duration(seconds: 20));
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).listMyTickets(tenantSlug: slug);
});

/// Triforce: todos os chamados dos clientes.
final imobAdminTicketsProvider = FutureProvider.autoDispose<List<ImobTicket>>((ref) {
  _imobAutoRefresh(ref, every: const Duration(seconds: 20));
  return ref.watch(imobGrowthRepositoryProvider).adminListTickets();
});

final imobIntegrationStatusProvider = FutureProvider.autoDispose<ImobIntegrationStatus>(
    (ref) => ref.watch(imobGrowthRepositoryProvider).adminIntegrationStatus());

final imobMarketSummaryProvider =FutureProvider.autoDispose<ImobMarketSummary>(
    (ref) => ref.watch(imobGrowthRepositoryProvider).adminMarketSummary());

final imobLeadDetailProvider = FutureProvider.autoDispose.family<ImobLeadDetail, String>((ref, id) {
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getLead(id, tenantSlug: slug);
});

final imobTasksProvider = FutureProvider.autoDispose<List<ImobTask>>((ref) {
  _imobAutoRefresh(ref);
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).listTasks(tenantSlug: slug);
});

/// Tarefas da semana que começa em [start] (agenda), inclusive as concluídas.
final imobWeekTasksProvider = FutureProvider.autoDispose.family<List<ImobTask>, DateTime>((ref, start) {
  _imobAutoRefresh(ref);
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).listTasks(
        from: start,
        to: DateTime(start.year, start.month, start.day + 7),
        tenantSlug: slug,
      );
});

final imobIntegrationsProvider = FutureProvider.autoDispose<ImobIntegrations>((ref) {
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getIntegrations(tenantSlug: slug);
});

final imobTeamProvider = FutureProvider.autoDispose<ImobTeam>((ref) {
  final slug = ref.watch(imobActingTenantSlugProvider);
  return ref.watch(imobGrowthRepositoryProvider).getTeam(tenantSlug: slug);
});
