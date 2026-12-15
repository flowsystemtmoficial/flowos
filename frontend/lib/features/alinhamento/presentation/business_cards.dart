import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/imob_capability_contract.dart' show resolvePort;
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'business_forms.dart';
import 'business_widgets.dart';
import 'business_foundation.dart';
import '../data/business_layers.dart';
import 'business_commercial.dart';
import 'infra_blueprint_dialog.dart';
import 'business_infra_kpi_dialog.dart';

/// Stack (infraestrutura) de um cliente: pipeline de módulos encaixados, portas, prontidão e margem.
class BizStackCard extends ConsumerWidget {
  final BizInfra infra;
  final BusinessData data;
  const BizStackCard({super.key, required this.infra, required this.data});

  Future<void> _editar(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => BizInfraDialog(infra: infra, modules: data.modules));

  Future<void> _encaixar(BuildContext context, {BizConnection? conexao, String? moduloId, String? layer}) {
    final modules = layer == null ? data.modules : data.modules.where((module) => module.layer == layer).toList();
    if (modules.isEmpty) return showDialog<void>(context: context, builder: (_) => BizModuleDialog(presetLayer: layer));
    return showDialog<void>(
      context: context,
      builder: (_) => BizConnectionDialog(infra: infra, modules: modules, connection: conexao, presetModuleId: moduloId),
    );
  }

  Future<void> _clonar(BuildContext context, WidgetRef ref) async {
    final id = await clonarStack(context, ref, infra);
    if (id != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Stack clonada. Preencha instância e credencial do novo cliente.')));
    }
  }

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    if (!await confirmarBiz(context, 'Excluir a stack "${infra.name}" e todos os seus encaixes? Os módulos continuam no banco.')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('infrastructure', infra.id);
      ref.invalidate(businessProvider);
    } catch (e) {
      if (context.mounted) avisoBiz(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conexoes = [...data.connectionsOf(infra.id)]..sort((a, b) => kindOrder(a.kind).compareTo(kindOrder(b.kind)));
    final r = infra.readiness;
    final cor = prontidaoColor(r.state);
    final conectados = {for (final c in conexoes.where((c) => c.status != 'pausada')) c.moduleId};
    final margemCor = infra.margin >= 0 ? kBizGreen : const Color(0xFFF87171);
    final pct = infra.marginPct;

    return BizCard(
      color: cor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(infra.name, style: alnText(16.5, weight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0284C7).withValues(alpha: 0.18),
                            foregroundColor: const Color(0xFF38BDF8),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          ),
                          onPressed: () => openInfraBlueprint(
                            context,
                            infra: infra,
                            connections: conexoes,
                            nodeBuilder: (c) => _Node(conexao: c, onTap: () => _encaixar(context, conexao: c)),
                            onConnect: (layer) => _encaixar(context, layer: layer),
                          ),
                          icon: const Icon(Icons.hub_rounded, size: 16),
                          label: const Text('Visualização 360° da Infra'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${infra.client.isEmpty ? 'Sem cliente' : infra.client} · ${envLabel(infra.environment)}',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                color: kAlnSurfaceAlt,
                icon: const Icon(Icons.more_vert_rounded, color: kAlnTextSec),
                onSelected: (v) => switch (v) {
                  'kpi' => showDialog(context: context, builder: (_) => BizInfraKpiDialog(infra: infra)),
                  'relatorio' => showDialog(context: context, builder: (_) => BizInfraMonthlyReportDialog(infra: infra, data: data)),
                  'editar' => _editar(context),
                  'clonar' => _clonar(context, ref),
                  _ => _excluir(context, ref),
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'kpi', child: Text('🎯 KPI Único (30 dias)')),
                  PopupMenuItem(value: 'relatorio', child: Text('📄 Relatório Mensal Executivo')),
                  PopupMenuItem(value: 'editar', child: Text('Editar')),
                  PopupMenuItem(value: 'clonar', child: Text('Clonar para outro cliente')),
                  PopupMenuItem(value: 'excluir', child: Text('Excluir', style: TextStyle(color: Color(0xFFF87171)))),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              BizPill('Conexões: ${prontidaoLabel(r.state)}', cor, icon: switch (r.state) {
                ProntidaoBusiness.operante => Icons.check_circle_rounded,
                ProntidaoBusiness.configurando => Icons.tune_rounded,
                ProntidaoBusiness.incompleta => Icons.extension_off_rounded,
                ProntidaoBusiness.vazia => Icons.inbox_rounded,
              }),
              BizPill(infraStatusLabel(infra.status), kAlnTextSec),
              BizPill('${conexoes.map((connection) => connection.layer).toSet().length}/5 camadas com módulos', kBizCyan),
              BizPill('${infra.layers.values.where((layer) => layer.status == 'validada').length}/5 validadas', kBizGreen),
              BizPill('Front: ${conexoes.where((c) => c.layer == 'interface' || c.kind == 'atendimento').length}', const Color(0xFF38BDF8), icon: Icons.storefront_rounded),
              BizPill('Back: ${conexoes.where((c) => c.layer != 'interface' && c.kind != 'atendimento').length + infra.dataSources.length}', const Color(0xFFA78BFA), icon: Icons.dns_rounded),
              BizPill('Modelo: ${infra.commercial.pricingModelLabel}', const Color(0xFF34D399), icon: Icons.monetization_on_outlined),
            ],
          ),
          if (infra.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(infra.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(12.5, color: kAlnTextSec)),
          ],
          BizFoundationSummary(foundation: infra.foundation),
          BizCommercialSection(value: infra.commercial),
          BizInfraKpiCard(infra: infra),
          if (r.provides.isNotEmpty || r.openNeeds.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in r.provides) BizPortChip('✓ $p', provided: true, dense: true),
                for (final n in r.openNeeds) BizPortChip('falta $n', provided: false, dense: true),
              ],
            ),
          ],
          for (final need in r.openNeeds)
            for (final m in data.providersOf(need).where((m) => !conectados.contains(m.id))) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: Icon(kindIcon(m.kind), size: 16, color: kindColor(m.kind)),
                  label: Text('Encaixar ${m.name} · entrega $need'),
                  onPressed: () => _encaixar(context, moduloId: m.id),
                ),
              ),
            ],
          const SizedBox(height: 14),
          Row(
            children: [
              _Money('Receita', brl(infra.revenue), Colors.white),
              _Money('Custo', brl(infra.monthlyCost), kAlnTextSec),
              _Money('Saldo estimado', '${brl(infra.margin)}${pct == null ? '' : ' · ${pct.toStringAsFixed(0)}%'}', margemCor),
            ],
          ),
        ],
      ),
    );
  }
}

class _Money extends StatelessWidget {
  final String label, valor;
  final Color cor;
  const _Money(this.label, this.valor, this.cor);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: alnText(11, color: kAlnTextSec)),
        const SizedBox(height: 2),
        Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(13, weight: FontWeight.w800, color: cor)),
      ],
    ),
  );
}

