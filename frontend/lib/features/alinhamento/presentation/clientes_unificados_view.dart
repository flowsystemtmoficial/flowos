import 'package:flutter/material.dart';
import 'infra_workspace_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/core/network/convex_client.dart';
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
      ativo: r.payment != 'expirado' && !r.suspended,
      saude: saude,
      pagamento: pagLabel,
      pagamentoCor: pagCor,
      mensal: r.isPaying ? r.monthlyFee : 0,
      paga: r.isPaying && r.monthlyFee > 0,
      atrasado: r.isLate,
      plano: grillPlanLabel(r.plan),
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

  /// Abre o detalhe (Gerenciar) de um cliente ImobGrowth.
  final void Function(String tenantId) onManageImob;

  /// Abre o detalhe (Gerenciar) de um restaurante do Growth Restaurante, pelo slug.
  final void Function(String slug) onManageGrill;

  const ClientesUnificadosView({super.key, required this.onManageImob, required this.onManageGrill});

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

  Future<void> _alternarGrill(GrillRestaurant r) async {
    final suspender = !r.suspended;
    try {
      await ref
          .read(convexClientProvider)
          .mutation('grill:adminUpdateRestaurant', {'slug': r.slug, 'status': suspender ? 'suspended' : 'active'});
      ref.invalidate(grillOperationProvider);
      if (mounted) _snack(context, suspender ? '${r.displayName} suspenso (app bloqueado).' : '${r.displayName} reativado.');
    } catch (e) {
      if (mounted) _snack(context, 'Erro: ${'$e'.replaceFirst('Exception: ', '')}', error: true);
    }
  }

  Future<void> _resetarSenha(_Cliente c) async {
    final login = c.isImob ? c.tenant!.loginEmail : null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Resetar senha'),
        content: Text(
          'Gerar uma senha temporária para ${c.nome}${login != null ? ' ($login)' : ''}? '
          'A senha atual deixa de funcionar e o cliente precisará trocá-la no próximo login.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Resetar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final String email;
      final String senha;
      if (c.isImob) {
        final r = await ref.read(imobGrowthRepositoryProvider).adminResetPassword(c.tenant!.id);
        email = r.email;
        senha = r.tempPassword;
      } else {
        final res = Map<String, dynamic>.from(
            await ref.read(convexClientProvider).mutation('grill:adminResetPassword', {'slug': c.slug}) as Map);
        email = '${res['email'] ?? ''}';
        senha = '${res['tempPassword'] ?? ''}';
      }
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Senha temporária gerada'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Login: $email'),
            const SizedBox(height: 8),
            SelectableText(senha, style: alnText(22, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('Ela só aparece agora. Envie ao cliente; ele troca no primeiro acesso.',
                style: alnText(12, color: kAlnTextSec)),
          ]),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: senha));
                _snack(ctx, 'Senha copiada.');
              },
              child: const Text('Copiar'),
            ),
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
          ],
        ),
      );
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
                onGerenciar: c.isImob ? () => widget.onManageImob(c.tenant!.id) : () => widget.onManageGrill(c.slug),
                onAlternar: c.isImob ? () => _alternarImob(c.tenant!) : () => _alternarGrill(c.restaurante!),
                onResetarSenha: c.isImob && c.tenant!.loginEmail == null ? null : () => _resetarSenha(c),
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
  final VoidCallback? onGerenciar;
  final VoidCallback? onAlternar;
  final VoidCallback? onResetarSenha;
  const _ClienteCard({required this.cliente, this.onGerenciar, this.onAlternar, this.onResetarSenha});

  @override
  Widget build(BuildContext context) {
    final c = cliente;
    final infraCor = c.isImob ? kImobCor : kGrillCor;
    final (sCor, sTxt) = _saudeInfo(c.saude);
    final site = c.isImob ? ImobUrls.site(c.tenant!) : null;
    // Restaurante só aparece como "suspenso" se o admin suspendeu (teste expirado não é suspensão).
    final podeSuspender = c.isImob ? c.ativo : !c.restaurante!.suspended;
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
                  if (onResetarSenha != null)
                    _Acao(icone: Icons.lock_reset_rounded, rotulo: 'Resetar senha', cor: infraCor, onTap: onResetarSenha!),
                  if (onAlternar != null)
                    _Acao(
                      icone: podeSuspender ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                      rotulo: podeSuspender ? 'Suspender' : 'Reativar',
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
