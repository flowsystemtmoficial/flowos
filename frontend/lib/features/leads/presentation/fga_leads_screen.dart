import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import '../data/leads_constants.dart';
import 'lead_detail_sheet.dart';
import 'leads_list_view.dart';

class FgaLeadsScreen extends ConsumerStatefulWidget {
  /// Abre já filtrada por produto (ex.: 'imobgrowth').
  final String? initialProductId;

  /// Sem Scaffold/AppBar próprios, para ficar dentro de outra tela.
  final bool embedded;

  /// Rota do botão de busca no Google Maps.
  final String searchRoute;

  const FgaLeadsScreen({
    super.key,
    this.initialProductId,
    this.embedded = false,
    this.searchRoute = '/admin/leads/search',
  });

  @override
  ConsumerState<FgaLeadsScreen> createState() => _FgaLeadsScreenState();
}

class _FgaLeadsScreenState extends ConsumerState<FgaLeadsScreen> {
  final _searchController = TextEditingController();

  String? _filterStatus;
  String? _filterProductId;

  List<Map<String, dynamic>> _leads = [];
  Map<String, dynamic> _metrics = {};

  bool _isLoadingLeads = true;
  bool _isPickingRandom = false;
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
    _filterProductId = widget.initialProductId;
    _fetchLeads();
    _fetchMetrics();
  }

  @override
  void dispose() {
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
      final result = await convex.query('gt_leads:metrics', {
        if (_filterProductId != null) 'productId': _filterProductId,
      });
      if (mounted && result != null) {
        setState(() => _metrics = Map<String, dynamic>.from(result as Map));
      }
    } catch (_) {}
  }

  Future<void> _openSearch() async {
    final imported = await context.push<bool>(widget.searchRoute);
    if (imported == true && mounted) {
      await _fetchLeads();
      await _fetchMetrics();
    }
  }

  Future<void> _pickRandomLead() async {
    setState(() => _isPickingRandom = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_leads:random', {
        if (_filterProductId != null) 'productId': _filterProductId,
      });
      if (!mounted || result == null) return;
      final lead = Map<String, dynamic>.from(result as Map);
      await _openLeadDetail(lead);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isPickingRandom = false);
    }
  }

  Widget _buildRandomLeadButton() {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _isPickingRandom ? null : _pickRandomLead,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                theme.primaryColor.withOpacity(0.25),
                const Color(0xFF10B981).withOpacity(0.2),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.primaryColor.withOpacity(0.5)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.primaryColor.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: _isPickingRandom
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.primaryColor,
                        ),
                      )
                    : Icon(Icons.casino_outlined, color: theme.primaryColor, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isPickingRandom ? 'Sorteando...' : 'Sortear lead',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Escolhe aleatoriamente um lead do banco para você abordar agora.',
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, color: theme.primaryColor.withOpacity(0.7), size: 16),
            ],
          ),
        ),
      ),
    );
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
      onConvert: lead['productId'] == 'imobgrowth' ? () => _convertLead(lead) : null,
    );
  }

  /// ImobGrowth: cria o cliente (com teste grátis) a partir do lead e marca o lead como cliente.
  Future<void> _convertLead(Map<String, dynamic> lead) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final convex = ref.read(convexClientProvider);
      final r = await convex.mutation('imob:adminConvertLead', {'leadId': lead['_id']});
      final slug = r is Map ? '${r['slug'] ?? ''}' : '';
      final again = r is Map && r['alreadyConverted'] == true;
      messenger.showSnackBar(SnackBar(
        content: Text(again ? 'Este lead já era cliente ($slug).' : 'Cliente criado ($slug) com teste grátis.'),
      ));
      await _fetchLeads();
      await _fetchMetrics();
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('$e'.replaceFirst('Exception: ', '')),
        backgroundColor: const Color(0xFFB91C1C),
      ));
    }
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
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final (label, count, color) = cards[i];
          return Container(
            width: 120,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF0e0f14).withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 10),
                ),
                const SizedBox(height: 2),
                Text(
                  count.toString(),
                  style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.bold, height: 1.1),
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
    final content = SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildMetricsRow(),
          const SizedBox(height: 16),
          _buildRandomLeadButton(),
          const SizedBox(height: 16),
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
    );
    if (widget.embedded) return Material(color: Colors.transparent, child: content);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Leads',
        icon: Icons.person_search,
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.white),
            tooltip: 'Buscar no Google Maps',
            onPressed: _openSearch,
          ),
        ],
      ),
      body: content,
    );
  }
}