/// Módulo encaixado na stack: tipo, apelido e estado.
class _Node extends StatelessWidget {
  final BizConnection conexao;
  final VoidCallback onTap;
  const _Node({required this.conexao, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cor = kindColor(conexao.kind);
    final status = connectionStatusColor(conexao.status);
    return Tooltip(
      message: conexao.moduleName,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 112, maxWidth: 168),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cor.withValues(alpha: conexao.status == 'pausada' ? 0.15 : 0.45)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(kindIcon(conexao.kind), size: 20, color: cor),
                const SizedBox(height: 6),
                Text(conexao.alias, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(12.5, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(radius: 3, backgroundColor: status),
                    const SizedBox(width: 5),
                    Text(connectionStatusLabel(conexao.status), style: alnText(10.5, color: status)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Módulo do banco: o que entrega, o que precisa e em quantas stacks já foi reaproveitado.
class BizModuleCard extends ConsumerWidget {
  final BizModule module;
  const BizModuleCard({super.key, required this.module});

  Future<void> _editar(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => BizModuleDialog(module: module));

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    if (!await confirmarBiz(context, 'Excluir o módulo "${module.name}" do banco?')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('module', module.id);
      ref.invalidate(businessProvider);
    } catch (e) {
      if (context.mounted) avisoBiz(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = kindColor(module.kind);
    final bank = ref.watch(businessProvider).value?.modules ?? const <BizModule>[];
    return BizCard(
      color: cor,
      onTap: () => _editar(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(11)),
                child: Icon(kindIcon(module.kind), color: cor, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(module.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(15, weight: FontWeight.w800)),
                    Text(
                      [if (module.provider.isNotEmpty) module.provider, 'v${module.version}'].join(' · '),
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                color: kAlnSurfaceAlt,
                icon: const Icon(Icons.more_vert_rounded, color: kAlnTextSec),
                onSelected: (v) => v == 'editar' ? _editar(context) : _excluir(context, ref),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'editar', child: Text('Editar')),
                  PopupMenuItem(value: 'excluir', child: Text('Excluir', style: TextStyle(color: Color(0xFFF87171)))),
                ],
              ),
            ],
          ),
          if (module.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(module.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: alnText(12.5, color: kAlnTextSec)),
          ],
          if (module.tools.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Icons.handyman_rounded, size: 14, color: Color(0xFF38BDF8)),
                Text('Ferramentas:', style: alnText(11, weight: FontWeight.w700, color: kAlnTextSec)),
                for (final t in module.tools)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      t.planName.isNotEmpty
                          ? '${t.name} (${t.planName} · ${brl(t.costMonthly)})'
                          : '${t.name}${t.costMonthly > 0 ? ' · ${brl(t.costMonthly)}' : ''}',
                      style: alnText(11, weight: FontWeight.w600, color: const Color(0xFF38BDF8)),
                    ),
                  ),
              ],
            ),
          ],
          if (module.provides.isNotEmpty) ...[
            const SizedBox(height: 12),
            _Portas('Entrega', module.provides, provided: true, module: module, bank: bank),
          ],
          if (module.needs.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Portas('Precisa de', module.needs, provided: false, module: module, bank: bank),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              BizPill(layerSpec(module.layer).name, cor),
              const SizedBox(width: 8),
              Text(
                module.usageCount == 0
                    ? 'Ainda não usado'
                    : 'Em ${module.usageCount} ${module.usageCount == 1 ? 'stack' : 'stacks'}',
                style: alnText(11.5, color: kAlnTextSec),
              ),
              if (module.totalToolCost > 0) ...[
                const Spacer(),
                Text(
                  'R\$ ${module.totalToolCost.toStringAsFixed(2)}/mês',
                  style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFF34D399)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Card de exibição e gestão de uma Ferramenta (ex: Claude, Higgsfield), com suporte a múltiplos planos.
class BizToolCard extends ConsumerWidget {
  final BizTool tool;
  const BizToolCard({super.key, required this.tool});

  Future<void> _editar(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => BizToolDialog(tool: tool));

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    final tipo = tool.category == 'servidor' ? 'o servidor' : 'a ferramenta';
    if (!await confirmarBiz(context, 'Excluir $tipo "${tool.name}" do banco?')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('tool', tool.id);
      ref.invalidate(businessProvider);
    } catch (e) {
      if (context.mounted) avisoBiz(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = tool.category == 'servidor' ? const Color(0xFF00E5FF) : const Color(0xFF38BDF8);
    final ativo = tool.activePlan;
    return BizCard(
      color: cor,
      onTap: () => _editar(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(11)),
                child: Icon(tool.category == 'servidor' ? Icons.dns_rounded : Icons.handyman_rounded, color: cor, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tool.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(15, weight: FontWeight.w800)),
                    Text(
                      [tool.category == 'servidor' ? 'Servidor / VPS' : 'Ferramenta', if (tool.provider.isNotEmpty) tool.provider, tool.pricingModel].join(' · '),
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF38BDF8)),
                tooltip: tool.category == 'servidor' ? 'Editar servidor & planos' : 'Editar ferramenta & planos',
                onPressed: () => _editar(context),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFF87171)),
                tooltip: 'Excluir',
                onPressed: () => _excluir(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF34D399).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  tool.costMonthly > 0
                      ? 'R\$ ${tool.costMonthly.toStringAsFixed(2)}/mês'
                      : (tool.pricingModel == 'gratuito' ? 'Gratuita' : 'Sob Demanda'),
                  style: alnText(12, weight: FontWeight.w700, color: const Color(0xFF34D399)),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                tool.moduleCount == 0 ? 'Sem módulos' : 'Em ${tool.moduleCount} ${tool.moduleCount == 1 ? 'módulo' : 'módulos'}',
                style: alnText(11.5, color: kAlnTextSec),
              ),
              if (ativo != null) ...[
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: cor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: cor.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    'Plano: ${ativo.name}',
                    style: alnText(10.5, weight: FontWeight.w700, color: cor),
                  ),
                ),
              ],
            ],
          ),
          if (tool.plans.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Planos (${tool.plans.length}):', style: alnText(11, weight: FontWeight.w700, color: kAlnTextSec)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: [
                for (final p in tool.plans)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: p.isActive ? cor.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: p.isActive ? cor.withValues(alpha: 0.6) : Colors.white12,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (p.isActive) ...[
                          Icon(Icons.check_circle_rounded, size: 12, color: cor),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          '${p.name} · R\$ ${p.price.toStringAsFixed(2)}',
                          style: alnText(11, weight: p.isActive ? FontWeight.w700 : FontWeight.w500, color: p.isActive ? cor : Colors.white70),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () => _editar(context),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_circle_outline_rounded, size: 13, color: Color(0xFF38BDF8)),
                    const SizedBox(width: 4),
                    Text(
                      tool.category == 'servidor' ? '+ Adicionar configurações de servidor' : '+ Adicionar planos de preços',
                      style: alnText(11, color: const Color(0xFF38BDF8), weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (tool.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(tool.notes, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(12, color: kAlnTextSec)),
          ],
        ],
      ),
    );
  }
}

class _Portas extends StatelessWidget {
  final String titulo;
  final List<String> portas;
  final bool provided;
  final BizModule module;
  final List<BizModule> bank;
  const _Portas(this.titulo, this.portas, {required this.provided, required this.module, required this.bank});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(titulo, style: alnText(11, weight: FontWeight.w700, color: kAlnTextSec)),
      for (final p in portas)
        BizPortChip(p, provided: provided, dense: true, resolution: resolvePort(module, p, provided: provided, bank: bank)),
    ],
  );
}

/// Sugestões de módulos que ainda não estão no banco; abrem o formulário já preenchido.
class BizIdeias extends StatelessWidget {
  final List<BizModule> modules;
  const BizIdeias({super.key, required this.modules});

