import 'package:flutter/material.dart';
import '../data/business.dart';
import '../data/business_layers.dart';
import 'alinhamento_theme.dart';
import 'business_architecture.dart';
import 'business_data_source_card.dart';
import 'business_data_dialog.dart';
import 'front_office_pricing_dialog.dart';
import 'infra_blueprint_dialog.dart';

enum BizInfraOfficeView {
  all('5 Camadas', Icons.layers_outlined),
  frontOffice('Front Office', Icons.storefront_rounded),
  backOffice('Back Office', Icons.dns_rounded),
  split('Divisão Front ⟷ Back', Icons.compare_arrows_rounded);

  final String label;
  final IconData icon;
  const BizInfraOfficeView(this.label, this.icon);
}

class BizInfrastructureLayers extends StatefulWidget {
  final BizInfra infra;
  final List<BizConnection> connections;
  final Widget Function(BizConnection) nodeBuilder;
  final ValueChanged<String> onConnect;
  final VoidCallback onEdit;

  const BizInfrastructureLayers({
    super.key,
    required this.infra,
    required this.connections,
    required this.nodeBuilder,
    required this.onConnect,
    required this.onEdit,
  });

  @override
  State<BizInfrastructureLayers> createState() => _BizInfrastructureLayersState();
}

class _BizInfrastructureLayersState extends State<BizInfrastructureLayers> {
  BizInfraOfficeView _activeView = BizInfraOfficeView.all;

  bool _isFrontOfficeLayer(String layerId) => layerId == 'interface';

  bool _isFrontOfficeConnection(BizConnection c) =>
      c.layer == 'interface' || c.kind == 'atendimento';

