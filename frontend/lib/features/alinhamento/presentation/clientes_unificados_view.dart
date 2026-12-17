import 'package:flutter/material.dart';
import 'infra_workspace_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';
import 'triforce_imobgrowth_clients_screen.dart' show ImobTenantHealth;

/// Chaves das infras (iguais ao `key` de InfraWorkspaceConfig).
const kInfraImob = 'imobgrowth';
const kInfraGrill = 'growth-restaurante';

const kImobCor = Color(0xFF0EA5E9);
const kGrillCor = Color(0xFFFF6B00);

const _kVerde = Color(0xFF10B981);
const _kAmarelo = Color(0xFFF59E0B);
const _kVermelho = Color(0xFFEF4444);
const _kCinza = Color(0xFF94A3B8);

String _brl(double v) {
  final cents = (v * 100).round();
  final intPart = (cents.abs() ~/ 100).toString();
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write('.');
    buf.write(intPart[i]);
  }
  return 'R\$ ${cents < 0 ? '-' : ''}$buf,${(cents.abs() % 100).toString().padLeft(2, '0')}';
}

void _snack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
  ));
}

/// Um cliente de qualquer infra, já normalizado para a lista unificada.
class _Cliente {
  final String infra;
  final String nome;
  final String sub;
  final Color cor;
  final String? logoUrl;
  final bool ativo;

  /// verde | amarelo | vermelho | teste | inativo
  final String saude;
  final String pagamento;
  final Color pagamentoCor;
  final double mensal;
  final bool paga;
  final bool atrasado;
  final String plano;
  final List<(IconData, String)> meta;
  final ImobTenant? tenant;
  final GrillRestaurant? restaurante;

  const _Cliente({
    required this.infra,
    required this.nome,
    required this.sub,
    required this.cor,
    required this.ativo,
    required this.saude,
    required this.pagamento,
    required this.pagamentoCor,
    required this.mensal,
    required this.paga,
    required this.atrasado,
    required this.plano,
    required this.meta,
    this.logoUrl,
    this.tenant,
    this.restaurante,
  });

  bool get isImob => infra == kInfraImob;
  String get slug => isImob ? tenant!.slug : restaurante!.slug;

  factory _Cliente.imob(ImobTenant t) {
    final pagCor = switch (t.paymentStatus) {
      'em_dia' => _kVerde,
      'atrasado' => _kVermelho,
      'cortesia' => const Color(0xFFA78BFA),
      _ => _kCinza,
    };
    return _Cliente(
      infra: kInfraImob,
      nome: t.name,
      sub: [t.loginEmail ?? 'sem login', if (t.city != null) t.city!].join(' · '),
      cor: t.color,
      logoUrl: t.logoUrl,
      ativo: t.isActive,
      saude: t.health,
      pagamento: (kImobPaymentStatuses[t.paymentStatus] ?? t.paymentStatus).toUpperCase(),
      pagamentoCor: pagCor,
      mensal: t.isPaying ? t.monthlyFee : 0,
      paga: t.isPaying && t.monthlyFee > 0,
      atrasado: t.isActive && t.paymentStatus == 'atrasado',
      plano: t.planName ?? 'Sem plano',
      meta: [
        (Icons.home_work_outlined, '${t.propertyCount} imóveis (${t.publishedCount} no site)'),
        (Icons.mark_chat_unread_outlined, '${t.leadsMonth} leads · ${t.whatsappClicksMonth} cliques no mês'),
        (Icons.schedule_rounded, t.lastSeenLabel),
        (Icons.checklist_rounded, 'Onboarding ${t.onboardingDone}/${t.onboarding.length}'),
      ],
      tenant: t,
    );
  }