  @override
  Widget build(BuildContext context) {
    final nomes = {for (final m in modules) m.name};
    final ideias = [for (final i in bizModuleIdeas) if (!nomes.contains(i.name)) i];
    if (ideias.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('💡 Ideias para o banco', style: alnText(13, weight: FontWeight.w800, color: kAlnTextSec)),
        const SizedBox(height: 4),
        Text('Próximas peças que completam uma stack de IA. Toque para revisar e adicionar.', style: alnText(12, color: kAlnTextSec)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final i in ideias)
              ActionChip(
                avatar: Icon(kindIcon(i.kind), size: 16, color: kindColor(i.kind)),
                label: Text(i.name),
                onPressed: () => abrirAssistente(
                  context,
                  fluxo: 'business_module',
                  preset: {
                    'name': i.name,
                    'kind': i.kind,
                    'provider': i.provider,
                    'description': i.description,
                    'provides': i.provides.join(', '),
                    'needs': i.needs.join(', '),
                  },
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Card de exibição visual do Mapa Estratégico (Nicho, ICP, Gatilhos, Objeções, Crenças, Canais, Conversão).
class BizStrategyCard extends ConsumerWidget {
  final BizStrategy strategy;
  const BizStrategyCard({super.key, required this.strategy});

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    if (!await confirmarBiz(context, 'Excluir o Mapa Estratégico "${strategy.name}"?')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('strategy', strategy.id);
      ref.invalidate(businessProvider);
    } catch (e) {
      if (context.mounted) avisoBiz(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const cor = Color(0xFFA78BFA);
    return BizCard(
      color: cor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(11)),
                child: const Icon(Icons.map_rounded, color: cor, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strategy.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(16, weight: FontWeight.w800)),
                    if (strategy.niche.isNotEmpty)
                      Text(
                        'Nicho: ${strategy.niche}',
                        style: alnText(12, weight: FontWeight.w600, color: const Color(0xFFC084FC)),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFF87171)),
                tooltip: 'Excluir estratégia',
                onPressed: () => _excluir(context, ref),
              ),
            ],
          ),
          if (strategy.icpDescription.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.person_search_rounded, size: 16, color: Color(0xFF38BDF8)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strategy.icpDescription,
                      style: alnText(12, color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (strategy.buyingTriggers.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('⚡ Gatilhos de Compra:', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFFBBF24))),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final g in strategy.buyingTriggers)
                  _Badge(texto: g, cor: const Color(0xFFFBBF24)),
              ],
            ),
          ],
          if (strategy.objections.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('🛡️ Objeções a Quebrar:', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFF87171))),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in strategy.objections)
                  _Badge(texto: o, cor: const Color(0xFFF87171)),
              ],
            ),
          ],
          if (strategy.limitingBeliefs.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('🧠 Crenças Limitantes:', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFE879F9))),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in strategy.limitingBeliefs)
                  _Badge(texto: c, cor: const Color(0xFFE879F9)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),
          if (strategy.communicationChannels.isNotEmpty) ...[
            Text('📡 Canais de Comunicação:', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFF38BDF8))),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final ch in strategy.communicationChannels)
                  _Badge(texto: ch, cor: const Color(0xFF38BDF8)),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (strategy.conversionPoints.isNotEmpty) ...[
            Text('🎯 Pontos de Conversão:', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFF34D399))),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in strategy.conversionPoints)
                  _Badge(texto: p, cor: const Color(0xFF34D399)),
              ],
            ),
          ],
          if (strategy.offers.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('💎 Ofertas Deste Negócio (${strategy.offers.length}):', style: alnText(12, weight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 6),
            for (final o in strategy.offers)
              InkWell(
                onTap: () => context.push('/alinhamento/business/oferta?id=${o.id}', extra: o),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF34D399).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.name, style: alnText(12, weight: FontWeight.w700)),
                            if (o.headline.isNotEmpty)
                              Text(o.headline, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(11, color: kAlnTextSec)),
                          ],
                        ),
                      ),
                      Text(
                        'R\$ ${o.price.toStringAsFixed(2)}',
                        style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF34D399)),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF34D399)),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
              label: const Text('Nova oferta com o TRI'),
              onPressed: () => abrirAssistente(
                context,
                fluxo: 'business_offer',
                preset: {'notes': 'Vinculada a ${strategy.name}'},
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card de exibição da Oferta do Negócio (entidade separada).
class BizOfferCard extends ConsumerWidget {
  final BizOffer offer;
  const BizOfferCard({super.key, required this.offer});

  Future<void> _editar(BuildContext context, WidgetRef ref) async {
    await context.push('/alinhamento/business/oferta/editar?id=${offer.id}', extra: offer);
    ref.invalidate(businessProvider);
  }

  Future<void> _visualizar(BuildContext context) =>
      context.push('/alinhamento/business/oferta?id=${offer.id}', extra: offer);

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    if (!await confirmarBiz(context, 'Excluir a oferta "${offer.name}"?')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('offer', offer.id);
      ref.invalidate(businessProvider);
    } catch (e) {
      if (context.mounted) avisoBiz(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const cor = Color(0xFF34D399);
    final modelos = offer.plans.map((plan) => '${plan['model'] ?? 'DIY'}').toSet().join(' · ');
    final resumoPlanos = offer.plans.isEmpty
        ? brl(offer.price)
        : '${offer.plans.length} ${offer.plans.length == 1 ? 'plano' : 'planos'}${modelos.isEmpty ? '' : ' · $modelos'}';
    return BizCard(
      color: cor,
      onTap: () => _visualizar(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(11)),
                child: const Icon(Icons.diamond_rounded, color: cor, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(offer.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(15.5, weight: FontWeight.w800)),
                    Text(
                      '${offer.category.isEmpty ? 'Oferta' : offer.category}${offer.infrastructureName.isNotEmpty ? ' · ⚡ ${offer.infrastructureName}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(11.5, color: offer.infrastructureName.isNotEmpty ? const Color(0xFFA78BFA) : kAlnTextSec),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.visibility_outlined, size: 18, color: Color(0xFF6EE7B7)),
                tooltip: 'Visualizar oferta completa',
                onPressed: () => _visualizar(context),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFFA7F3D0)),
                tooltip: 'Editar oferta',
                onPressed: () => _editar(context, ref),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFF87171)),
                tooltip: 'Excluir oferta',
                onPressed: () => _excluir(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cor.withValues(alpha: 0.16), cor.withValues(alpha: 0.035)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: cor.withValues(alpha: 0.27)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (offer.fullSentence.isNotEmpty) ...[
                Row(
                  children: [
                    Icon(Icons.format_quote_rounded, size: 14, color: cor),
                    const SizedBox(width: 4),
                    Text('Frase da Oferta', style: alnText(10.5, weight: FontWeight.w800, color: cor)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  offer.fullSentence,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFFA7F3D0)),
                ),
              ] else
                Text(
                  offer.headline.isEmpty
                      ? 'Oferta pronta para ganhar forma e gerar resultado.'
                      : offer.headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFFA7F3D0)),
                ),
              const SizedBox(height: 9),
              Row(children: [
                Icon(offer.plans.isEmpty ? Icons.sell_outlined : Icons.layers_outlined, size: 16, color: cor),
                const SizedBox(width: 7),
                Expanded(child: Text(resumoPlanos, style: alnText(11.5, weight: FontWeight.w700, color: Colors.white70))),
                const Icon(Icons.arrow_forward_rounded, size: 17, color: Color(0xFFA7F3D0)),
              ]),
            ]),
          ),
        ],
      ),
    );
  }
}

class BizOfferDetailsDialog extends StatelessWidget {
  final BizOffer offer;
  const BizOfferDetailsDialog({super.key, required this.offer});

  List<String> _bullets(Map<String, dynamic> plan) {
    final value = plan['bullets'];
    if (value is List) return value.map((item) => item.toString()).where((item) => item.trim().isNotEmpty).toList();
    return const [];
  }

  String _money(dynamic value) => 'R\$ ${(value is num ? value.toDouble() : double.tryParse('$value') ?? 0).toStringAsFixed(2).replaceAll('.', ',')}';

  Widget _section(String title, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF6EE7B7))),
      const SizedBox(height: 6),
      child,
    ]),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Row(children: [
      const Icon(Icons.diamond_rounded, color: Color(0xFF34D399)),
      const SizedBox(width: 10),
      Expanded(child: Text(offer.name, overflow: TextOverflow.ellipsis)),
    ]),
    content: SizedBox(
      width: 700,
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 7, runSpacing: 7, children: [
            _Badge(texto: offer.category, cor: const Color(0xFF34D399)),
            _Badge(texto: offer.status, cor: const Color(0xFF38BDF8)),
            _Badge(texto: offer.pricingModel, cor: const Color(0xFFFBBF24)),
            if (offer.infrastructureName.isNotEmpty)
              _Badge(texto: '⚡ ${offer.infrastructureName}', cor: const Color(0xFFA78BFA)),
          ]),
          if (offer.infrastructureName.isNotEmpty) _section('Infraestrutura conectada', Text(offer.infrastructureName, style: alnText(13.5, weight: FontWeight.w700, color: const Color(0xFFA78BFA)))),
          if (offer.strategyName.isNotEmpty) _section('Estratégia vinculada', Text(offer.strategyName, style: alnText(13, color: Colors.white70))),
          if (offer.headline.isNotEmpty) _section('Headline', Text(offer.headline, style: alnText(15, weight: FontWeight.w700))),
          if (offer.description.isNotEmpty) _section('Descrição da oferta', Text(offer.description, style: alnText(13, color: Colors.white70))),
          if (offer.expandedPromise.isNotEmpty) _section('Promessa expandida · primeiros 90 dias', Text(offer.expandedPromise, style: alnText(13, color: Colors.white70))),
          if (offer.positioning.isNotEmpty || offer.personality.isNotEmpty) _section('Identidade da oferta', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (offer.positioning.isNotEmpty) Text('Posicionamento: ${offer.positioning}', style: alnText(13, color: Colors.white70)),
            if (offer.personality.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text('Personalidade: ${offer.personality}', style: alnText(13, color: Colors.white70))),
          ])),
          if (offer.plans.isNotEmpty) _section('Planos', Column(children: [
            for (final plan in offer.plans)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFF34D399).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.25))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${plan['name'] ?? 'Plano'} · ${plan['model'] ?? 'DIY'}', style: alnText(14, weight: FontWeight.w800))),
                    Text('${_money(plan['setup_price'])} implantação\n${_money(plan['monthly_price'])}/mês', textAlign: TextAlign.right, style: alnText(11, color: const Color(0xFF6EE7B7))),
                  ]),
                  if ((plan['headline'] ?? '').toString().trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(plan['headline'].toString(), style: alnText(12.5, color: Colors.white70))),
                  if (_bullets(plan).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final bullet in _bullets(plan)) Text('• $bullet', style: alnText(12, color: Colors.white70))])),
                ]),
              ),
          ])),
          if (offer.plans.isEmpty) _section('Preço', Text(_money(offer.price), style: alnText(16, weight: FontWeight.w800, color: const Color(0xFF6EE7B7)))),
          if (offer.deliverables.isNotEmpty) _section('Entregáveis', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final item in offer.deliverables) Text('• $item', style: alnText(13, color: Colors.white70))])),
          if (offer.guarantee.isNotEmpty) _section('Garantia', Text(offer.guarantee, style: alnText(13, color: Colors.white70))),
          if (offer.bonuses.isNotEmpty) _section('Bônus', Wrap(spacing: 6, runSpacing: 6, children: [for (final item in offer.bonuses) _Badge(texto: item, cor: const Color(0xFFFBBF24))])),
          if (offer.notes.isNotEmpty) _section('Observações internas', Text(offer.notes, style: alnText(13, color: Colors.white70))),
        ]),
      ),
    ),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
  );
}

