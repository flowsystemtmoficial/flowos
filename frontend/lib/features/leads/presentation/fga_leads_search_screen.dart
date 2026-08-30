import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import '../data/leads_constants.dart';
import 'leads_import_results.dart';
import 'leads_search_panel.dart';

class FgaLeadsSearchScreen extends ConsumerStatefulWidget {
  const FgaLeadsSearchScreen({super.key});

  @override
  ConsumerState<FgaLeadsSearchScreen> createState() => _FgaLeadsSearchScreenState();
}

class _FgaLeadsSearchScreenState extends ConsumerState<FgaLeadsSearchScreen> {
  final _nicheController = TextEditingController();
  final _cityController = TextEditingController();

  String _selectedProductId = 'barberflow';
  List<Map<String, dynamic>> _searchResults = [];
  Set<int> _selectedIndexes = {};

  bool _isSearching = false;
  bool _isImporting = false;

  List<Map<String, dynamic>> get _products {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    return LeadsConstants.allProducts
        .where((p) => permissions.hasFullAdmin || permissions.allowedProductIds.contains(p['id']))
        .toList()
        .cast<Map<String, dynamic>>();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final products = _products;
      if (products.isNotEmpty) {
        setState(() => _selectedProductId = products.first['id'] as String);
      }
    });
  }

  @override
  void dispose() {
    _nicheController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _searchPlaces() async {
    final niche = _nicheController.text.trim();
    final city = _cityController.text.trim();
    if (niche.isEmpty || city.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o nicho e a cidade.')),
      );
      return;
    }

    setState(() {
      _isSearching = true;
      _searchResults = [];
      _selectedIndexes = {};
    });

    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_leads:searchPlaces', {
        'niche': niche,
        'city': city,
        'productId': _selectedProductId,
      });
      final list = (result as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
      final selected = <int>{};
      for (var i = 0; i < list.length; i++) {
        if (list[i]['alreadyImported'] != true) selected.add(i);
      }
      if (mounted) {
        setState(() {
          _searchResults = list;
          _selectedIndexes = selected;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro na busca: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  Future<void> _importSelected() async {
    if (_selectedIndexes.isEmpty) return;
    setState(() => _isImporting = true);
    try {
      final toImport = _selectedIndexes.map((i) => _searchResults[i]).toList();
      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation('gt_leads:importBatch', {'leads': toImport});
      final imported = result?['imported'] ?? 0;
      final skipped = result?['skipped'] ?? 0;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Importados: $imported | Ignorados: $skipped')),
        );
        context.pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao importar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _toggleSelect(int index) {
    setState(() {
      if (_selectedIndexes.contains(index)) {
        _selectedIndexes.remove(index);
      } else {
        _selectedIndexes.add(index);
      }
    });
  }

  void _toggleSelectAll() {
    final importable = <int>[];
    for (var i = 0; i < _searchResults.length; i++) {
      if (_searchResults[i]['alreadyImported'] != true) importable.add(i);
    }
    setState(() {
      if (importable.every(_selectedIndexes.contains)) {
        _selectedIndexes.removeAll(importable);
      } else {
        _selectedIndexes.addAll(importable);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Buscar no Maps',
        icon: Icons.travel_explore,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LeadsSearchPanel(
              nicheController: _nicheController,
              cityController: _cityController,
              selectedProductId: _selectedProductId,
              products: _products,
              isSearching: _isSearching,
              onProductChanged: (v) => setState(() => _selectedProductId = v),
              onSearch: _searchPlaces,
            ),
            const SizedBox(height: 24),
            LeadsImportResults(
              results: _searchResults,
              selectedIndexes: _selectedIndexes,
              isImporting: _isImporting,
              onToggle: _toggleSelect,
              onToggleAll: _toggleSelectAll,
              onImport: _importSelected,
            ),
          ],
        ),
      ),
    );
  }
}