  @override
  Widget build(BuildContext context) {
    final frontConnections =
        widget.connections.where(_isFrontOfficeConnection).toList();
    final backConnections =
        widget.connections.where((c) => !_isFrontOfficeConnection(c)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BizArchitecture(value: widget.infra.architecture),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                'Estrutura Operacional',
                style: alnText(15, weight: FontWeight.w800),
              ),
            ),
            IconButton(
              tooltip: 'Visualização 360° da Infraestrutura',
              onPressed: () => openInfraBlueprint(
                context,
                infra: widget.infra,
                connections: widget.connections,
                nodeBuilder: widget.nodeBuilder,
                onConnect: widget.onConnect,
              ),
              icon: const Icon(Icons.hub_rounded, size: 20, color: Color(0xFF38BDF8)),
            ),
            const SizedBox(width: 4),
            TextButton.icon(
              onPressed: widget.onEdit,
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Estruturar'),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Seletor Criativo de Visualização (Geral / Front / Back / Split)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final view in BizInfraOfficeView.values) ...[
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 10),
                  child: ChoiceChip(
                    avatar: Icon(
                      view.icon,
                      size: 16,
                      color: _activeView == view
                          ? Colors.white
                          : (view == BizInfraOfficeView.frontOffice
                              ? const Color(0xFF38BDF8)
                              : view == BizInfraOfficeView.backOffice
                                  ? const Color(0xFFA78BFA)
                                  : kAlnTextSec),
                    ),
                    label: Text(
                      view.label,
                      style: alnText(
                        12,
                        weight: _activeView == view
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: _activeView == view ? Colors.white : kAlnTextSec,
                      ),
                    ),
                    selected: _activeView == view,
                    selectedColor: view == BizInfraOfficeView.frontOffice
                        ? const Color(0xFF0284C7)
                        : view == BizInfraOfficeView.backOffice
                            ? const Color(0xFF7C3AED)
                            : (view == BizInfraOfficeView.split
                                ? const Color(0xFF0F766E)
                                : kAlnPrimary),
                    backgroundColor: Colors.white.withValues(alpha: 0.04),
                    side: BorderSide(
                      color: _activeView == view
                          ? Colors.transparent
                          : Colors.white.withValues(alpha: 0.12),
                    ),
                    onSelected: (selected) {
                      if (selected) setState(() => _activeView = view);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),

        // Renderização conforme a visão ativa
        switch (_activeView) {
          BizInfraOfficeView.all => _buildLayersList(bizLayers),
          BizInfraOfficeView.frontOffice => _buildOfficeFocusedView(
              isFront: true,
              connections: frontConnections,
            ),
          BizInfraOfficeView.backOffice => _buildOfficeFocusedView(
              isFront: false,
              connections: backConnections,
            ),
          BizInfraOfficeView.split => _buildSplitHandoffView(
              frontConnections: frontConnections,
              backConnections: backConnections,
            ),
        },
      ],
    );
  }

  /// Visão padrão das 5 camadas, com tags visuais de Front Office ou Back Office
  Widget _buildLayersList(List<BizLayerSpec> layers) {
    return Column(
      children: [
        for (final spec in layers)
          Builder(
            builder: (context) {
              final plan = widget.infra.layers[spec.id]!;
              final automatic =
                  spec.id == 'dados' ? widget.infra.dataSources : [];
              final summary = (widget.infra.layerSummary['layers'] as List? ??
                      [])
                  .where((row) => row['id'] == spec.id)
                  .firstOrNull;
              final status = summary?['status']?.toString() ?? plan.status;
              final modules = widget.connections
                  .where((connection) => connection.layer == spec.id)
                  .toList();
              final isFront = _isFrontOfficeLayer(spec.id);
              final color = const [
                Color(0xFF22D3EE),
                Color(0xFFA78BFA),
                Color(0xFFFBBF24),
                Color(0xFF4ADE80),
                Color(0xFFFB7185),
              ][bizLayers.indexOf(spec)];

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .035),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color.withValues(alpha: .25)),
                ),
                child: ExpansionTile(
                  shape: const Border(),
                  collapsedShape: const Border(),
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: color.withValues(alpha: .15),
                    child: Text(
                      '${bizLayers.indexOf(spec) + 1}',
                      style: alnText(12, color: color, weight: FontWeight.w800),
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${spec.name.toUpperCase()} · ${spec.purpose}',
                          style: alnText(12.5, weight: FontWeight.w800),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: isFront
                              ? const Color(0xFF38BDF8).withValues(alpha: 0.15)
                              : const Color(0xFFA78BFA).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isFront
                                ? const Color(0xFF38BDF8).withValues(alpha: 0.4)
                                : const Color(0xFFA78BFA)
                                    .withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          isFront ? 'FRONT OFFICE' : 'BACK OFFICE',
                          style: alnText(
                            9.5,
                            weight: FontWeight.w800,
                            color: isFront
                                ? const Color(0xFF38BDF8)
                                : const Color(0xFFA78BFA),
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    '${modules.length + automatic.length} módulo(s) · ${bizLayerStatuses[status] ?? status}',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        spec.principle,
                        style: alnText(12, color: color),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        spec.items.map((item) => '• $item').join('\n'),
                        style: alnText(12, color: kAlnTextSec),
                      ),
                    ),
                    if (plan.plan.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(plan.plan, style: alnText(12.5)),
                      ),
                    ],
                    if (plan.owner.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Responsável: ${plan.owner}',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ),
                    if (plan.evidence.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Evidências / KPIs: ${plan.evidence}',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    for (final source in automatic)
                      BusinessDataSourceCard(
                        source: source,
                        onOpen: () => showDialog(
                          context: context,
                          builder: (_) => BusinessDataDialog(
                            infrastructureId: widget.infra.id,
                            name: widget.infra.name,
                          ),
                        ),
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final module in modules) widget.nodeBuilder(module),
                      ],
                    ),
                    if (modules.isEmpty && automatic.isEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Nenhum módulo nesta camada ainda.',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => widget.onConnect(spec.id),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Adicionar módulo nesta camada'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  /// Visão focada exclusivamente no Front Office ou Back Office
  Widget _buildOfficeFocusedView({
    required bool isFront,
    required List<BizConnection> connections,
  }) {
    final themeColor =
        isFront ? const Color(0xFF38BDF8) : const Color(0xFFA78BFA);
    final title = isFront
        ? 'Front Office · Linha de Frente'
        : 'Back Office · Sala de Máquinas';
    final desc = isFront
        ? 'Canais de contato, interfaces com o cliente, captação de leads, agentes conversacionais e experiência do usuário.'
        : 'Fontes de dados, esteiras assíncronas, modelos de inteligência interna, automações de APIs e governança.';
    final archKey = isFront ? 'front_office' : 'back_office';
    final archDesc = widget.infra.architecture[archKey] ?? '';

    final relevantLayers = isFront
        ? bizLayers.where((s) => s.id == 'interface').toList()
        : bizLayers.where((s) => s.id != 'interface').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: themeColor.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: themeColor.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isFront ? Icons.storefront_rounded : Icons.dns_rounded,
                    color: themeColor,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: alnText(14.5,
                          color: themeColor, weight: FontWeight.w800),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: themeColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${connections.length + (isFront ? 0 : widget.infra.dataSources.length)} ativos',
                      style: alnText(11,
                          color: themeColor, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                desc,
                style: alnText(12, color: kAlnTextSec),
              ),
              if (archDesc.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.tips_and_updates_outlined,
                          size: 16, color: themeColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          archDesc,
                          style: alnText(11.5, color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (isFront) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7).withValues(alpha: 0.25),
                        foregroundColor: const Color(0xFF38BDF8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: () => openFrontOfficePricing(
                        context,
                        infra: widget.infra,
                        onApplied: () => setState(() {}),
                      ),
                      icon: const Icon(Icons.price_change_outlined, size: 16),
                      label: const Text('Precificar por Base Econômica'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF38BDF8),
                        side: const BorderSide(color: Color(0xFF0284C7)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onPressed: () => openInfraBlueprint(
                        context,
                        infra: widget.infra,
                        connections: widget.connections,
                        nodeBuilder: widget.nodeBuilder,
                        onConnect: widget.onConnect,
                      ),
                      icon: const Icon(Icons.hub_rounded, size: 16),
                      label: const Text('Visualização 360° da Infra'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildLayersList(relevantLayers),
      ],
    );
  }

  /// Visão criativa Split View com o fluxo de handoff entre Front Office e Back Office
  Widget _buildSplitHandoffView({
    required List<BizConnection> frontConnections,
    required List<BizConnection> backConnections,
  }) {
    final frontColor = const Color(0xFF38BDF8);
    final backColor = const Color(0xFFA78BFA);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;

        final frontWidget = Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: frontColor.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: frontColor.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: frontColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.storefront_rounded,
                        color: frontColor, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FRONT OFFICE',
                          style: alnText(13,
                              color: frontColor, weight: FontWeight.w900),
                        ),
                        Text(
                          'Linha de Frente & Contato',
                          style: alnText(11, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: frontColor.withValues(alpha: 0.2),
                    child: Text(
                      '${frontConnections.length}',
                      style: alnText(11,
                          color: frontColor, weight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Módulos de Interface & Canais:',
                style: alnText(11.5,
                    color: Colors.white70, weight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (frontConnections.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.02),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05)),
                  ),
                  child: Text(
                    'Nenhum módulo de linha de frente conectado ainda.',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in frontConnections) widget.nodeBuilder(c),
                  ],
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: frontColor,
                  side: BorderSide(color: frontColor.withValues(alpha: 0.4)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: () => widget.onConnect('interface'),
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Encaixar canal / front'),
              ),
            ],
          ),
        );

        final connectorWidget = Padding(
          padding: EdgeInsets.symmetric(
            vertical: isWide ? 0 : 8,
            horizontal: isWide ? 8 : 0,
          ),
          child: isWide
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.arrow_forward_rounded,
                        color: Colors.white38, size: 18),
                    const SizedBox(height: 4),
                    Text(
                      'Handoff\nEventos',
                      textAlign: TextAlign.center,
                      style: alnText(9.5, color: Colors.white38),
                    ),
                    const SizedBox(height: 4),
                    Icon(Icons.arrow_back_rounded,
                        color: Colors.white38, size: 18),
                  ],
                )
              : Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.arrow_downward_rounded,
                            color: Colors.white38, size: 14),
                        const SizedBox(width: 6),
                        Text(
                          'Handoff Bidirecional de Eventos & Dados',
                          style: alnText(10, color: Colors.white38),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.arrow_upward_rounded,
                            color: Colors.white38, size: 14),
                      ],
                    ),
                  ),
                ),
        );

        final backWidget = Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: backColor.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: backColor.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: backColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child:
                        Icon(Icons.dns_rounded, color: backColor, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'BACK OFFICE',
                          style: alnText(13,
                              color: backColor, weight: FontWeight.w900),
                        ),
                        Text(
                          'Sala de Máquinas & Motores',
                          style: alnText(11, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: backColor.withValues(alpha: 0.2),
                    child: Text(
                      '${backConnections.length + widget.infra.dataSources.length}',
                      style:
                          alnText(11, color: backColor, weight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Motores, Dados, IA & Governança:',
                style: alnText(11.5,
                    color: Colors.white70, weight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final source in widget.infra.dataSources)
                BusinessDataSourceCard(
                  source: source,
                  onOpen: () => showDialog(
                    context: context,
                    builder: (_) => BusinessDataDialog(
                      infrastructureId: widget.infra.id,
                      name: widget.infra.name,
                    ),
                  ),
                ),
              if (backConnections.isEmpty && widget.infra.dataSources.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.02),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05)),
                  ),
                  child: Text(
                    'Nenhum módulo de back office conectado ainda.',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in backConnections) widget.nodeBuilder(c),
                  ],
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: backColor,
                  side: BorderSide(color: backColor.withValues(alpha: 0.4)),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                onPressed: () => widget.onConnect('dados'),
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Encaixar módulo interno'),
              ),
            ],
          ),
        );

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: frontWidget),
              connectorWidget,
              Expanded(child: backWidget),
            ],
          );
        } else {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              frontWidget,
              connectorWidget,
              backWidget,
            ],
          );
        }
      },
    );
  }
}