class BizOfferEditorDialog extends ConsumerStatefulWidget {
  final BizOffer offer;
  const BizOfferEditorDialog({super.key, required this.offer});

  @override
  ConsumerState<BizOfferEditorDialog> createState() => _BizOfferEditorDialogState();
}

class _BizOfferEditorDialogState extends ConsumerState<BizOfferEditorDialog> {
  int _tab = 0;
  late final Map<String, TextEditingController> _fields = {
    for (final key in [
      'name', 'category', 'description', 'positioning', 'personality',
      'headline', 'expanded_promise', 'deliverables', 'guarantee', 'bonuses',
      'target', 'problem', 'mechanism', 'result', 'old_method',
      // B · Value Equation
      'problem_eliminated', 'result_created', 'financial_impact', 'why_now',
      // D · Monetization
      'setup_fee', 'fulfillment_cost', 'target_cac', 'management_retainer', 'gross_margin',
      // E · ROI Logic
      'results_to_breakeven', 'new_client_value', 'problem_value', 'why_obvious',
      // F · Metas
      'setup_medio', 'mrr_medio', 'novos_clientes', 'clientes_recorrentes',
      // G · AI-First
      'meu_nicho', 'meu_icp', 'meu_problema_1', 'minha_infraestrutura', 'meu_mecanismo',
      'minha_promessa', 'meu_setup', 'meu_mrr', 'meta_clientes',
    ])
      key: TextEditingController(),
  };
  final List<TextEditingController> _deliverableControllers = [];
  final List<_OfferPlanDraft> _planDrafts = [];
  final Map<String, bool> _aiFirstChecklist = {};
  late String _pricingModel = widget.offer.pricingModel;
  late String _status = widget.offer.status;
  late String? _marketId = widget.offer.marketId;
  late String? _infrastructureId = widget.offer.infrastructureId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final o = widget.offer;
    _fields['name']!.text = o.name;
    _fields['category']!.text = o.category;
    _fields['description']!.text = o.description;
    _fields['positioning']!.text = o.positioning;
    _fields['personality']!.text = o.personality;
    _fields['headline']!.text = o.headline;
    _fields['expanded_promise']!.text = o.expandedPromise;
    _planDrafts.addAll(o.plans.map(_OfferPlanDraft.fromMap));
    _fields['deliverables']!.text = o.deliverables.join(', ');
    _fields['guarantee']!.text = o.guarantee;
    _fields['bonuses']!.text = o.bonuses.join(', ');

    // The Promise (A)
    _fields['target']!.text = o.offerTarget.isNotEmpty ? o.offerTarget : (o.id.isEmpty ? 'clínicas odontológicas particulares' : '');
    _fields['result']!.text = o.offerResult.isNotEmpty ? o.offerResult : (o.id.isEmpty ? r'recuperarem de R$ 10.000 a R$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10%' : '');
    _fields['mechanism']!.text = o.offerMechanism.isNotEmpty ? o.offerMechanism : (o.id.isEmpty ? 'OdontoFlow OS™' : '');
    _fields['old_method']!.text = o.offerOldMethod.isNotEmpty ? o.offerOldMethod : (o.id.isEmpty ? 'secretárias sobrecarregadas lembrarem de cobrar retorno no WhatsApp.' : '');
    _fields['problem']!.text = o.offerProblem;

    // Value Equation (B)
    _fields['problem_eliminated']!.text = o.problemEliminated;
    _fields['result_created']!.text = o.resultCreated;
    _fields['financial_impact']!.text = o.financialImpact;
    _fields['why_now']!.text = o.whyNow;

    // Monetization (D)
    _fields['setup_fee']!.text = o.setupFee;
    _fields['fulfillment_cost']!.text = o.fulfillmentCost;
    _fields['target_cac']!.text = o.targetCac;
    _fields['management_retainer']!.text = o.managementRetainer;
    _fields['gross_margin']!.text = o.grossMargin;

    // ROI Logic (E)
    _fields['results_to_breakeven']!.text = o.resultsToBreakeven;
    _fields['new_client_value']!.text = o.newClientValue;
    _fields['problem_value']!.text = o.problemValue;
    _fields['why_obvious']!.text = o.whyObvious;

    // Metas (F)
    _fields['setup_medio']!.text = o.metaSetupMedio;
    _fields['mrr_medio']!.text = o.metaMrrMedio;
    _fields['novos_clientes']!.text = o.metaNovosClientes;
    _fields['clientes_recorrentes']!.text = o.metaClientesRecorrentes;

    // AI-First (G)
    _fields['meu_nicho']!.text = o.aiFirstNicho;
    _fields['meu_icp']!.text = o.aiFirstIcp;
    _fields['meu_problema_1']!.text = o.aiFirstProblema1;
    _fields['minha_infraestrutura']!.text = o.aiFirstInfra;
    _fields['meu_mecanismo']!.text = o.aiFirstMecanismo;
    _fields['minha_promessa']!.text = o.aiFirstPromessa;
    _fields['meu_setup']!.text = o.aiFirstSetup;
    _fields['meu_mrr']!.text = o.aiFirstMrr;
    _fields['meta_clientes']!.text = o.aiFirstMetaClientes;
    _aiFirstChecklist.addAll(o.aiFirstChecklist);

    // Deliverables (C)
    if (o.deliverables.isNotEmpty) {
      for (final d in o.deliverables) {
        _deliverableControllers.add(TextEditingController(text: d));
      }
    } else {
      _deliverableControllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    for (final plan in _planDrafts) {
      plan.dispose();
    }
    for (final d in _deliverableControllers) {
      d.dispose();
    }
    super.dispose();
  }

  void _addEmptyDeliverable() {
    setState(() {
      _deliverableControllers.add(TextEditingController());
    });
  }

  void _removeDeliverable(int index) {
    if (index >= 0 && index < _deliverableControllers.length) {
      setState(() {
        final c = _deliverableControllers.removeAt(index);
        c.dispose();
      });
    }
  }

  String _computedSentence() {
    final t = _fields['target']!.text.trim();
    final r = _fields['result']!.text.trim();
    final m = _fields['mechanism']!.text.trim();
    final old = _fields['old_method']!.text.trim();

    if (t.isEmpty && r.isEmpty && m.isEmpty && old.isEmpty) {
      return r'Nós ajudamos clínicas odontológicas particulares a recuperarem de R$ 10.000 a R$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10% por meio do OdontoFlow OS™ sem depender de secretárias sobrecarregadas lembrarem de cobrar retorno no WhatsApp.';
    }

    final targetText = t.isNotEmpty ? t : '[nicho / ICP]';
    final resultText = r.isNotEmpty ? r : '[resultado esperado]';
    final mechanismText = m.isNotEmpty ? m : '[mecanismo / OS]';
    final oldText = old.isNotEmpty ? ' sem depender de $old' : '';

    return 'Nós ajudamos $targetText a $resultText por meio do $mechanismText$oldText.';
  }

  List<Map<String, dynamic>> _plans() => _planDrafts.map((plan) => plan.toJson()).toList();

  void _adicionarPlano() => setState(() => _planDrafts.add(_OfferPlanDraft()));