  factory _Cliente.grill(GrillRestaurant r) {
    final saude = switch (r.payment) {
      'expirado' => 'inativo',
      'atrasado' => 'vermelho',
      'teste' => 'teste',
      _ => r.isIdle ? 'amarelo' : 'verde',
    };
    final (pagLabel, pagCor) = switch (r.payment) {
      'em_dia' => ('EM DIA', _kVerde),
      'atrasado' => ('ATRASADO', _kVermelho),
      'teste' => ('EM TESTE', _kAmarelo),
      _ => ('EXPIRADO', _kCinza),
    };
    return _Cliente(
      infra: kInfraGrill,
      nome: r.displayName,
      sub: r.slug,
      cor: kGrillCor,
      ativo: r.payment != 'expirado',
      saude: saude,
      pagamento: pagLabel,
      pagamentoCor: pagCor,
      mensal: r.isPaying ? r.monthlyFee : 0,
      paga: r.isPaying && r.monthlyFee > 0,
      atrasado: r.isLate,
      plano: (r.plan ?? '').trim().isEmpty ? 'GrillFlow' : r.plan!.trim(),
      meta: [
        (Icons.point_of_sale_rounded, '${r.sales30d} vendas · ${_brl(r.revenue30d)} em 30 dias'),
        (Icons.restaurant_menu_rounded, '${r.activeMenuItems} itens no cardápio'),
        if (r.openCreditCount > 0) (Icons.receipt_long_rounded, 'Fiado ${_brl(r.openCreditTotal)}'),
      ],
      restaurante: r,
    );
  }
}

(Color, String) _saudeInfo(String s) => switch (s) {
      'verde' => (_kVerde, 'Saudável'),
      'amarelo' => (_kAmarelo, 'Atenção'),
      'vermelho' => (_kVermelho, 'Em risco'),
      'teste' => (_kAmarelo, 'Em teste'),
      _ => (_kCinza, 'Inativo'),
    };

/// Visão unificada: a carteira das duas infraestruturas (ImobGrowth + Growth Restaurante) numa lista só,
/// com KPIs consolidados, distribuição de receita e saúde, busca, filtros e ações por cliente.
class ClientesUnificadosView extends ConsumerStatefulWidget {
  /// Abre a aba Usuários da infra, já filtrada pelo cliente (slug).
  final void Function(String infra, String orgSlug) onOpenUsers;

  /// Abre o detalhe (Gerenciar) de um cliente ImobGrowth.
  final void Function(String tenantId) onManageImob;

  const ClientesUnificadosView({super.key, required this.onOpenUsers, required this.onManageImob});

  @override
  ConsumerState<ClientesUnificadosView> createState() => _ClientesUnificadosViewState();
}

class _ClientesUnificadosViewState extends ConsumerState<ClientesUnificadosView> {
  final _search = TextEditingController();
  String _filtro = 'todos';

  static const _filtros = <(String, String)>[
    ('todos', 'Todos'),
    ('pagantes', 'Pagantes'),
    ('atrasados', 'Atrasados'),
    ('risco', 'Em risco / atenção'),
    ('teste', 'Em teste'),
    ('inativos', 'Suspensos / inativos'),
  ];

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _atualizar() {
    ref.invalidate(imobAdminTenantsProvider);
    ref.invalidate(grillOperationProvider);
  }

  List<_Cliente> _aplicar(List<_Cliente> todos) {
    final q = _search.text.trim().toLowerCase();
    return todos.where((c) {
      final ok = switch (_filtro) {
        'pagantes' => c.paga,
        'atrasados' => c.atrasado,
        'risco' => c.saude == 'vermelho' || c.saude == 'amarelo',
        'teste' => c.saude == 'teste',
        'inativos' => !c.ativo,
        _ => true,
      };
      if (!ok) return false;
      if (q.isEmpty) return true;
      final extra = c.isImob ? [c.tenant!.customDomain, c.tenant!.city] : [c.restaurante!.name];
      return [c.nome, c.slug, c.sub, ...extra].whereType<String>().any((v) => v.toLowerCase().contains(q));
    }).toList()
      ..sort((a, b) {
        // Quem precisa de atenção primeiro, depois maior mensalidade.
        int peso(_Cliente c) => c.atrasado ? 0 : (c.saude == 'vermelho' ? 1 : (c.saude == 'amarelo' ? 2 : 3));
        final p = peso(a).compareTo(peso(b));
        return p != 0 ? p : b.mensal.compareTo(a.mensal);
      });
  }

