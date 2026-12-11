import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_header.dart';
import 'grill_theme.dart';
import 'widgets/grill_menu_items_panel.dart';
import 'widgets/grill_page_scaffold.dart';

class GrillMenuScreen extends StatelessWidget {
  const GrillMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GrillPageScaffold(
      appBar: FlowHeader(
        title: 'Gerenciar Cardápio',
        icon: Icons.restaurant_menu,
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => grillPopOrHome(context),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.category_outlined, color: Colors.white),
            tooltip: 'Categorias',
            onPressed: () => context.push('/grillflow/cardapio/categorias'),
          ),
          IconButton(
            icon: const Icon(Icons.menu_book_outlined, color: Colors.white),
            tooltip: 'Biblioteca de itens',
            onPressed: () => context.push('/grillflow/cardapio/biblioteca'),
          ),
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            tooltip: 'Novo item',
            onPressed: () => context.push('/grillflow/novo-item'),
          ),
        ],
      ),
      body: const SafeArea(
        child: GrillMenuItemsPanel(),
      ),
    );
  }
}
