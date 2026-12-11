import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/grill_item_library.dart';
import 'grill_theme.dart';
import 'widgets/grill_page_scaffold.dart';
import 'widgets/grill_product_image.dart';

class GrillItemLibraryScreen extends ConsumerStatefulWidget {
  const GrillItemLibraryScreen({super.key});

  @override
  ConsumerState<GrillItemLibraryScreen> createState() => _GrillItemLibraryScreenState();
}

class _GrillItemLibraryScreenState extends ConsumerState<GrillItemLibraryScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'Todos';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<GrillLibraryItem> get _filteredItems {
    final query = _searchController.text.trim().toLowerCase();
    return kGrillItemLibrary.where((item) {
      final matchesCategory = _selectedCategory == 'Todos' || item.categoria == _selectedCategory;
      final matchesQuery = query.isEmpty ||
          item.nome.toLowerCase().contains(query) ||
          item.categoria.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final primary = ref.watch(appConfigProvider).primaryColor;
    final items = _filteredItems;
    final crossAxisCount = MediaQuery.sizeOf(context).width >= 900
        ? 4
        : MediaQuery.sizeOf(context).width >= 600
            ? 3
            : 2;

    return GrillPageScaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: FlowAppBarTitle(
          title: 'Biblioteca de Itens',
          icon: Icons.menu_book_rounded,
          gradientColors: [primary, grillSecondary(context)],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: GoogleFonts.inter(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Buscar produto ou categoria...',
                  hintStyle: GoogleFonts.inter(color: Colors.white38),
                  prefixIcon: Icon(Icons.search, color: Colors.white.withValues(alpha: 0.5)),
                  filled: true,
                  fillColor: const Color(0xFF16161C),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: primary.withValues(alpha: 0.25)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: primary.withValues(alpha: 0.6)),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: kGrillLibraryCategories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = kGrillLibraryCategories[index];
                  final selected = cat == _selectedCategory;
                  return FilterChip(
                    label: Text(cat),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                    selectedColor: primary.withValues(alpha: 0.25),
                    checkmarkColor: primary,
                    labelStyle: GoogleFonts.inter(
                      color: selected ? Colors.white : Colors.white60,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                      fontSize: 12,
                    ),
                    side: BorderSide(color: selected ? primary.withValues(alpha: 0.5) : Colors.white24),
                    backgroundColor: const Color(0xFF16161C),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${items.length} itens prontos para adicionar',
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  childAspectRatio: 0.72,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) => _LibraryCard(
                  item: items[index],
                  primary: primary,
                  onTap: () => context.push('/grillflow/cardapio/biblioteca/${items[index].id}'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  final GrillLibraryItem item;
  final Color primary;
  final VoidCallback onTap;

  const _LibraryCard({
    required this.item,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            color: const Color(0xFF16161C),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: primary.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                  child: GrillProductImage(imageUrl: item.imageUrl),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.nome,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.categoria,
                      style: GoogleFonts.inter(color: primary, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