  Future<void> _alternarImob(ImobTenant t) async {
    final next = t.isActive ? 'suspended' : 'active';
    try {
      await ref.read(imobGrowthRepositoryProvider).adminUpdateTenant(t.id, {'status': next});
      ref.invalidate(imobAdminTenantsProvider);
      if (mounted) _snack(context, next == 'active' ? '${t.name} reativado.' : '${t.name} suspenso (site e app bloqueados).');
    } catch (e) {
      if (mounted) _snack(context, 'Erro: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final imob = ref.watch(imobAdminTenantsProvider);
    final grill = ref.watch(grillOperationProvider);

    if (imob.isLoading && grill.isLoading && !imob.hasValue && !grill.hasValue) {
      return const Center(child: CircularProgressIndicator());
    }

    final todos = <_Cliente>[
      for (final t in imob.valueOrNull ?? const <ImobTenant>[]) _Cliente.imob(t),
      for (final r in grill.valueOrNull?.restaurants ?? const <GrillRestaurant>[]) _Cliente.grill(r),
    ];
    final lista = _aplicar(todos);

    final pagantes = todos.where((c) => c.paga).toList();
    final mrr = pagantes.fold<double>(0, (s, c) => s + c.mensal);
    final mrrImob = pagantes.where((c) => c.isImob).fold<double>(0, (s, c) => s + c.mensal);
    final mrrGrill = mrr - mrrImob;
    final ativos = todos.where((c) => c.ativo).length;
    final atrasados = todos.where((c) => c.atrasado).toList();
    final valorAtrasado = atrasados.fold<double>(0, (s, c) => s + (c.tenant?.monthlyFee ?? c.restaurante?.monthlyFee ?? 0));
    int saude(String s) => todos.where((c) => c.saude == s).length;
    final risco = saude('vermelho');

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: () async => _atualizar(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            if (imob.hasError) _Aviso('${infraDisplayName(ref, InfraWorkspaceConfig.imobgrowth)}: não foi possível carregar os clientes (${imob.error}).'),
            if (grill.hasError)
              _Aviso('${infraDisplayName(ref, InfraWorkspaceConfig.growthRestaurante)}: não foi possível carregar os restaurantes. Só o administrador da plataforma tem acesso.'),
            Wrap(spacing: 10, runSpacing: 10, children: [
              _Kpi(icon: Icons.payments_rounded, valor: _brl(mrr), rotulo: 'MRR total (${pagantes.length} pagantes)', cor: _kVerde),
              _Kpi(
                icon: Icons.sell_rounded,
                valor: pagantes.isEmpty ? '—' : _brl(mrr / pagantes.length),
                rotulo: 'Ticket médio',
              ),
              _Kpi(icon: Icons.verified_user_rounded, valor: '$ativos', rotulo: 'Clientes ativos (de ${todos.length})'),
              _Kpi(
                icon: Icons.warning_amber_rounded,
                valor: '${atrasados.length}',
                rotulo: 'Atrasados (${_brl(valorAtrasado)})',
                cor: atrasados.isEmpty ? null : _kVermelho,
              ),
              _Kpi(
                icon: Icons.monitor_heart_rounded,
                valor: '$risco',
                rotulo: 'Em risco',
                cor: risco == 0 ? null : _kAmarelo,
              ),
            ]),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, c) {
              final largo = c.maxWidth > 760;
              final receita = _Painel(
                titulo: 'Receita recorrente por infra',
                child: _StackBar(
                  vazio: 'Sem receita recorrente ainda.',
                  fatias: [
                    (infraDisplayName(ref, InfraWorkspaceConfig.imobgrowth), mrrImob, kImobCor, _brl(mrrImob)),
                    (infraDisplayName(ref, InfraWorkspaceConfig.growthRestaurante), mrrGrill, kGrillCor, _brl(mrrGrill)),
                  ],
                ),
              );
              final carteira = _Painel(
                titulo: 'Saúde da carteira',
                child: _StackBar(
                  vazio: 'Nenhum cliente ainda.',
                  fatias: [
                    ('Saudável', saude('verde').toDouble(), _kVerde, '${saude('verde')}'),
                    ('Atenção', saude('amarelo').toDouble(), _kAmarelo, '${saude('amarelo')}'),
                    ('Em risco', saude('vermelho').toDouble(), _kVermelho, '${saude('vermelho')}'),
                    ('Em teste', saude('teste').toDouble(), const Color(0xFFFBBF24), '${saude('teste')}'),
                    ('Inativo', saude('inativo').toDouble(), _kCinza, '${saude('inativo')}'),
                  ],
                ),
              );
              return largo
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: receita),
                      const SizedBox(width: 10),
                      Expanded(child: carteira),
                    ])
                  : Column(children: [receita, const SizedBox(height: 10), carteira]);
            }),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  style: alnText(13),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Buscar por nome, slug, domínio ou e-mail',
                    hintStyle: alnText(13, color: kAlnTextSec),
                    prefixIcon: const Icon(Icons.search_rounded, color: kAlnTextSec, size: 20),
                    filled: true,
                    fillColor: kAlnSurface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Atualizar',
                onPressed: _atualizar,
                icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (id, rotulo) in _filtros)
                ChoiceChip(label: Text(rotulo), selected: _filtro == id, onSelected: (_) => setState(() => _filtro = id)),
            ]),
            const SizedBox(height: 14),
            if (lista.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: kAlnBorder),
                ),
                child: Text(
                  todos.isEmpty ? 'Nenhum cliente nas duas infraestruturas ainda. Peça ao TRI para cadastrar.' : 'Nenhum cliente neste filtro.',
                  style: alnText(13.5, color: kAlnTextSec),
                ),
              ),
            for (final c in lista)
              _ClienteCard(
                cliente: c,
                onUsuarios: () => widget.onOpenUsers(c.infra, c.slug),
                onGerenciar: c.isImob ? () => widget.onManageImob(c.tenant!.id) : null,
                onAlternar: c.isImob ? () => _alternarImob(c.tenant!) : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  final String texto;
  const _Aviso(this.texto);

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _kAmarelo.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _kAmarelo.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          const Icon(Icons.info_outline_rounded, size: 16, color: _kAmarelo),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: alnText(12, color: _kAmarelo))),
        ]),
      );
}