  void _removerPlano(int index) {
    final plan = _planDrafts.removeAt(index);
    plan.dispose();
    setState(() {});
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      List<String> list(String value) => value.split(RegExp(r'[\n,;]+')).map((v) => v.trim()).where((v) => v.isNotEmpty).toList();

      final deliverablesList = _deliverableControllers
          .map((c) => c.text.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      final oneSentenceData = {
        'target': _fields['target']!.text.trim(),
        'problem': _fields['problem']!.text.trim(),
        'mechanism': _fields['mechanism']!.text.trim(),
        'result': _fields['result']!.text.trim(),
        'old_method': _fields['old_method']!.text.trim(),
        'sentence': _computedSentence(),
        'value_equation': {
          'problem_eliminated': _fields['problem_eliminated']!.text.trim(),
          'result_created': _fields['result_created']!.text.trim(),
          'financial_impact': _fields['financial_impact']!.text.trim(),
          'why_now': _fields['why_now']!.text.trim(),
        },
        'monetization': {
          'setup_fee': _fields['setup_fee']!.text.trim(),
          'fulfillment_cost': _fields['fulfillment_cost']!.text.trim(),
          'target_cac': _fields['target_cac']!.text.trim(),
          'management_retainer': _fields['management_retainer']!.text.trim(),
          'gross_margin': _fields['gross_margin']!.text.trim(),
        },
        'roi_logic': {
          'results_to_breakeven': _fields['results_to_breakeven']!.text.trim(),
          'new_client_value': _fields['new_client_value']!.text.trim(),
          'problem_value': _fields['problem_value']!.text.trim(),
          'why_obvious': _fields['why_obvious']!.text.trim(),
        },
        'meta_math': {
          'setup_medio': _fields['setup_medio']!.text.trim(),
          'mrr_medio': _fields['mrr_medio']!.text.trim(),
          'novos_clientes': _fields['novos_clientes']!.text.trim(),
          'clientes_recorrentes': _fields['clientes_recorrentes']!.text.trim(),
        },
        'ai_first': {
          'meu_nicho': _fields['meu_nicho']!.text.trim(),
          'meu_icp': _fields['meu_icp']!.text.trim(),
          'meu_problema_1': _fields['meu_problema_1']!.text.trim(),
          'minha_infraestrutura': _fields['minha_infraestrutura']!.text.trim(),
          'meu_mecanismo': _fields['meu_mecanismo']!.text.trim(),
          'minha_promessa': _fields['minha_promessa']!.text.trim(),
          'meu_setup': _fields['meu_setup']!.text.trim(),
          'meu_mrr': _fields['meu_mrr']!.text.trim(),
          'meta_clientes': _fields['meta_clientes']!.text.trim(),
          'checklist': _aiFirstChecklist,
        },
      };

      var headline = _fields['headline']!.text.trim();
      if (headline.isEmpty && _computedSentence().isNotEmpty) {
        headline = _computedSentence();
      }
      if (headline.length > 255) {
        headline = headline.substring(0, 255).trim();
      }

      var expandedPromise = _fields['expanded_promise']!.text.trim();
      if (expandedPromise.isEmpty && _computedSentence().isNotEmpty) {
        expandedPromise = _computedSentence();
      }

      var guarantee = _fields['guarantee']!.text.trim();
      if (guarantee.length > 255) {
        guarantee = guarantee.substring(0, 255).trim();
      }

      var name = _fields['name']!.text.trim();
      if (name.length > 160) {
        name = name.substring(0, 160).trim();
      }
      if (name.isEmpty) {
        name = 'Oferta Comercial';
      }

      var positioning = _fields['positioning']!.text.trim();
      if (positioning.length > 1000) {
        positioning = positioning.substring(0, 1000).trim();
      }

      var personality = _fields['personality']!.text.trim();
      if (personality.length > 1000) {
        personality = personality.substring(0, 1000).trim();
      }

      await ref.read(businessRepositoryProvider).salvar('offer', {
        if (widget.offer.id.isNotEmpty) 'id': widget.offer.id,
        'name': name,
        'description': _fields['description']!.text.trim(),
        'category': _fields['category']!.text.trim().isNotEmpty ? _fields['category']!.text.trim() : 'Oferta',
        'positioning': positioning,
        'personality': personality,
        'headline': headline,
        'expanded_promise': expandedPromise,
        'price': widget.offer.price,
        'pricing_model': _pricingModel.isNotEmpty ? _pricingModel : 'recorrente_mensal',
        'plans': _plans(),
        'deliverables': deliverablesList.isNotEmpty ? deliverablesList : list(_fields['deliverables']!.text),
        'guarantee': guarantee,
        'bonuses': list(_fields['bonuses']!.text),
        'status': _status.isNotEmpty ? _status : 'ativa',
        'notes': widget.offer.notes,
        'market_id': _marketId != null && _marketId!.isNotEmpty ? _marketId : null,
        'infrastructure_id': _infrastructureId != null && _infrastructureId!.isNotEmpty ? _infrastructureId : null,
        'one_sentence_offer': oneSentenceData,
      }, id: widget.offer.id.isNotEmpty ? widget.offer.id : null);
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) avisoBiz(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _text(String key, String label, {int maxLines = 1, String? hint, void Function(String)? onChanged}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: _fields[key],
          maxLines: maxLines,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
          ),
        ),
      );

