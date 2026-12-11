import 'package:flutter/material.dart';
import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'front_office_pricing_dialog.dart';
import 'business_data_source_card.dart';
import 'business_data_dialog.dart';

Future<void> openInfraBlueprint(
  BuildContext context, {
  required BizInfra infra,
  required List<BizConnection> connections,
  required Widget Function(BizConnection) nodeBuilder,
  required ValueChanged<String> onConnect,
}) =>
    showDialog(
      context: context,
      builder: (_) => InfraBlueprintDialog(
        infra: infra,
        connections: connections,
        nodeBuilder: nodeBuilder,
        onConnect: onConnect,
      ),
    );

class InfraBlueprintDialog extends StatefulWidget {
  final BizInfra infra;
  final List<BizConnection> connections;
  final Widget Function(BizConnection) nodeBuilder;
  final ValueChanged<String> onConnect;

  const InfraBlueprintDialog({
    super.key,
    required this.infra,
    required this.connections,
    required this.nodeBuilder,
    required this.onConnect,
  });

  @override
  State<InfraBlueprintDialog> createState() => _InfraBlueprintDialogState();
}

class _InfraBlueprintDialogState extends State<InfraBlueprintDialog> {
  int _activeTab = 0; // 0: Panorama 360°, 1: Fluxo de Valor, 2: Escala Comercial

  bool _isFrontOffice(BizConnection c) =>
      c.layer == 'interface' || c.kind == 'atendimento';

  String _formatMoney(double val) {
    final rounded = val.round();
    final str = rounded.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
    return 'R\$ $str';
  }