class _Kpi extends StatelessWidget {
  final IconData icon;
  final String valor;
  final String rotulo;
  final Color? cor;
  const _Kpi({required this.icon, required this.valor, required this.rotulo, this.cor});

  @override
  Widget build(BuildContext context) => Container(
        width: 200,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Row(children: [
          Icon(icon, color: cor ?? kImobCor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(valor, style: alnText(20, weight: FontWeight.w800, color: cor ?? Colors.white)),
              Text(rotulo, style: alnText(11.5, color: kAlnTextSec)),
            ]),
          ),
        ]),
      );
}

class _Painel extends StatelessWidget {
  final String titulo;
  final Widget child;
  const _Painel({required this.titulo, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo, style: alnText(12.5, weight: FontWeight.w800, color: kAlnTextSec)),
          const SizedBox(height: 10),
          child,
        ]),
      );
}

/// Barra empilhada proporcional + legenda: (rótulo, valor, cor, texto exibido).
class _StackBar extends StatelessWidget {
  final List<(String, double, Color, String)> fatias;
  final String vazio;
  const _StackBar({required this.fatias, required this.vazio});

  @override
  Widget build(BuildContext context) {
    final total = fatias.fold<double>(0, (s, f) => s + f.$2);
    if (total <= 0) return Text(vazio, style: alnText(12.5, color: kAlnTextSec));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 12,
          child: Row(children: [
            for (final f in fatias)
              if (f.$2 > 0) Expanded(flex: (f.$2 / total * 1000).round().clamp(1, 1000), child: Container(color: f.$3)),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 16, runSpacing: 6, children: [
        for (final f in fatias)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(color: f.$3, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text('${f.$1}  ', style: alnText(12, color: kAlnTextSec)),
            Text(f.$4, style: alnText(12, weight: FontWeight.w800)),
          ]),
      ]),
    ]);
  }
}