  // ── TAB A: THE PROMISE ──
  Widget _buildPromiseTab() {
    final sentence = _computedSentence();
    final hasInputs = _fields['target']!.text.isNotEmpty ||
        _fields['result']!.text.isNotEmpty ||
        _fields['mechanism']!.text.isNotEmpty ||
        _fields['old_method']!.text.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live Preview da Promessa
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF34D399).withValues(alpha: 0.16),
                const Color(0xFF0F1117),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasInputs ? const Color(0xFF34D399) : Colors.white24,
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Color(0xFF34D399), size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'A PROMESSA CENTRAL (AO VIVO)',
                    style: alnText(11, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                  ),
                  const Spacer(),
                  if (hasInputs)
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _fields['headline']!.text = sentence;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Frase aplicada como Headline da Oferta!')),
                        );
                      },
                      icon: const Icon(Icons.copy_all, size: 14),
                      label: const Text('Usar como Headline'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                sentence,
                style: alnText(
                  15,
                  weight: FontWeight.w800,
                  color: hasInputs ? Colors.white : Colors.white70,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4 Campos da Promessa Mad-Libs
        _text(
          'target',
          'Nós ajudamos (nicho / ICP):',
          hint: 'Ex.: clínicas odontológicas particulares',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'result',
          'a (resultado):',
          hint: r'Ex.: recuperarem de R$ 10.000 a R$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10%',
          maxLines: 2,
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'mechanism',
          'por meio do (mecanismo):',
          hint: 'Ex.: OdontoFlow OS™',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'old_method',
          'sem depender de (método antigo):',
          hint: 'Ex.: secretárias sobrecarregadas lembrarem de cobrar retorno no WhatsApp.',
          maxLines: 2,
          onChanged: (_) => setState(() {}),
        ),
        const Divider(color: Colors.white10, height: 20),
        _text('name', 'Nome da Oferta Comercial'),
        _text('category', 'Categoria'),
      ],
    );
  }

  // ── TAB B: VALUE EQUATION ──
  Widget _buildValueEquationTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF6366F1).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.functions_rounded, color: Color(0xFF818CF8), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'A Equação de Valor: O cliente compra a probabilidade de conquista e o impacto financeiro com o mínimo de fricção.',
                  style: alnText(12, color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _text(
          'problem_eliminated',
          'Problema que eliminamos',
          hint: 'Qual a dor central, gargalo ou sangramento estancado definitivamente?',
          maxLines: 2,
        ),
        _text(
          'result_created',
          'Resultado que criamos',
          hint: 'O que passa a acontecer no dia a dia do cliente quando o sistema está ativo?',
          maxLines: 2,
        ),
        _text(
          'financial_impact',
          'Impacto financeiro potencial',
          hint: r'Ex.: Retorno esperado de R$ 10.000 a R$ 30.000/mês recuperados em orçamentos perdidos',
          maxLines: 2,
        ),
        _text(
          'why_now',
          'Por que isso importa agora?',
          hint: 'Qual o custo de inação e o que o cliente perde a cada semana adiando a decisão?',
          maxLines: 2,
        ),
      ],
    );
  }

  // ── TAB C: WHAT THEY GET ──
  Widget _buildWhatTheyGetTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Subtítulo e Callout
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFFBBF24), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'What They Get — entregáveis principais',
                      style: alnText(12.5, weight: FontWeight.w800, color: const Color(0xFFFBBF24)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'O valor percebido vem do resultado e do mecanismo, não da quantidade de tarefas. Evite a lista enorme.',
                      style: alnText(12, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Entregáveis Principais', style: alnText(13.5, weight: FontWeight.w800)),
            TextButton.icon(
              onPressed: _addEmptyDeliverable,
              icon: const Icon(Icons.add_circle_outline, size: 16, color: Color(0xFF34D399)),
              label: const Text('Adicionar campo vazio', style: TextStyle(color: Color(0xFF34D399))),
            ),
          ],
        ),
        const SizedBox(height: 8),

        for (var i = 0; i < _deliverableControllers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _deliverableControllers[i],
                    decoration: InputDecoration(
                      labelText: 'Entregável ${i + 1}',
                      hintText: 'Ex.: Sistema OdontoFlow OS™ configurado e integrado com prontuário',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171), size: 18),
                  tooltip: 'Remover entregável',
                  onPressed: () => _removeDeliverable(i),
                ),
              ],
            ),
          ),

        const SizedBox(height: 12),
        const Divider(color: Colors.white10),
        const SizedBox(height: 12),
        _text('guarantee', 'Garantia (incondicional ou condicional)', maxLines: 2, hint: r'Ex.: 30 dias de garantia ou acompanhamento até os primeiros R$ 10.000 gerados'),
        _text('bonuses', 'Bônus de aceleração', maxLines: 2, hint: 'Ex.: Treinamento da equipe de recepção, Scripts de fechamento'),
      ],
    );
  }

  // ── TAB D: MONETIZATION ──
  Widget _buildMonetizationTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card de Observação
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF10B981).withValues(alpha: 0.15),
                const Color(0xFF047857).withValues(alpha: 0.1),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.monetization_on_rounded, color: Color(0xFF34D399), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '💡 Prefira fee premium no setup + mensalidade depois: captura valor na entrada e libera caixa para reinvestir em aquisição.',
                  style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFFA7F3D0)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _pricingModel,
            decoration: const InputDecoration(labelText: 'Modelo de cobrança'),
            items: const [
              DropdownMenuItem(value: 'recorrente_mensal', child: Text('Recorrente mensal')),
              DropdownMenuItem(value: 'setup_mais_mensal', child: Text('Setup + mensalidade')),
              DropdownMenuItem(value: 'unico', child: Text('Pagamento único')),
              DropdownMenuItem(value: 'por_performance', child: Text('Por performance')),
            ],
            onChanged: (v) => setState(() => _pricingModel = v ?? 'recorrente_mensal'),
          ),
        ),

        _text(
          'setup_fee',
          'Setup / Release Fee',
          hint: 'Ex.: R\$ 5.000 a R\$ 15.000 na contratação',
        ),
        _text(
          'fulfillment_cost',
          'Custo de fulfillment',
          hint: 'Custo estimado de servidores, APIs e horas técnicas para entrega',
        ),
        _text(
          'target_cac',
          'CAC-alvo',
          hint: 'Custo máximo aceitável para adquirir um cliente qualificado',
        ),
        _text(
          'management_retainer',
          'Management / Retainer (por mês)',
          hint: 'Ex.: R\$ 2.500/mês para sustentação, evolução e suporte contínuo',
        ),
        _text(
          'gross_margin',
          'Margem bruta estimada (%)',
          hint: 'Ex.: 75% a 85%',
        ),
      ],
    );
  }

  // ── TAB E: ROI LOGIC ──
  Widget _buildRoiLogicTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.trending_up_rounded, color: Color(0xFFA78BFA), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Lógica de ROI: Torne o investimento economicamente óbvio. O cliente não gasta, ele aloca capital com retorno previsível.',
                  style: alnText(12, color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _text(
          'results_to_breakeven',
          'Quantos clientes/resultados o cliente precisa gerar para recuperar o investimento?',
          hint: 'Ex.: Apenas 1 a 2 orçamentos de implante fechados já pagam o setup integralmente.',
          maxLines: 2,
        ),
        _text(
          'new_client_value',
          'Quanto vale um novo cliente para ele?',
          hint: 'Ex.: LTV médio de R\$ 4.500 por paciente em tratamentos odontológicos.',
          maxLines: 2,
        ),
        _text(
          'problem_value',
          'Quanto vale o problema que estamos resolvendo?',
          hint: 'Ex.: A clínica perde de R\$ 15.000 a R\$ 40.000/mês em orçamentos sem acompanhamento.',
          maxLines: 2,
        ),
        _text(
          'why_obvious',
          'Por que o investimento é economicamente óbvio?',
          hint: 'Ex.: O sistema custa menos de 10% do dinheiro que a clínica já perde todo mês na mesa.',
          maxLines: 2,
        ),
      ],
    );
  }

  // ── TAB F: METAS ──
  Widget _buildMetasTab() {
    final setupMedio = double.tryParse(_fields['setup_medio']!.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 3000.0;
    final mrrMedio = double.tryParse(_fields['mrr_medio']!.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 1200.0;
    final novos = int.tryParse(_fields['novos_clientes']!.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 2;
    final recorrentes = int.tryParse(_fields['clientes_recorrentes']!.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;

    final totalSetup = novos * setupMedio;
    final totalMrr = recorrentes * mrrMedio;
    final totalReceita = totalSetup + totalMrr;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFA78BFA), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Desenhe a matemática do seu negócio AI-First. O R\$100K deixa de ser aspiração e vira conta.',
                  style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFFDDD6FE)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        _text(
          'setup_medio',
          'Setup médio por cliente',
          hint: 'Ex.: 3000',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'mrr_medio',
          'MRR médio por cliente',
          hint: 'Ex.: 1200',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'novos_clientes',
          'Novos clientes / mês',
          hint: 'Ex.: 2',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'clientes_recorrentes',
          'Clientes recorrentes',
          hint: 'Ex.: 15',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$novos novos clientes × R\$ ${setupMedio.toStringAsFixed(0)} de setup = R\$ ${totalSetup.toStringAsFixed(0)}',
                style: alnText(13.5, weight: FontWeight.w600, color: const Color(0xFFC4B5FD)),
              ),
              const SizedBox(height: 6),
              Text(
                '$recorrentes recorrentes × R\$ ${mrrMedio.toStringAsFixed(0)}/mês = R\$ ${totalMrr.toStringAsFixed(0)}',
                style: alnText(13.5, weight: FontWeight.w600, color: const Color(0xFFE9D5FF)),
              ),
              const Divider(color: Colors.white12, height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Resultado no cenário:', style: alnText(13, weight: FontWeight.w700, color: kAlnTextSec)),
                  Text(
                    'R\$ ${totalReceita.toStringAsFixed(0)} / mês',
                    style: alnText(18, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── TAB G: AI-FIRST ──
  Widget _buildAiFirstTab() {
    final validated = _aiFirstChecklist.values.where((v) => v).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _text('meu_nicho', 'Meu nicho', hint: 'Ex.: clínicas odontológicas particulares'),
        _text('meu_icp', 'Meu ICP', hint: 'Ex.: donos de clínicas com mais de 3 cadeiras'),
        _text('meu_problema_1', 'Meu problema Nº 1', hint: 'Ex.: orçamentos perdidos sem follow-up'),
        _text('minha_infraestrutura', 'Minha infraestrutura', hint: 'Ex.: Infraestrutura OdontoFlow'),
        _text('meu_mecanismo', 'Meu mecanismo', hint: 'Ex.: OdontoFlow OS™'),
        _text('minha_promessa', 'Minha promessa', hint: 'Ex.: recuperar R\$ 10.000 a R\$ 30.000/mês'),
        _text('meu_setup', 'Meu setup', hint: 'Ex.: R\$ 5.000'),
        _text('meu_mrr', 'Meu MRR', hint: 'Ex.: R\$ 1.500/mês'),
        _text('meta_clientes', 'Meta de clientes', hint: 'Ex.: 20 clínicas ativas'),
        const SizedBox(height: 12),
        const Divider(color: Colors.white12),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0F0E17),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF261D3B)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('The AI-First Offer Test', style: alnText(15, weight: FontWeight.w800, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text('Valide sua oferta antes de construir. Marque cada item honestamente.', style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    ),
                  ),
                  Text('$validated / 19', style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF34D399))),
                ],
              ),
              const SizedBox(height: 12),
              for (final q in kAiFirstChecklistQuestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _aiFirstChecklist[q] == true,
                        activeColor: const Color(0xFF34D399),
                        checkColor: Colors.black,
                        onChanged: (val) {
                          setState(() {
                            _aiFirstChecklist[q] = val == true;
                          });
                        },
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          q,
                          style: alnText(12.5, color: _aiFirstChecklist[q] == true ? Colors.white : Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlansTab() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Planos da oferta (DIY / DWY / DFY)', style: alnText(14, weight: FontWeight.w800))),
              TextButton.icon(
                onPressed: _adicionarPlano,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Adicionar plano'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_planDrafts.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Text(
                'Nenhum plano cadastrado. Crie os planos (DIY, DWY ou DFY) para estruturar a precificação.',
                style: alnText(12, color: kAlnTextSec),
              ),
            )
          else
            for (var index = 0; index < _planDrafts.length; index++) _planCard(index, _planDrafts[index]),
        ],
      );

  Widget _buildStatusTab() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Consumer(
            builder: (context, ref, _) {
              final marketsAsync = ref.watch(businessMarketsProvider);
              final rawMarkets = marketsAsync.asData?.value['markets'];
              final markets = (rawMarkets is List ? rawMarkets : []).whereType<Map>().toList();
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String?>(
                  initialValue: (_marketId != null && markets.any((m) => m['id'] == _marketId)) ? _marketId : null,
                  decoration: const InputDecoration(
                    labelText: 'Mercado conectado',
                    prefixIcon: Icon(Icons.public_rounded, size: 18),
                    hintText: 'Selecione o mercado ancorado a esta oferta',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Nenhum mercado conectado (Geral)'),
                    ),
                    for (final m in markets)
                      DropdownMenuItem<String?>(
                        value: m['id']?.toString(),
                        child: Text('${m['name']}'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _marketId = v),
                ),
              );
            },
          ),
          Consumer(
            builder: (context, ref, _) {
              final bizAsync = ref.watch(businessProvider);
              final infras = bizAsync.asData?.value.infrastructures ?? [];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String?>(
                  initialValue: (_infrastructureId != null && infras.any((i) => i.id == _infrastructureId)) ? _infrastructureId : null,
                  decoration: const InputDecoration(
                    labelText: 'Infraestrutura conectada',
                    prefixIcon: Icon(Icons.account_tree_outlined, size: 18),
                    hintText: 'Selecione a infraestrutura tecnológica vinculada a esta oferta',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Nenhuma infraestrutura conectada (Geral)'),
                    ),
                    for (final i in infras)
                      DropdownMenuItem<String?>(
                        value: i.id,
                        child: Text(i.name.isNotEmpty ? i.name : 'Infraestrutura sem nome'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _infrastructureId = v),
                ),
              );
            },
          ),
          _text('positioning', 'Posicionamento estratégico'),
          _text('personality', 'Personalidade e tom de voz da oferta'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status da oferta'),
              items: const [
                DropdownMenuItem(value: 'ativa', child: Text('Ativa')),
                DropdownMenuItem(value: 'rascunho', child: Text('Rascunho')),
                DropdownMenuItem(value: 'pausada', child: Text('Pausada')),
                DropdownMenuItem(value: 'arquivada', child: Text('Arquivada')),
              ],
              onChanged: (v) => setState(() => _status = v ?? 'rascunho'),
            ),
          ),
        ],
      );

  Widget _planCard(int index, _OfferPlanDraft plan) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF34D399).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.28)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Plano ${index + 1} · ${plan.model}',
                    style: alnText(12.5, weight: FontWeight.w800, color: const Color(0xFF6EE7B7)),
                  ),
                ),
                IconButton(
                  onPressed: () => _removerPlano(index),
                  tooltip: 'Remover plano',
                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFF87171)),
                ),
              ],
            ),
            TextField(controller: plan.name, decoration: const InputDecoration(labelText: 'Nome do plano')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: plan.model,
              decoration: const InputDecoration(labelText: 'Modelo de entrega'),
              items: const [
                DropdownMenuItem(value: 'DIY', child: Text('DIY · Faça você mesmo')),
                DropdownMenuItem(value: 'DWY', child: Text('DWY · Faça com você')),
                DropdownMenuItem(value: 'DFY', child: Text('DFY · Feito para você')),
              ],
              onChanged: (value) => setState(() => plan.model = value ?? 'DIY'),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: plan.setupPrice,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Preço de implementação', prefixText: r'R$ '),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: plan.monthlyPrice,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Mensalidade', prefixText: r'R$ '),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(controller: plan.headline, decoration: const InputDecoration(labelText: 'Headline do plano')),
            const SizedBox(height: 8),
            TextField(
              controller: plan.bullets,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'O que está incluído', hintText: 'Um item por linha ou separado por ponto e vírgula'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: const Color(0xFF13151D),
        titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF34D399).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.diamond_rounded, color: Color(0xFF34D399), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.offer.name.isNotEmpty ? 'Editar Oferta · ${widget.offer.name}' : 'Nova Oferta Comercial',
                style: alnText(16.5, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 820,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Abas da Oferta
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _tabChip(0, 'A promessa', Icons.format_quote_rounded),
                    const SizedBox(width: 8),
                    _tabChip(1, 'Equação de valor', Icons.functions_rounded),
                    const SizedBox(width: 8),
                    _tabChip(2, 'O que eles ganham?', Icons.inventory_2_outlined),
                    const SizedBox(width: 8),
                    _tabChip(3, 'Monetização', Icons.monetization_on_outlined),
                    const SizedBox(width: 8),
                    _tabChip(4, 'Lógica de ROI', Icons.trending_up_rounded),
                    const SizedBox(width: 8),
                    _tabChip(5, 'Metas', Icons.calculate_outlined),
                    const SizedBox(width: 8),
                    _tabChip(6, 'AI-First', Icons.psychology_outlined),
                    const SizedBox(width: 8),
                    _tabChip(7, 'Planos (${_planDrafts.length})', Icons.layers_outlined),
                    const SizedBox(width: 8),
                    _tabChip(8, 'Status', Icons.flag_outlined),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 16),

              // Corpo da Aba Selecionada
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 520),
                child: SingleChildScrollView(
                  child: switch (_tab) {
                    1 => _buildValueEquationTab(),
                    2 => _buildWhatTheyGetTab(),
                    3 => _buildMonetizationTab(),
                    4 => _buildRoiLogicTab(),
                    5 => _buildMetasTab(),
                    6 => _buildAiFirstTab(),
                    7 => _buildPlansTab(),
                    8 => _buildStatusTab(),
                    _ => _buildPromiseTab(),
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF34D399), foregroundColor: Colors.black),
            icon: _saving
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                : const Icon(Icons.check, size: 16),
            label: Text(_saving ? 'Salvando…' : 'Salvar Oferta', style: alnText(13, weight: FontWeight.w800, color: Colors.black)),
          ),
        ],
      );

  Widget _tabChip(int index, String label, IconData icon) {
    final selected = _tab == index;
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      avatar: Icon(icon, size: 14, color: selected ? const Color(0xFF34D399) : Colors.white60),
      label: Text(label),
      selectedColor: const Color(0xFF34D399).withValues(alpha: 0.2),
      side: BorderSide(color: selected ? const Color(0xFF34D399) : Colors.white12),
      onSelected: (_) => setState(() => _tab = index),
    );
  }
}


