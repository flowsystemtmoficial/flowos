import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import '../data/leads_constants.dart';
import 'lead_detail_sheet.dart';
import 'leads_import_results.dart';
import 'leads_list_view.dart';
import 'leads_search_panel.dart';

class FgaLeadsScreen extends ConsumerStatefulWidget {
  const FgaLeadsScreen({super.key});

  @override
  ConsumerState<FgaLeadsScreen> createState() => _FgaLeadsScreenState();
}

class _FgaLeadsScreenState extends ConsumerState<FgaLeadsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final _nicheController = TextEditingController();
  final _cityController = TextEditingController();
  final _searchController = TextEditingController();

  String _selectedProductId = 'barberflow';
  String? _filterStatus;
  String? _filterProductId;
  String? _filterCity;

  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _searchResults = [];
  Set<int> _selectedIndexes = {};
  Map<String, dynamic> _metrics = {};

  bool _isLoadingLeads = true;
  bool _isSearching = false;
  bool _isImporting = false;
  String? _errorMsg;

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
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final products = _products;
      if (products.isNotEmpty) {
        setState(() => _selectedProductId = products.first['id'] as String);
      }
      _fetchLeads();
      _fetchMetrics();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nicheController.dispose();
    _cityController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchLeads() async {
    setState(() {
      _isLoadingLeads = true;
      _errorMsg = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_leads:list', {
        if (_filterStatus != null) 'status': _filterStatus,
        if (_filterProductId != null) 'productId': _filterProductId,
        if (_filterCity != null && _filterCity!.isNotEmpty) 'city': _filterCity,
        if (_searchController.text.trim().isNotEmpty) 'search': _searchController.text.trim(),
      });
      if (mounted) {
        setState(() {
          _leads = (result as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
          _isLoadingLeads = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString();
          _isLoadingLeads = false;
        });
      }
    }
  }

  Future<void> _fetchMetrics() async {
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_leads:metrics', {});
      if (mounted && result != null) {
        setState(() => _metrics = Map<String, dynamic>.from(result as Map));
      }
    } catch (_) {}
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
        setState(() {
          _searchResults = [];
          _selectedIndexes = {};
        });
        _tabController.animateTo(1);
        await _fetchLeads();
        await _fetchMetrics();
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

  Future<void> _openLeadDetail(Map<String, dynamic> lead) async {
    await LeadDetailSheet.show(
      context,
      lead: lead,
      onSave: (updates) async {
        final convex = ref.read(convexClientProvider);
        await convex.mutation('gt_leads:update', {'id': lead['_id'], ...updates});
        await _fetchLeads();
        await _fetchMetrics();
      },
      onDelete: () async {
        final convex = ref.read(convexClientProvider);
        await convex.mutation('gt_leads:remove', {'id': lead['_id']});
        await _fetchLeads();
        await _fetchMetrics();
      },
    );
  }

  Widget _buildMetricsRow() {
    if (_metrics.isEmpty) return const SizedBox.shrink();

    final cards = [
      ('Total', _metrics['total'] ?? 0, Colors.white),
      ('Novos', _metrics['novo'] ?? 0, LeadsConstants.statusColors['novo']!),
      ('Contatados', _metrics['contatado'] ?? 0, LeadsConstants.statusColors['contatado']!),
      ('Clientes', _metrics['cliente'] ?? 0, LeadsConstants.statusColors['cliente']!),
    ];

    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final (label, count, color) = cards[i];
          return Container(
            width: 120,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0e0f14).withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                Text(
                  count.toString(),
                  style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilters() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        SizedBox(
          width: 160,
          child: DropdownButtonFormField<String?>(
            value: _filterStatus,
            isExpanded: true,
            hint: const Text('Status', style: TextStyle(color: Colors.white54, fontSize: 13)),
            dropdownColor: const Color(0xFF1F2833),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: _filterDecoration(),
            items: [
              const DropdownMenuItem(value: null, child: Text('Todos status')),
              ...LeadsConstants.leadStatuses.map(
                (s) => DropdownMenuItem(value: s, child: Text(LeadsConstants.statusLabels[s] ?? s)),
              ),
            ],
            onChanged: (v) {
              setState(() => _filterStatus = v);
              _fetchLeads();
            },
          ),
        ),
        SizedBox(
          width: 160,
          child: DropdownButtonFormField<String?>(
            value: _filterProductId,
            isExpanded: true,
            hint: const Text('Produto', style: TextStyle(color: Colors.white54, fontSize: 13)),
            dropdownColor: const Color(0xFF1F2833),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: _filterDecoration(),
            items: [
              const DropdownMenuItem(value: null, child: Text('Todos produtos')),
              ..._products.map(
                (p) => DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String)),
              ),
            ],
            onChanged: (v) {
              setState(() => _filterProductId = v);
              _fetchLeads();
            },
          ),
        ),
        SizedBox(
          width: 180,
          child: TextField(
            controller: _searchController,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: _filterDecoration(hint: 'Buscar nome, endereço...'),
            onSubmitted: (_) => _fetchLeads(),
          ),
        ),
        IconButton(
          onPressed: _fetchLeads,
          icon: const Icon(Icons.refresh, color: Colors.white54),
          tooltip: 'Atualizar',
        ),
      ],
    );
  }

  InputDecoration _filterDecoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.white24),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.4)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Leads',
        icon: Icons.person_search,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _buildMetricsRow(),
          ),
          TabBar(
            controller: _tabController,
            labelColor: Theme.of(context).primaryColor,
            unselectedLabelColor: Colors.white54,
            indicatorColor: Theme.of(context).primaryColor,
            tabs: const [
              Tab(text: 'Buscar'),
              Tab(text: 'Meus Leads'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                SingleChildScrollView(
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
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildFilters(),
                      const SizedBox(height: 16),
                      LeadsListView(
                        leads: _leads,
                        isLoading: _isLoadingLeads,
                        errorMsg: _errorMsg,
                        onTapLead: _openLeadDetail,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
