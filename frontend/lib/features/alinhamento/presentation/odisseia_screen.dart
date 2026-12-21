import 'package:flutter/material.dart';

import '../data/bu_odisseia_io.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'infra_workspace_config.dart';
import 'odisseia_ano_card.dart';

/// Tela dedicada em tela cheia do Plano Odisseia dentro do pilar Alinhamento.
/// Com [escopo], mostra a Odisseia de uma BU ou de um produto dela (2027–2031).
class OdisseiaScreen extends StatelessWidget {
  final OdisseiaEscopo? escopo;
  const OdisseiaScreen({super.key, this.escopo});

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
      body: OdisseiaAnoCard(fullScreen: true, escopo: escopo),
    );
  }
}

/// Odisseia da Empresa: o nível mais alto da hierarquia.
class EmpresaOdisseiaScreen extends StatelessWidget {
  const EmpresaOdisseiaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const OdisseiaScreen(escopo: OdisseiaEscopo.empresa);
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
    return OdisseiaScreen(escopo: OdisseiaEscopo(key: cfg.key, produto: produto, titulo: nome));
  }
}