class _OfferPlanDraft {
  final name = TextEditingController();
  final setupPrice = TextEditingController();
  final monthlyPrice = TextEditingController();
  final headline = TextEditingController();
  final bullets = TextEditingController();
  String model = 'DIY';

  _OfferPlanDraft();

  _OfferPlanDraft.fromMap(Map<String, dynamic> value) {
    name.text = '${value['name'] ?? ''}';
    model = '${value['model'] ?? 'DIY'}'.toUpperCase();
    if (!{'DIY', 'DWY', 'DFY'}.contains(model)) model = 'DIY';
    setupPrice.text = '${value['setup_price'] ?? 0}';
    monthlyPrice.text = '${value['monthly_price'] ?? 0}';
    headline.text = '${value['headline'] ?? ''}';
    final rawBullets = value['bullets'];
    bullets.text = rawBullets is List ? rawBullets.map((item) => item.toString()).join('\n') : '';
  }

  double _money(String value) {
    final text = value.trim();
    final normalized = text.contains(',') ? text.replaceAll('.', '').replaceAll(',', '.') : text;
    return double.tryParse(normalized) ?? 0;
  }

  Map<String, dynamic> toJson() => {
    'name': name.text.trim(),
    'model': model,
    'setup_price': _money(setupPrice.text),
    'monthly_price': _money(monthlyPrice.text),
    'headline': headline.text.trim(),
    'bullets': bullets.text.split(RegExp(r'[\n;]+')).map((item) => item.trim()).where((item) => item.isNotEmpty).toList(),
  };

  void dispose() {
    name.dispose();
    setupPrice.dispose();
    monthlyPrice.dispose();
    headline.dispose();
    bullets.dispose();
  }
}

class _Badge extends StatelessWidget {
  final String texto;
  final Color cor;
  const _Badge({required this.texto, required this.cor});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: cor.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: cor.withValues(alpha: 0.3)),
    ),
    child: Text(
      texto,
      style: alnText(11, weight: FontWeight.w600, color: cor),
    ),
  );
}


class BizAgentsObservatory extends StatelessWidget {
  final List<BizAgent> agents;
  final AsyncValue<Map<String, dynamic>> insights;
  const BizAgentsObservatory({super.key, required this.agents, required this.insights});

