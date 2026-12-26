import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/features/imobgrowth/data/imob_deals.dart';
import 'package:flow_os/features/imobgrowth/data/imob_network.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_notifications_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_top_bar.dart';

const _kSources = {
  'form': 'Site',
  'manual': 'Cadastro manual',
  'olx': 'Portais (Grupo OLX)',
  'integracao': 'Integrações',
  'whatsapp': 'WhatsApp',
  'importado': 'Importados',
};

/// Indicadores: imóveis, pendências, desempenho e metas para todos; vendas, funil, origem e
/// comissões só para o gestor.
class ImobDashboardScreen extends ConsumerStatefulWidget {
  const ImobDashboardScreen({super.key});

  @override
  ConsumerState<ImobDashboardScreen> createState() => _ImobDashboardScreenState();
}

class _ImobDashboardScreenState extends ConsumerState<ImobDashboardScreen> {
  int _days = 30;
  bool _more = false;

  Widget _card(String title, List<Widget> children) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.imob.surface,
          borderRadius: BorderRadius.circular(context.imob.card(20)),
          border: Border.all(color: context.imob.border),
        ),
        // Os ListTile pintam o toque no Material mais próximo: sem este, o fundo do cartão o esconde.
        child: Material(
          type: MaterialType.transparency,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: imobText(14, weight: FontWeight.w900)),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      );

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: Text(label, style: imobText(13))),
          Text(value, style: imobText(13, weight: FontWeight.w800)),
        ]),
      );

  String _rate(int part, int total) => total == 0 ? '0%' : '${(part * 100 / total).round()}%';

  String _views(int views, int leads) => '$views vis.${leads > 0 ? ' · $leads lead${leads == 1 ? '' : 's'}' : ''}';

  String _duration(int? minutes) {
    if (minutes == null) return '—';
    if (minutes < 60) return '$minutes min';
    if (minutes < 1440) return '${minutes ~/ 60}h ${minutes % 60}min';
    return '${(minutes / 1440).round()} dia(s)';
  }

  Widget _stat(String label, int value, {Color? color}) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(context.imob.card(14)),
          onTap: () => context.go('/imobgrowth/imoveis'),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color?.withValues(alpha: 0.12) ?? context.imob.surfaceAlt,
              borderRadius: BorderRadius.circular(context.imob.card(14)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(12, color: context.imob.textSec)),
              const SizedBox(height: 4),
              Text('$value', style: imobText(20, weight: FontWeight.w900, color: color ?? context.imob.text)),
            ]),
          ),
        ),
      );

  Widget _propertiesCard(List<ImobProperty> all) {
    final now = DateTime.now();
    final month = now.subtract(const Duration(days: 30));
    final old = now.subtract(const Duration(days: 90));
    final active = all.where((p) => p.status == 'available').toList();
    final fresh = all.where((p) => p.createdAt?.isAfter(month) ?? false).length;
    return _card('Imóveis ativos', [
      Row(children: [
        Expanded(child: Text('${active.length}', style: imobText(36, weight: FontWeight.w900))),
        if (fresh > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: context.imob.success.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(context.imob.card(10)),
            ),
            child: Text('+$fresh novo${fresh == 1 ? '' : 's'}', style: imobText(12, weight: FontWeight.w700, color: context.imob.success)),
          ),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        _stat('Exclusivos', active.where((p) => p.exclusive).length),
        const SizedBox(width: 10),
        _stat('Desatualizados', active.where((p) => p.updatedAt?.isBefore(old) ?? false).length, color: context.imob.danger),
      ]),
    ]);
  }

  /// Itens secundários: no celular ficam atrás de "Ver mais".
  Widget _siteCard(List<ImobProperty> all) => _card('Seu site', [
        _link('Imóveis sem foto', all.where((p) => p.status == 'available' && p.photoUrls.isEmpty).length, '/imobgrowth/imoveis'),
        _link('Imóveis fora do site', all.where((p) => p.status == 'hidden').length, '/imobgrowth/imoveis'),
      ]);

  Widget _link(String label, int count, String path) => ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: Text('$count', style: imobText(18, weight: FontWeight.w900)),
        title: Text(label, style: imobText(13)),
        trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
        onTap: () => context.go(path),
      );

  Widget _pendingCard(List<ImobLead> leads, bool isManager) {
    final tasks = ref.watch(imobTasksProvider).valueOrNull ?? const <ImobTask>[];
    final unassigned = leads.where((l) => !l.isClick && l.assignedTo == null && ref.watch(imobFunnelProvider).isOpen(l)).length;
    return _card('Pendências', [
      if (isManager) _link('Leads aguardando transferência', unassigned, '/imobgrowth/transferir'),
      _link('Atendimentos com pendências', imobWaitingLeads(leads, ref.watch(imobFunnelProvider).entry).length, '/imobgrowth/leads'),
      _link('Tarefas atrasadas', tasks.where((t) => t.isLate).length, '/imobgrowth/agenda'),
    ]);
  }

  /// Some quando a roleta está desligada (ou a API ainda não tem a fila).
  Widget _queueCard(bool isManager) {
    final queue = ref.watch(imobQueueProvider).valueOrNull;
    if (queue == null || !queue.enabled) return const SizedBox.shrink();
    final position = queue.position;
    final text = position == null
        ? 'Você não está no rodízio'
        : (position == 1 ? 'Você é o próximo' : 'Você é o $positionº da fila');
    return _card('Fila de transferência', [
      ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(text,
            style: imobText(18, weight: FontWeight.w900, color: position == 1 ? context.imob.success : context.imob.text)),
        subtitle: Text('${queue.total} no rodízio de novos leads', style: imobText(12, color: context.imob.textSec)),
        trailing: isManager ? Icon(Icons.chevron_right_rounded, color: context.imob.textSec) : null,
        onTap: isManager ? () => context.go('/imobgrowth/equipe') : null,
      ),
    ]);
  }

  Widget _performanceCard(List<ImobLead> leads) {
    final since = DateTime.now().subtract(const Duration(days: 30));
    final recent = [
      for (final l in leads)
        if (!l.isClick && (l.createdAt?.isAfter(since) ?? false)) l,
    ];
    var interval = 'Nenhum lead nos últimos 30 dias';
    if (recent.isNotEmpty) {
      final minutes = (30 * 24 * 60 / recent.length).round();
      final days = minutes ~/ (24 * 60);
      final hours = (minutes % (24 * 60)) ~/ 60;
      interval = 'Um lead a cada ${[
        if (days > 0) '$days d',
        if (hours > 0) '$hours h',
        if (days == 0) '${minutes % 60} min',
      ].join(' ')}';
    }
    final answered = recent.where((l) => l.status != ref.watch(imobFunnelProvider).entry).length;
    return _card('Desempenho (30 dias)', [
      Text(interval, style: imobText(16, weight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text('${_rate(answered, recent.length)} dos leads atendidos', style: imobText(16, weight: FontWeight.w800)),
    ]);
  }

  Future<void> _editGoals(ImobGoals goals) async {
    final fields = {
      for (final (key, _, _) in kImobGoalItems) key: TextEditingController(text: '${goals[key] ?? 0}'),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.imob.surface,
        title: Text('Metas do mês', style: imobText(16, weight: FontWeight.w800)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final (key, _, label) in kImobGoalItems)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextField(
                  controller: fields[key],
                  keyboardType: TextInputType.number,
                  style: imobText(14),
                  decoration: imobInput(context, label),
                ),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    final values = {for (final e in fields.entries) e.key: int.tryParse(e.value.text.trim())};
    for (final c in fields.values) {
      c.dispose();
    }
    if (ok != true || !mounted) return;
    if (values.values.any((v) => v == null || v < 0)) {
      imobSnack(context, 'Informe números inteiros.', error: true);
      return;
    }
    try {
      await imobSaveGoals(ref.read(imobDealsRepositoryProvider), {for (final e in values.entries) e.key: e.value!});
      ref.invalidate(imobGoalsProvider);
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  /// Barra preenchida com o realizado; a meta fica na ponta direita.
  Widget _goal(String label, int done, int target, Color accent) {
    final factor = target == 0 ? 0.0 : (done / target).clamp(0, 1).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: imobText(13)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(context.imob.card(10)),
          child: SizedBox(
            height: 30,
            child: Stack(fit: StackFit.expand, children: [
              ColoredBox(color: context.imob.surfaceAlt),
              if (done > 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    // Largura mínima para o número caber dentro da barra.
                    widthFactor: factor < 0.14 ? 0.14 : factor,
                    heightFactor: 1,
                    child: Container(
                      color: accent,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 8),
                      child: Text('$done', style: imobText(12, weight: FontWeight.w800, color: imobOn(accent))),
                    ),
                  ),
                ),
              if (factor < 0.85)
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(target == 0 ? 'sem meta' : '$target', style: imobText(12, color: context.imob.textSec)),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }

  /// Some quando a API ainda não tem metas.
  Widget _goalsCard(Color accent, bool isManager) {
    final goals = ref.watch(imobGoalsProvider).valueOrNull;
    if (goals == null) return const SizedBox.shrink();
    return _card('Metas de vendas', [
      for (final (key, done, label) in kImobGoalItems) _goal(label, goals[done] ?? 0, goals[key] ?? 0, accent),
      if (isManager)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: () => _editGoals(goals), child: const Text('Definir metas')),
        ),
    ]);
  }

  /// Logo, sino e saudação no celular.
  Widget _greeting(Color accent) {
    final tenant = ref.watch(imobMyTenantProvider).valueOrNull;
    final user = ref.watch(currentUserProvider);
    final notifications = imobNotificationCount(ref);
    final brand = tenant?.appName?.isNotEmpty == true ? tenant!.appName! : (tenant?.name ?? '');
    final logo = tenant?.logoUrl ?? '';
    final name = (user?.name?.isNotEmpty == true ? user!.name! : tenant?.ownerName ?? '').trim().split(' ').first;
    final hour = DateTime.now().hour;
    final hello = hour < 12 ? 'Bom dia' : (hour < 18 ? 'Boa tarde' : 'Boa noite');
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            if (logo.isNotEmpty) ...[
              CircleAvatar(radius: 16, backgroundImage: CachedNetworkImageProvider(logo), backgroundColor: context.imob.surfaceAlt),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(brand, maxLines: 1, overflow: TextOverflow.ellipsis, style: imobText(18, weight: FontWeight.w900, color: accent)),
            ),
            IconButton(
              tooltip: 'Notificações',
              onPressed: () => context.go('/imobgrowth/notificacoes'),
              icon: Badge(
                isLabelVisible: notifications > 0,
                label: Text(notifications > 99 ? '99+' : '$notifications'),
                child: Icon(Icons.notifications_none_rounded, color: context.imob.textSec),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(name.isEmpty ? hello : '$hello, $name', style: imobText(20, weight: FontWeight.w800)),
        ]),
      ),
    );
  }

  Widget _shortcut(IconData icon, String label, Color color, Color foreground, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(context.imob.card(14)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 120,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, size: 22, color: foreground),
                  const SizedBox(height: 14),
                  Text(label, style: imobText(13.5, weight: FontWeight.w800, color: foreground)),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _shortcuts(Color accent) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 6, 12),
        child: Row(children: [
          _shortcut(Icons.add_rounded, 'Novo', accent, imobOn(accent), () => showImobCreateSheet(context, accent)),
          _shortcut(Icons.people_outline_rounded, 'Clientes', context.imob.surface, context.imob.text,
              () => context.go('/imobgrowth/clientes')),
          _shortcut(Icons.event_outlined, 'Agenda', context.imob.surface, context.imob.text, () => context.go('/imobgrowth/agenda')),
        ]),
      );

  List<Widget> _managerCards(Color accent) => [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 30, label: Text('30 dias')),
              ButtonSegment(value: 90, label: Text('90 dias')),
              ButtonSegment(value: 365, label: Text('1 ano')),
            ],
            selected: {_days},
            onSelectionChanged: (s) => setState(() => _days = s.first),
          ),
        ),
        ...ref.watch(imobDashboardProvider(_days)).when(
          loading: () => [const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))],
          error: (e, _) => [ImobError(e, onRetry: () => ref.invalidate(imobDashboardProvider(_days)))],
          data: (d) => [
            _card('Vendas', [
              _row('Negócios fechados com proposta', '${d.sales}'),
              _row('Valor vendido', imobBrl(d.volume)),
              _row('Comissão', imobBrl(d.commission)),
            ]),
            _card('Atendimento', [
              _row('Primeira resposta (mediana)', _duration(d.medianResponseMinutes)),
              _row('Leads sem resposta', '${d.unanswered}'),
            ]),
            if (d.lostReasons.isNotEmpty)
              _card('Motivos de perda', [
                for (final r in d.lostReasons) _row(kImobLostReasons[r.reason] ?? 'Não informado', '${r.count}'),
              ]),
            _card('Funil', [
              for (final f in d.funnel) ...[
                _row(f.name.isEmpty ? ref.watch(imobFunnelProvider).label(f.stage) : f.name, '${f.count} · ${_rate(f.count, d.leads)}'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: LinearProgressIndicator(
                    value: d.leads == 0 ? 0 : f.count / d.leads,
                    color: accent,
                    backgroundColor: context.imob.surfaceAlt,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ],
            ]),
            _card('Por origem', [
              if (d.sources.isEmpty) Text('Sem leads no período.', style: imobText(12.5, color: context.imob.textSec)),
              for (final s in d.sources)
                _row(_kSources[s.source] ?? s.source, '${s.leads} leads · ${_rate(s.closed, s.leads)} fechados'),
            ]),
            if (d.visits != null) ...[
              _card('Visitas no site', [
                _row('Visualizações no período', '${d.visits}'),
              ]),
              if (d.topProperties.isNotEmpty)
                _card('Imóveis mais vistos', [
                  for (final p in d.topProperties) _row(p.title, _views(p.views, p.leads)),
                ]),
              if (d.campaigns.isNotEmpty)
                _card('Campanhas', [
                  for (final c in d.campaigns) _row(c.name, _views(c.views, c.leads)),
                ]),
            ],
            _card('Por pessoa', [
              for (final b in d.brokers) ...[
                _row(b.name, '${b.leads} leads · ${b.closed} fechados'),
                if (b.responseMinutes != null) _row('Responde em', _duration(b.responseMinutes)),
                if (b.volume > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Vendeu ${imobBrl(b.volume)} · comissão dele(a): ${imobBrl(b.brokerCommission)}',
                        style: imobText(11.5, color: context.imob.textSec)),
                  ),
              ],
            ]),
          ],
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final accent = imobAccent(ref);
    final isManager = ref.watch(imobMyTenantProvider).valueOrNull?.isManager ?? false;
    final leads = ref.watch(imobLeadsProvider).valueOrNull ?? const <ImobLead>[];
    final properties = ref.watch(imobPropertiesProvider).valueOrNull ?? const <ImobProperty>[];
    final wide = MediaQuery.sizeOf(context).width >= kImobWideWidth;

    final main = [_propertiesCard(properties), _pendingCard(leads, isManager)];
    final extra = [_siteCard(properties), _performanceCard(leads)];
    final goals = [_queueCard(isManager), _goalsCard(accent, isManager)];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        maxWidth: wide ? 1200 : 760,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (wide)
              const ImobHeader(eyebrow: 'Como está a sua operação', title: 'Indicadores')
            else ...[
              _greeting(accent),
              _shortcuts(accent),
            ],
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...main, ...extra])),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: goals)),
              ])
            else ...[
              ...main,
              if (_more) ...extra,
              TextButton.icon(
                onPressed: () => setState(() => _more = !_more),
                icon: Icon(_more ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded),
                label: Text(_more ? 'Ver menos' : 'Ver mais'),
              ),
              const SizedBox(height: 8),
              ...goals,
            ],
            if (isManager) ..._managerCards(accent),
          ],
        ),
      ),
    );
  }
}
