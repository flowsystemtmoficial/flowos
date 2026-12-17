import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'infra_workspace_config.dart';

const _kGreen = Color(0xFF10B981);
const _kRed = Color(0xFFEF4444);
const _kAmber = Color(0xFFF59E0B);
const _kGray = Color(0xFF94A3B8);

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

String _date(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '—';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

(String, Color) _paymentLabel(String payment) => switch (payment) {
      'em_dia' => ('Em dia', _kGreen),
      'atrasado' => ('Atrasado', _kRed),
      'teste' => ('Em teste', _kAmber),
      _ => ('Expirado', _kGray),
    };

/// Clientes do Growth Restaurante: os restaurantes (organizações) que usam o GrillFlow,
/// com situação de pagamento e uso nos últimos 30 dias. Só leitura; o cadastro continua no FGA Admin.
class InfraGrillClientsScreen extends ConsumerStatefulWidget {
  /// Só o corpo, sem AlnScaffold/AppBar (dentro da página unificada Clientes & Leads).
  final bool embedded;

  /// Quando informado, cada restaurante ganha o botão "Usuários" (recebe o slug).
  final ValueChanged<String>? onOpenUsers;

  const InfraGrillClientsScreen({super.key, this.embedded = false, this.onOpenUsers});

  @override
  ConsumerState<InfraGrillClientsScreen> createState() => _InfraGrillClientsScreenState();
}

class _InfraGrillClientsScreenState extends ConsumerState<InfraGrillClientsScreen> {
  String _query = '';
  String _filter = 'todos';

  static const _filters = <(String, String)>[
    ('todos', 'Todos'),
    ('em_dia', 'Em dia'),
    ('teste', 'Em teste'),
    ('atrasado', 'Atrasados'),
    ('expirado', 'Expirados'),
    ('parados', 'Sem vender'),
  ];

  List<GrillRestaurant> _apply(List<GrillRestaurant> all) {
    final q = _query.trim().toLowerCase();
    return all.where((r) {
      if (q.isNotEmpty && !r.displayName.toLowerCase().contains(q) && !r.slug.toLowerCase().contains(q)) return false;
      return switch (_filter) {
        'todos' => true,
        'parados' => r.isIdle,
        final f => r.payment == f,
      };
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final async = ref.watch(grillOperationProvider);
    final body = _body(async, cfg);
    if (widget.embedded) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: body,
      );
    }
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.storefront_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Clientes', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(grillOperationProvider),
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _body(AsyncValue<GrillOperation> async, InfraWorkspaceConfig cfg) {
    return async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Não foi possível carregar os restaurantes. Só o administrador da plataforma tem acesso.\n$e',
              style: alnText(13, color: Colors.redAccent),
            ),
          ),
        ),
        data: (op) {
          final list = _apply(op.restaurants);
          final s = op.summary;
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(grillOperationProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                Text(
                  'Cada cliente é um restaurante que usa o GrillFlow (PDV). MRR conta só plano pago em dia; '
                  'teste e expirados ficam de fora.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 14),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  _Kpi(label: 'MRR (${s.paying} pagantes)', value: _brl(s.mrr), color: cfg.accent),
                  _Kpi(label: 'Restaurantes', value: '${s.total}'),
                  _Kpi(label: 'Em teste', value: '${s.trial}', color: _kAmber),
                  _Kpi(label: 'Atrasados', value: '${s.late}', color: s.late == 0 ? Colors.white : _kRed),
                  _Kpi(label: 'Vendas dos clientes (30 dias)', value: _brl(s.clientsRevenue30d), color: _kGreen),
                  _Kpi(label: 'Sem vender há 30 dias', value: '${s.idle30d}', color: s.idle30d == 0 ? Colors.white : _kAmber),
                ]),
                const SizedBox(height: 14),
                SizedBox(
                  width: 320,
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    style: alnText(13),
                    decoration: const InputDecoration(
                      hintText: 'Buscar restaurante',
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final (id, label) in _filters)
                    ChoiceChip(
                      label: Text(label),
                      selected: _filter == id,
                      onSelected: (_) => setState(() => _filter = id),
                    ),
                ]),
                const SizedBox(height: 14),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Text(
                        op.restaurants.isEmpty ? 'Nenhum restaurante cadastrado no GrillFlow ainda.' : 'Nenhum restaurante neste filtro.',
                        style: alnText(13, color: kAlnTextSec),
                      ),
                    ),
                  ),
                for (final r in list) ...[
                  _RestaurantCard(
                    restaurant: r,
                    onOpenUsers: widget.onOpenUsers == null ? null : () => widget.onOpenUsers!(r.slug),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          );
        },
    );
  }
}

class _RestaurantCard extends StatelessWidget {
  final GrillRestaurant restaurant;
  final VoidCallback? onOpenUsers;
  const _RestaurantCard({required this.restaurant, this.onOpenUsers});

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    final (label, color) = _paymentLabel(r.payment);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(r.displayName, style: alnText(15, weight: FontWeight.w800), overflow: TextOverflow.ellipsis),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
            child: Text(label, style: alnText(11.5, weight: FontWeight.w800, color: color)),
          ),
        ]),
        const SizedBox(height: 2),
        Text(
          '${r.slug} · cliente desde ${_date(r.createdAt)} · acesso até ${_date(r.accessUntil)}',
          style: alnText(11.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 18, runSpacing: 6, children: [
          _Stat('Mensalidade', r.isPaying ? _brl(r.monthlyFee) : '—'),
          _Stat('Vendas 30 dias', '${r.sales30d}'),
          _Stat('Receita 30 dias', _brl(r.revenue30d)),
          _Stat('Ticket médio', r.sales30d > 0 ? _brl(r.averageTicket) : '—'),
          _Stat('Última venda', _date(r.lastSaleAt)),
          _Stat('Cardápio ativo', '${r.activeMenuItems} itens'),
          _Stat('Clientes', '${r.activeCustomers}'),
          if (r.openCreditCount > 0) _Stat('Fiado em aberto', _brl(r.openCreditTotal)),
        ]),
        if (onOpenUsers != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: kAlnBorder),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: onOpenUsers,
              icon: const Icon(Icons.people_outline_rounded, size: 16, color: Color(0xFFFF6B00)),
              label: Text('Usuários', style: alnText(12, weight: FontWeight.w600)),
            ),
          ),
        if (r.isIdle && !r.isTrial)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, size: 15, color: _kAmber),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Sem vendas nos últimos 30 dias: risco de cancelamento.',
                    style: alnText(12, color: _kAmber)),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: alnText(13.5, weight: FontWeight.w700)),
        Text(label, style: alnText(11, color: kAlnTextSec)),
      ]);
}

class _Kpi extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Kpi({required this.label, required this.value, this.color = Colors.white});

  @override
  Widget build(BuildContext context) => Container(
        width: 200,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: alnText(19, weight: FontWeight.w800, color: color)),
          Text(label, style: alnText(11.5, color: kAlnTextSec)),
        ]),
      );
}
