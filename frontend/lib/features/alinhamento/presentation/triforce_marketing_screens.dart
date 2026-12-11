import 'package:flutter/material.dart';

import '../../marketing/presentation/fga_marketing_images_screen.dart';
import '../../marketing/presentation/fga_marketing_links_screen.dart';
import 'aln_page_widgets.dart';

/// Wrapper do Triforce Marketing para a tela de Imagens de Marketing.
class TriforceMarketingImagesScreen extends StatelessWidget {
  const TriforceMarketingImagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AlnScaffold(
      navIndex: AlnBottomNav.marketing,
      body: FgaMarketingImagesScreen(embeddedInTriforce: true),
    );
  }
}

/// Wrapper do Triforce Marketing para a tela de Links.
class TriforceMarketingLinksScreen extends StatelessWidget {
  const TriforceMarketingLinksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AlnScaffold(
      navIndex: AlnBottomNav.marketing,
      body: FgaMarketingLinksScreen(embeddedInTriforce: true),
    );
  }
}

