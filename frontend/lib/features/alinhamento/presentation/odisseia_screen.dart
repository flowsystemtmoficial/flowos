import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/bu_odisseia_io.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'infra_workspace_config.dart';
import 'odisseia_ano_card.dart';

/// Tela dedicada em tela cheia do Plano Odisseia dentro do pilar Alinhamento.
/// Com [escopo], mostra a Odisseia de uma BU ou de um produto dela (2027–2031).
class OdisseiaScreen extends StatelessWidget {
  final OdisseiaEscopo? escopo;

  /// Atalhos entre níveis (Empresa → Infra → Produto), acima do plano.
  final List<OdisseiaNivelLink> niveis;
  const OdisseiaScreen({super.key, this.escopo, this.niveis = const []});

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: AlnBottomNav(index: escopo == null ? AlnBottomNav.zona : AlnBottomNav.infraIa),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          escopo == null ? 'Plano Odisseia' : 'Odisseia · ${escopo!.titulo}',
          style: alnText(20, weight: FontWeight.w800, spacing: -0.4),
        ),
      ),
      body: niveis.isEmpty
          ? OdisseiaAnoCard(fullScreen: true, escopo: escopo)
          : Column(
              children: [
                OdisseiaNivelBar(links: niveis),
                Expanded(child: OdisseiaAnoCard(fullScreen: true, escopo: escopo)),
              ],
            ),
    );
  }
}

/// Um atalho para a Odisseia de outro nível. [sobe] = nível acima (mostra seta para trás).
class OdisseiaNivelLink {
  final String label;
  final String rota;
  final bool sobe;
  const OdisseiaNivelLink(this.label, this.rota, {this.sobe = false});
}

/// Rota da Odisseia da Empresa (Empresa → Infraestrutura → Produto).
const kEmpresaOdisseiaRota = '/alinhamento/operacao/empresa/odisseia';

/// Faixa de chips para subir/descer na hierarquia da Odisseia.
class OdisseiaNivelBar extends StatelessWidget {
  final List<OdisseiaNivelLink> links;
  const OdisseiaNivelBar({super.key, required this.links});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          for (final l in links)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                avatar: Icon(l.sobe ? Icons.arrow_back_rounded : Icons.subdirectory_arrow_right_rounded, size: 16),
                label: Text(l.label),
                onPressed: () => context.go(l.rota),
              ),
            ),
        ],
      ),
    );
  }
}

/// Odisseia da Empresa: o nível mais alto, com atalhos para a Odisseia de cada infra.
class EmpresaOdisseiaScreen extends StatelessWidget {
  const EmpresaOdisseiaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return OdisseiaScreen(
      escopo: OdisseiaEscopo.empresa,
      niveis: [
        for (final c in InfraWorkspaceConfig.generated) OdisseiaNivelLink('Odisseia ${c.label}', '${c.basePath}/odisseia'),
      ],
    );
  }
}

/// Odisseia de uma BU (`produto` vazio) ou de um produto dela, dentro do escopo da infra em exibição.
class InfraOdisseiaScreen extends StatelessWidget {
  final String produto;
  const InfraOdisseiaScreen({super.key, this.produto = ''});

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final nome = produto.isEmpty ? cfg.label : '${cfg.label} · ${cfg.productLabel(produto)}';
    final niveis = [
      const OdisseiaNivelLink('Empresa', kEmpresaOdisseiaRota, sobe: true),
      if (produto.isNotEmpty) OdisseiaNivelLink(cfg.label, '${cfg.basePath}/odisseia', sobe: true),
      if (produto.isEmpty)
        for (final p in cfg.odisseiaProducts) OdisseiaNivelLink('${cfg.label} ${p.$2}', '${cfg.basePath}/odisseia/${p.$1}'),
    ];
    return OdisseiaScreen(escopo: OdisseiaEscopo(key: cfg.key, produto: produto, titulo: nome), niveis: niveis);
  }
}