  @override
  Widget build(BuildContext context) {
    final rows = (insights.valueOrNull?['agents'] as List? ?? const [])
        .whereType<Map>()
        .map((row) => BizAgentInsight.fromJson(Map<String, dynamic>.from(row)))
        .toList();
    final total = rows.fold<int>(0, (sum, row) => sum + row.totalRuns);
    final completed = rows.fold<int>(0, (sum, row) => sum + row.completedRuns);
    final failures = rows.fold<int>(0, (sum, row) => sum + row.failedRuns);
    final rate = total == 0 ? null : (completed / total * 100).round();
    final available = insights.valueOrNull?['available'] == true;
    final reason = (insights.valueOrNull?['reason'] ?? '').toString();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [const Color(0xFF18152A), const Color(0xFF111827)]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 34, height: 34, decoration: BoxDecoration(color: const Color(0xFF818CF8).withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.insights_rounded, color: Color(0xFFA5B4FC))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Central de operação dos agentes', style: alnText(14, weight: FontWeight.w800)),
            Text(available ? 'Execuções reais do FGA CONNECT vinculadas ao FitFlow.' : (reason.isEmpty ? 'Preparando telemetria dos agentes.' : reason), maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(11.5, color: kAlnTextSec)),
          ])),
          if (insights.isLoading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFA5B4FC))),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _AgentStat(label: 'Agentes ativos', value: '${agents.where((agent) => agent.status == 'ativo').length}', icon: Icons.psychology_rounded, color: const Color(0xFF818CF8)),
          _AgentStat(label: 'Execuções', value: '$total', icon: Icons.bolt_rounded, color: const Color(0xFF38BDF8)),
          _AgentStat(label: 'Conclusão', value: rate == null ? '—' : '$rate%', icon: Icons.verified_rounded, color: const Color(0xFF34D399)),
          _AgentStat(label: 'Falhas', value: '$failures', icon: Icons.warning_amber_rounded, color: failures > 0 ? const Color(0xFFFBBF24) : const Color(0xFF64748B)),
        ]),
      ]),
    );
  }
}

class _AgentStat extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _AgentStat({required this.label, required this.value, required this.icon, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    width: 132,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(11), border: Border.all(color: color.withValues(alpha: 0.2))),
    child: Row(children: [Icon(icon, size: 16, color: color), const SizedBox(width: 7), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: alnText(15, weight: FontWeight.w800, color: color)), Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(9.5, color: kAlnTextSec))]))]),
  );
}

/// Card de exibição do Agente de IA com atalhos para a telemetria operacional.
class BizAgentCard extends ConsumerWidget {
  final BizAgent agent;
  final BizAgentInsight? insight;
  const BizAgentCard({super.key, required this.agent, this.insight});

  Future<void> _editar(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => BizAgentDialog(agent: agent));

  Future<void> _excluir(BuildContext context, WidgetRef ref) async {
    if (!await confirmarBiz(context, 'Excluir o agente "${agent.name}"?')) return;
    try {
      await ref.read(businessRepositoryProvider).remover('agent', agent.id);
      ref.invalidate(businessProvider);
    } catch (e) {
      if (context.mounted) avisoBiz(context, e);
    }
  }

  void _abrirOperacao(BuildContext context) => showDialog<void>(context: context, builder: (_) => _AgentOperationDialog(agent: agent, insight: insight));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const cor = Color(0xFF818CF8);
    final statusColor = switch (agent.status) {
      'ativo' => const Color(0xFF34D399),
      'treinamento' => const Color(0xFFFBBF24),
      'pausado' => const Color(0xFF94A3B8),
      _ => const Color(0xFFF87171),
    };
    final statusLabel = switch (agent.status) {
      'ativo' => 'Ativo',
      'treinamento' => 'Em Treinamento',
      'pausado' => 'Pausado',
      _ => 'Arquivado',
    };

    return BizCard(
      color: cor,
      onTap: () => _abrirOperacao(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(11)),
                child: const Icon(Icons.psychology_rounded, color: cor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(agent.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(15.5, weight: FontWeight.w800)),
                    Row(
                      children: [
                        CircleAvatar(radius: 3.5, backgroundColor: statusColor),
                        const SizedBox(width: 5),
                        Text(statusLabel, style: alnText(11, color: statusColor, weight: FontWeight.w600)),
                        if (agent.strategyName.isNotEmpty) ...[
                          Text(' · ${agent.strategyName}', style: alnText(11, color: kAlnTextSec)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.visibility_outlined, size: 18, color: Color(0xFF38BDF8)),
                tooltip: 'Ver operação',
                onPressed: () => _abrirOperacao(context),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF818CF8)),
                tooltip: 'Editar agente',
                onPressed: () => _editar(context),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFF87171)),
                tooltip: 'Excluir agente',
                onPressed: () => _excluir(context, ref),
              ),
            ],
          ),
          if (agent.roleDescription.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              agent.roleDescription,
              style: alnText(12.5, color: Colors.white70),
            ),
          ],
          if (agent.functions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Atuação principal', style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec)),
            const SizedBox(height: 5),
            for (final f in agent.functions.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.bolt_rounded, size: 14, color: Color(0xFF818CF8)),
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(f, style: alnText(12, color: Colors.white))),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 7, runSpacing: 6, children: [
            _Badge(texto: '${insight?.totalRuns ?? 0} execuções', cor: const Color(0xFF38BDF8)),
            _Badge(texto: insight?.successRate == null ? 'Sem histórico' : '${insight!.successRate}% concluídas', cor: const Color(0xFF34D399)),
            _Badge(texto: insight?.failedRuns == 0 ? 'Sem falhas' : '${insight!.failedRuns} falhas', cor: insight?.failedRuns == 0 ? const Color(0xFF64748B) : const Color(0xFFFBBF24)),
          ]),
          if (agent.performanceMetrics.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('📊 Base de Performance:', style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec)),
            const SizedBox(height: 5),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: [
                for (final m in agent.performanceMetrics)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF34D399).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      m.target.isNotEmpty ? '${m.name} (${m.target})' : m.name,
                      style: alnText(11, weight: FontWeight.w700, color: const Color(0xFF34D399)),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 13),
          OutlinedButton.icon(onPressed: () => _abrirOperacao(context), icon: const Icon(Icons.insights_rounded, size: 16), label: const Text('Ver operação e histórico')),
        ],
      ),
    );
  }
}

class _AgentOperationDialog extends StatelessWidget {
  final BizAgent agent;
  final BizAgentInsight? insight;
  const _AgentOperationDialog({required this.agent, this.insight});

  String _when(String value) {
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return 'Agora';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: const Color(0xFF121425),
    insetPadding: const EdgeInsets.all(20),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [const Icon(Icons.psychology_rounded, color: Color(0xFFA5B4FC)), const SizedBox(width: 9), Expanded(child: Text(agent.name, style: alnText(18, weight: FontWeight.w800))), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))]),
          const SizedBox(height: 6),
          Text(agent.roleDescription.isEmpty ? 'Sem descrição operacional registrada.' : agent.roleDescription, style: alnText(12.5, color: kAlnTextSec)),
          const SizedBox(height: 18),
          Wrap(spacing: 10, runSpacing: 10, children: [
            _AgentStat(label: 'Execuções', value: '${insight?.totalRuns ?? 0}', icon: Icons.bolt_rounded, color: const Color(0xFF38BDF8)),
            _AgentStat(label: 'Concluídas', value: '${insight?.completedRuns ?? 0}', icon: Icons.check_circle_outline, color: const Color(0xFF34D399)),
            _AgentStat(label: 'Falhas', value: '${insight?.failedRuns ?? 0}', icon: Icons.error_outline, color: const Color(0xFFFBBF24)),
            _AgentStat(label: 'Taxa de conclusão', value: insight?.successRate == null ? '—' : '${insight!.successRate}%', icon: Icons.trending_up_rounded, color: const Color(0xFFA5B4FC)),
          ]),
          const SizedBox(height: 20),
          Text('Linha de atividade', style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (insight == null || insight!.recentRuns.isEmpty)
            Text('Este agente ainda não possui execuções registradas para o CT conectado.', style: alnText(12, color: kAlnTextSec))
          else
            for (final run in insight!.recentRuns)
              ListTile(contentPadding: EdgeInsets.zero, leading: Icon(run['status'] == 'completed' ? Icons.check_circle : run['status'] == 'failed' ? Icons.error : Icons.pause_circle_outline, color: run['status'] == 'completed' ? const Color(0xFF34D399) : const Color(0xFFFBBF24)), title: Text(run['status'] == 'completed' ? 'Execução concluída' : run['status'] == 'failed' ? 'Execução com falha' : 'Execução dispensada', style: alnText(12.5, weight: FontWeight.w700)), subtitle: Text(_when('${run['created_at'] ?? ''}'), style: alnText(11, color: kAlnTextSec))),
          const SizedBox(height: 14),
          Text('Base de contexto', style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 7),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final input in agent.contextInputs) _Badge(texto: input, cor: const Color(0xFF38BDF8))]),
          const SizedBox(height: 14),
          Text('Funções configuradas', style: alnText(14, weight: FontWeight.w800)),
          const SizedBox(height: 7),
          for (final function in agent.functions) Padding(padding: const EdgeInsets.only(bottom: 5), child: Text('• $function', style: alnText(12.5, color: Colors.white70))),
        ])),
      ),
    ),
  );
}