  @override
  Widget build(BuildContext context) {
    final infra = widget.infra;
    final r = infra.readiness;
    final readinessColor = prontidaoColor(r.state);

    final frontConns = widget.connections.where(_isFrontOffice).toList();
    final backConns = widget.connections.where((c) => !_isFrontOffice(c)).toList();

    return Dialog.fullscreen(
      backgroundColor: kAlnBackground,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: kAlnSurface.withValues(alpha: 0.95),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF38BDF8), Color(0xFFA78BFA)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.hub_rounded, color: Colors.black, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          infra.name,
                          style: alnText(16.5, weight: FontWeight.w900),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: readinessColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: readinessColor.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            prontidaoLabel(r.state).toUpperCase(),
                            style: alnText(10,
                                weight: FontWeight.w800, color: readinessColor),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${infra.client.isEmpty ? 'Infraestrutura Geral' : infra.client} · ${envLabel(infra.environment)} · Panorama Holístico 360°',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF38BDF8),
                side: const BorderSide(color: Color(0xFF0284C7)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: () => openFrontOfficePricing(
                context,
                infra: infra,
                onApplied: () => setState(() {}),
              ),
              icon: const Icon(Icons.payments_outlined, size: 17),
              label: const Text('Precificador Front Office'),
            ),
            const SizedBox(width: 12),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white10)),
              ),
              child: Row(
                children: [
                  _navTab(0, '🌐 Panorama 360° (Front ⟷ Back)',
                      Icons.compare_arrows_rounded),
                  const SizedBox(width: 8),
                  _navTab(1, '⚡ Fluxo de Valor & Dados', Icons.timeline_rounded),
                  const SizedBox(width: 8),
                  _navTab(
                      2, '📈 Escala Comercial (10 a 15 Clientes)', Icons.trending_up_rounded),
                ],
              ),
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: switch (_activeTab) {
            0 => _buildPanoramaTab(frontConns, backConns),
            1 => _buildValueFlowTab(frontConns, backConns),
            2 => _buildScaleTab(),
            _ => const SizedBox(),
          },
        ),
      ),
    );
  }

  Widget _navTab(int index, String title, IconData icon) {
    final active = _activeTab == index;
    return InkWell(
      onTap: () => setState(() => _activeTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? const Color(0xFF38BDF8) : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? const Color(0xFF38BDF8) : kAlnTextSec,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: alnText(
                12.5,
                weight: active ? FontWeight.w800 : FontWeight.w500,
                color: active ? Colors.white : kAlnTextSec,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // ABA 1: PANORAMA 360° (Front ⟷ Handoff ⟷ Back)
  // ==========================================
  Widget _buildPanoramaTab(
    List<BizConnection> frontConns,
    List<BizConnection> backConns,
  ) {
    final setup = widget.infra.commercial.setup;
    final monthly = widget.infra.commercial.monthly;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Métricas de Alto Nível
        Row(
          children: [
            _StatCard(
              title: 'FRONT OFFICE',
              value: '${frontConns.length} Módulo(s)',
              subtitle: 'Canais, Atendimento & Contato',
              color: const Color(0xFF38BDF8),
              icon: Icons.storefront_rounded,
            ),
            const SizedBox(width: 14),
            _StatCard(
              title: 'BACK OFFICE',
              value: '${backConns.length + widget.infra.dataSources.length} Itens',
              subtitle: 'Dados, IA, APIs & Governança',
              color: const Color(0xFFA78BFA),
              icon: Icons.dns_rounded,
            ),
            const SizedBox(width: 14),
            _StatCard(
              title: 'CONTRATO COMERCIAL',
              value: setup > 0 ? _formatMoney(setup) : 'A definir',
              subtitle: monthly > 0
                  ? '+ ${_formatMoney(monthly)}/mês'
                  : 'Setup + Recorrência',
              color: const Color(0xFF34D399),
              icon: Icons.monetization_on_rounded,
            ),
            const SizedBox(width: 14),
            _StatCard(
              title: 'MARGEM DE CONTRIBUIÇÃO',
              value: widget.infra.marginPct != null
                  ? '${widget.infra.marginPct!.toStringAsFixed(0)}%'
                  : 'N/A',
              subtitle: 'Margem estimada da infra',
              color: const Color(0xFFFBBF24),
              icon: Icons.pie_chart_rounded,
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Blueprint Central (Dividido em Front, Handoff e Back)
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            final frontSection = _buildFrontOfficeBox(frontConns);
            final handoffSection = _buildHandoffBridgeBox(isWide);
            final backSection = _buildBackOfficeBox(backConns);

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: frontSection),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: handoffSection,
                  ),
                  Expanded(flex: 6, child: backSection),
                ],
              );
            } else {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  frontSection,
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: handoffSection,
                  ),
                  backSection,
                ],
              );
            }
          },
        ),
      ],
    );
  }

  Widget _buildFrontOfficeBox(List<BizConnection> conns) {
    const frontColor = Color(0xFF38BDF8);
    final arch = widget.infra.architecture['front_office'] ?? '';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: frontColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: frontColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: frontColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.storefront_rounded,
                    color: frontColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FRONT OFFICE',
                      style: alnText(15,
                          color: frontColor, weight: FontWeight.w900),
                    ),
                    Text(
                      'Linha de Frente · Clientes & Captação',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              CircleAvatar(
                radius: 14,
                backgroundColor: frontColor.withValues(alpha: 0.2),
                child: Text(
                  '${conns.length}',
                  style: alnText(12,
                      weight: FontWeight.w900, color: frontColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (arch.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lightbulb_outline,
                      size: 16, color: frontColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      arch,
                      style: alnText(11.5, color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
          Text(
            'Canais de Entrada & Experiência:',
            style: alnText(12,
                weight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 8),
          if (conns.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: Text(
                'Nenhum módulo de canal ou atendimento encaixado ainda.',
                style: alnText(12, color: kAlnTextSec),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in conns) widget.nodeBuilder(c),
              ],
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: frontColor,
              side: BorderSide(color: frontColor.withValues(alpha: 0.5)),
            ),
            onPressed: () => widget.onConnect('interface'),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Encaixar Canal / Atendimento'),
          ),
        ],
      ),
    );
  }

  Widget _buildHandoffBridgeBox(bool isWide) {
    if (isWide) {
      return Container(
        width: 140,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          children: [
            const Icon(Icons.sync_alt_rounded,
                color: Color(0xFF38BDF8), size: 24),
            const SizedBox(height: 8),
            Text(
              'PONTE DE\nHANDOFF',
              textAlign: TextAlign.center,
              style: alnText(10.5,
                  weight: FontWeight.w900, color: Colors.white),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Eventos ➔\nWebhooks\nPrompts',
                textAlign: TextAlign.center,
                style: alnText(9, color: Colors.white60),
              ),
            ),
            const SizedBox(height: 12),
            const Icon(Icons.keyboard_double_arrow_right_rounded,
                color: Color(0xFF38BDF8), size: 22),
            const SizedBox(height: 8),
            const Icon(Icons.keyboard_double_arrow_left_rounded,
                color: Color(0xFFA78BFA), size: 22),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '⬅ Decisão\n⬅ Dados\n⬅ Ação',
                textAlign: TextAlign.center,
                style: alnText(9, color: Colors.white60),
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.sync_alt_rounded,
                color: Color(0xFF38BDF8), size: 18),
            const SizedBox(width: 8),
            Text(
              'Ponte de Handoff Bidirecional (Eventos ⟷ Dados & Decisão)',
              style: alnText(11,
                  weight: FontWeight.w700, color: Colors.white70),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildBackOfficeBox(List<BizConnection> conns) {
    const backColor = Color(0xFFA78BFA);
    final arch = widget.infra.architecture['back_office'] ?? '';
    final sources = widget.infra.dataSources;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: backColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: backColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: backColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.dns_rounded, color: backColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BACK OFFICE',
                      style: alnText(15,
                          color: backColor, weight: FontWeight.w900),
                    ),
                    Text(
                      'Sala de Máquinas · Inteligência, Dados & Motor',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              CircleAvatar(
                radius: 14,
                backgroundColor: backColor.withValues(alpha: 0.2),
                child: Text(
                  '${conns.length + sources.length}',
                  style: alnText(12,
                      weight: FontWeight.w900, color: backColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (arch.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.settings_suggest_outlined,
                      size: 16, color: backColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      arch,
                      style: alnText(11.5, color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),

          // Fontes de Dados Automáticas
          if (sources.isNotEmpty) ...[
            Text(
              'Fontes de Dados Conectadas (RAG / BI):',
              style: alnText(12,
                  weight: FontWeight.w800, color: Colors.white),
            ),
            const SizedBox(height: 8),
            for (final source in sources)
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
            const SizedBox(height: 12),
          ],

          Text(
            'Motores Internos (Dados, IA, Orquestração e Governança):',
            style: alnText(12,
                weight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 8),
          if (conns.isEmpty && sources.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: Text(
                'Nenhum módulo interno conectado ainda.',
                style: alnText(12, color: kAlnTextSec),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in conns) widget.nodeBuilder(c),
              ],
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: backColor,
              side: BorderSide(color: backColor.withValues(alpha: 0.5)),
            ),
            onPressed: () => widget.onConnect('dados'),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Encaixar Módulo no Back Office'),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ABA 2: FLUXO DE VALOR (Passo a Passo)
  // ==========================================
  Widget _buildValueFlowTab(
    List<BizConnection> frontConns,
    List<BizConnection> backConns,
  ) {
    final steps = [
      (
        '1. Captação & Contato no Front Office',
        'O cliente ou lead envia mensagem via WhatsApp, preenche formulário no App ou interage no chat web.',
        Icons.chat_bubble_outline_rounded,
        const Color(0xFF38BDF8),
        'Front Office · Linha de Frente',
      ),
      (
        '2. Ingestão de Evento na Ponte',
        'O webhook do canal dispara o evento padronizado com payload, token e metadados contextuais.',
        Icons.bolt_rounded,
        const Color(0xFFFBBF24),
        'Handoff Bridge · Barramento',
      ),
      (
        '3. Recuperação de Memória & RAG no Banco',
        'A camada de Dados busca histórico do cliente, preferências, regras do negócio e contexto no banco PostgreSQL.',
        Icons.storage_rounded,
        const Color(0xFF22D3EE),
        'Back Office · Camada de Dados',
      ),
      (
        '4. Decisão & Raciocínio pelo Agente de IA',
        'O modelo de inteligência analisa o contexto enriquecido e seleciona a ferramenta necessária.',
        Icons.psychology_rounded,
        const Color(0xFFA78BFA),
        'Back Office · Inteligência',
      ),
      (
        '5. Orquestração & Execução de Ações',
        'Chamadas de APIs para agendamento, consulta financeira ou alteração de status são executadas e validadas.',
        Icons.account_tree_rounded,
        const Color(0xFF4ADE80),
        'Back Office · Orquestração',
      ),
      (
        '6. Devolução da Experiência no Canal',
        'A resposta assertiva e personalizada retorna instantaneamente para o usuário no WhatsApp ou tela do app.',
        Icons.reply_rounded,
        const Color(0xFF38BDF8),
        'Front Office · Experiência do Cliente',
      ),
      (
        '7. Governança, Auditoria & Métricas de Custo',
        'Registro de telemetria, custos de tokens de IA, revisão humana contingencial e avaliação de KPIs.',
        Icons.shield_outlined,
        const Color(0xFFFB7185),
        'Back Office · Governança',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              const Icon(Icons.route_rounded,
                  color: Color(0xFF38BDF8), size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Este é o fluxo ponta a ponta de como o valor é gerado: o lead entra na linha de frente (Front Office), é enriquecido e decidido na sala de máquinas (Back Office), e a entrega retorna para o cliente.',
                  style: alnText(12.5, color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < steps.length; i++) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: steps[i].$4.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: steps[i].$4.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: steps[i].$4.withValues(alpha: 0.2),
                  child: Icon(steps[i].$3, color: steps[i].$4, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              steps[i].$1,
                              style: alnText(14,
                                  weight: FontWeight.w800,
                                  color: Colors.white),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: steps[i].$4.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              steps[i].$5,
                              style: alnText(10,
                                  weight: FontWeight.w700,
                                  color: steps[i].$4),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        steps[i].$2,
                        style: alnText(12.5, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (i < steps.length - 1)
            Padding(
              padding: const EdgeInsets.only(left: 32, top: 4, bottom: 4),
              child: Container(
                width: 2,
                height: 18,
                color: steps[i].$4.withValues(alpha: 0.4),
              ),
            ),
        ],
      ],
    );
  }

  // ==========================================
  // ABA 3: ESCALA COMERCIAL (10 a 15 Clientes)
  // ==========================================
  Widget _buildScaleTab() {
    final setup = widget.infra.commercial.setup > 0
        ? widget.infra.commercial.setup
        : 30000.0;
    final monthly = widget.infra.commercial.monthly > 0
        ? widget.infra.commercial.monthly
        : 3500.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF0284C7).withValues(alpha: 0.15),
                const Color(0xFF7C3AED).withValues(alpha: 0.15),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.rocket_launch_rounded,
                      color: Color(0xFF38BDF8), size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tese de Negócio: O Alvo de 10 a 15 Clientes',
                      style: alnText(16,
                          weight: FontWeight.w900, color: Colors.white),
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => openFrontOfficePricing(
                      context,
                      infra: widget.infra,
                      onApplied: () => setState(() {}),
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Simular & Ajustar'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '• Não se cobra por automação avulsa ou entregável. Cobra-se pela base econômica do problema resolvido.\n'
                '• Setup Premium (10% a 20% do valor capturável) gera injeção de caixa imediato para alavancar a máquina.\n'
                '• Recorrência mensal garante a saúde financeira e previsibilidade operacional.\n'
                '• Com 10 a 15 clientes contratando esta mesma infraestrutura, o negócio atinge sustentabilidade e alta margem.',
                style: alnText(12.5, color: Colors.white70),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Comparativo Detalhado
        Row(
          children: [
            _ScaleComparisonCard(
              title: '10 Clientes (Piso de Validação)',
              clients: 10,
              setupPerClient: setup,
              monthlyPerClient: monthly,
              color: const Color(0xFF38BDF8),
            ),
            const SizedBox(width: 16),
            _ScaleComparisonCard(
              title: '15 Clientes (Meta de Escala)',
              clients: 15,
              setupPerClient: setup,
              monthlyPerClient: monthly,
              color: const Color(0xFF34D399),
              isWinner: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title, value, subtitle;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: alnText(11,
                      weight: FontWeight.w800, color: color),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: alnText(18, weight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: alnText(11, color: kAlnTextSec),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScaleComparisonCard extends StatelessWidget {
  final String title;
  final int clients;
  final double setupPerClient, monthlyPerClient;
  final Color color;
  final bool isWinner;

  const _ScaleComparisonCard({
    required this.title,
    required this.clients,
    required this.setupPerClient,
    required this.monthlyPerClient,
    required this.color,
    this.isWinner = false,
  });

  String _format(double v) {
    final str = v.round().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
    return 'R\$ $str';
  }

  @override
  Widget build(BuildContext context) {
    final totalSetup = setupPerClient * clients;
    final totalMrr = monthlyPerClient * clients;
    final totalArr = totalMrr * 12;
    final totalYearOne = totalSetup + totalArr;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: color.withValues(alpha: isWinner ? 0.6 : 0.25),
            width: isWinner ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: alnText(15,
                        weight: FontWeight.w900, color: color),
                  ),
                ),
                if (isWinner)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'ESTÁGIO MÁXIMO',
                      style: alnText(10,
                          weight: FontWeight.w800, color: color),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _metricRow('Setup por Cliente:', _format(setupPerClient)),
            _metricRow('Recorrência por Cliente:', '${_format(monthlyPerClient)}/mês'),
            const Divider(color: Colors.white12, height: 24),
            _metricRow('🚀 Setup Total (Alavancagem de Caixa):', _format(totalSetup),
                isBold: true, highlightColor: const Color(0xFF38BDF8)),
            _metricRow('🛡️ MRR Total (Receita Recorrente Mensal):', '${_format(totalMrr)}/mês',
                isBold: true, highlightColor: const Color(0xFF34D399)),
            _metricRow('📅 ARR (Recorrência Anualizada):', _format(totalArr)),
            const Divider(color: Colors.white12, height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Faturamento Total (Ano 1):',
                    style: alnText(13.5, weight: FontWeight.w800),
                  ),
                ),
                Text(
                  _format(totalYearOne),
                  style: alnText(20,
                      weight: FontWeight.w900, color: Colors.white),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricRow(String label, String value,
      {bool isBold = false, Color? highlightColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: alnText(
                12.5,
                color: isBold ? Colors.white : kAlnTextSec,
                weight: isBold ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          Text(
            value,
            style: alnText(
              13.5,
              weight: isBold ? FontWeight.w900 : FontWeight.w600,
              color: highlightColor ?? Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