class _Chip extends StatelessWidget {
  final String texto;
  final Color cor;
  final IconData? icone;
  const _Chip(this.texto, this.cor, {this.icone});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: cor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icone != null) ...[Icon(icone, size: 10, color: cor), const SizedBox(width: 5)],
          Text(texto, style: alnText(10, weight: FontWeight.w800, color: cor)),
        ]),
      );
}

class _ClienteCard extends StatelessWidget {
  final _Cliente cliente;
  final VoidCallback onUsuarios;
  final VoidCallback? onGerenciar;
  final VoidCallback? onAlternar;
  const _ClienteCard({required this.cliente, required this.onUsuarios, this.onGerenciar, this.onAlternar});

  @override
  Widget build(BuildContext context) {
    final c = cliente;
    final infraCor = c.isImob ? kImobCor : kGrillCor;
    final (sCor, sTxt) = _saudeInfo(c.saude);
    final site = c.isImob ? ImobUrls.site(c.tenant!) : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.ativo ? kAlnBorder : const Color(0xFF7F1D1D)),
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 4,
            decoration: BoxDecoration(
              color: infraCor,
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(14)),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: c.cor.withValues(alpha: 0.2),
                    backgroundImage: c.logoUrl != null ? NetworkImage(c.logoUrl!) : null,
                    child: c.logoUrl == null
                        ? Text(c.nome.isEmpty ? '?' : c.nome[0].toUpperCase(),
                            style: alnText(16, weight: FontWeight.w800, color: c.cor))
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.nome, style: alnText(15, weight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                      Text(c.sub, style: alnText(12, color: kAlnTextSec), overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Wrap(spacing: 6, runSpacing: 4, alignment: WrapAlignment.end, children: [
                    _Chip(c.isImob ? 'IMOBGROWTH' : 'GROWTH RESTAURANTE', infraCor,
                        icone: c.isImob ? Icons.real_estate_agent_rounded : Icons.restaurant_rounded),
                    _Chip(sTxt.toUpperCase(), sCor, icone: Icons.circle),
                  ]),
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  _Chip(c.pagamento, c.pagamentoCor),
                  Text(
                    [c.plano, if (c.mensal > 0) '${_brl(c.mensal)}/mês'].join(' · '),
                    style: alnText(12.5, weight: FontWeight.w700),
                  ),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 14, runSpacing: 6, children: [
                  for (final (icone, texto) in c.meta)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icone, size: 15, color: kAlnTextSec),
                      const SizedBox(width: 5),
                      Text(texto, style: alnText(12, color: kAlnTextSec)),
                    ]),
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  _Acao(icone: Icons.people_outline_rounded, rotulo: 'Usuários', cor: infraCor, onTap: onUsuarios),
                  if (onGerenciar != null)
                    _Acao(icone: Icons.edit_rounded, rotulo: 'Gerenciar', cor: infraCor, onTap: onGerenciar!),
                  if (site != null) ...[
                    _Acao(
                      icone: Icons.copy_rounded,
                      rotulo: 'Copiar link do site',
                      cor: infraCor,
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: site));
                        _snack(context, 'Link copiado: $site');
                      },
                    ),
                    _Acao(
                      icone: Icons.open_in_new_rounded,
                      rotulo: 'Abrir site',
                      cor: infraCor,
                      onTap: () => launchUrl(Uri.parse(site), mode: LaunchMode.externalApplication),
                    ),
                  ],
                  if (onAlternar != null)
                    _Acao(
                      icone: c.ativo ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                      rotulo: c.ativo ? 'Suspender' : 'Reativar',
                      cor: infraCor,
                      onTap: onAlternar!,
                    ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Acao extends StatelessWidget {
  final IconData icone;
  final String rotulo;
  final Color cor;
  final VoidCallback onTap;
  const _Acao({required this.icone, required this.rotulo, required this.cor, required this.onTap});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: kAlnBorder),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onTap,
        icon: Icon(icone, size: 16, color: cor),
        label: Text(rotulo, style: alnText(12, weight: FontWeight.w600)),
      );
}
