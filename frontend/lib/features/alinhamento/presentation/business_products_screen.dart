import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../data/alinhamento_repository.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/regiao.dart';
import '../data/mentor_launch.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kProdRoxo = Color(0xFF8B5CF6);
const _kProdCiano = Color(0xFF06B6D4);
const _kProdMenta = Color(0xFF10B981);
const _kProdOuro = Color(0xFFF5C542);

const _kCategoriasProduto = [
  'Chatbot / Automação',
  'Agente IA',
  'SaaS / Software',
  'Consultoria / Serviço',
  'Infoproduto / Curso',
  'Outro',
];

/// Tela de Produtos dentro da seção Negócio (ex.: Chatbots, Agentes IA, SaaS, Serviços).
class BusinessProductsScreen extends ConsumerStatefulWidget {
  const BusinessProductsScreen({super.key});

  @override
  ConsumerState<BusinessProductsScreen> createState() => _BusinessProductsScreenState();
}

class _BusinessProductsScreenState extends ConsumerState<BusinessProductsScreen> {
  final _buscaCtrl = TextEditingController();
  String _filtroCategoria = 'Todos';

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  void _abrirDialog({BusinessProductItem? produto}) {
    final existentes = ref.read(businessProductsProvider).value?.produtos ?? const <BusinessProductItem>[];
    final extraCats = existentes.map((e) => e.categoria).where((c) => c.trim().isNotEmpty);
    showDialog<void>(
      context: context,
      builder: (_) => _DialogProduto(
        produto: produto,
        categoriasExtras: extraCats.toList(),
        onSaved: () => ref.invalidate(businessProductsProvider),
      ),
    );
  }

  Future<void> _excluir(BusinessProductItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Excluir produto', style: alnText(16, weight: FontWeight.w800)),
        content: Text('Deseja remover "${item.nome}" do seu catálogo de produtos?', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(alinhamentoRepositoryProvider).deleteBusinessProduct(item.id);
    ref.invalidate(businessProductsProvider);
  }

  Future<void> _copiarLink(String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Link copiado!'), duration: Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncDados = ref.watch(businessProductsProvider);

    return AlnScaffold(
      navIndex: AlnBottomNav.produtos,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kProdRoxo.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kProdRoxo.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.inventory_2_rounded, color: _kProdRoxo, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Produtos · Catálogo de Vendas',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _kProdRoxo, foregroundColor: Colors.white),
              onPressed: () => _abrirDialog(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo Produto', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: _kProdRoxo,
        onRefresh: () async => ref.invalidate(businessProductsProvider),
        child: asyncDados.when(
          loading: () => const Center(child: CircularProgressIndicator(color: _kProdRoxo)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProductsProvider)),
          data: (dados) {
            final q = _buscaCtrl.text.trim().toLowerCase();
            final filtrados = dados.produtos.where((p) {
              if (_filtroCategoria != 'Todos' && p.categoria != _filtroCategoria) return false;
              if (q.isNotEmpty) {
                final hit = p.nome.toLowerCase().contains(q) ||
                    p.categoria.toLowerCase().contains(q) ||
                    (p.publicoAlvo?.toLowerCase().contains(q) ?? false) ||
                    (p.entregaveis?.toLowerCase().contains(q) ?? false);
                if (!hit) return false;
              }
              return true;
            }).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                _buildKpis(dados),
                const SizedBox(height: 16),
                TextField(
                  controller: _buscaCtrl,
                  onChanged: (_) => setState(() {}),
                  style: alnText(13),
                  decoration: InputDecoration(
                    hintText: 'Buscar produto, chatbot, público-alvo ou entregável...',
                    hintStyle: alnText(13, color: kAlnTextSec),
                    prefixIcon: const Icon(Icons.search_rounded, color: kAlnTextSec),
                    filled: true,
                    fillColor: kAlnSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: kAlnBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: kAlnBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('Todos (${dados.produtos.length})'),
                      selected: _filtroCategoria == 'Todos',
                      selectedColor: _kProdRoxo.withValues(alpha: 0.25),
                      onSelected: (_) => setState(() => _filtroCategoria = 'Todos'),
                    ),
                    for (final cat in {..._kCategoriasProduto, ...dados.produtos.map((e) => e.categoria).where((c) => c.trim().isNotEmpty)})
                      ChoiceChip(
                        label: Text('$cat (${dados.produtos.where((p) => p.categoria == cat).length})'),
                        selected: _filtroCategoria == cat,
                        selectedColor: _kProdRoxo.withValues(alpha: 0.25),
                        onSelected: (_) => setState(() => _filtroCategoria = cat),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtrados.isEmpty)
                  _buildEmptyState()
                else
                  Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      for (final p in filtrados) _buildProdutoCard(p),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildKpis(BusinessProductsPayload d) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard('Produtos Ativos', '${d.ativos}', 'De ${d.total} cadastrados', _kProdRoxo, Icons.inventory_2_rounded),
        _kpiCard('Ticket Médio', brl(d.ticketMedio), 'Valor médio dos produtos ativos', _kProdMenta, Icons.payments_rounded),
        _kpiCard('Setup Médio', brl(d.setupMedio), 'Implantação média por cliente', _kProdCiano, Icons.build_circle_outlined),
      ],
    );
  }

  Widget _kpiCard(String label, String valor, String sub, Color cor, IconData icon) {
    return Container(
      width: 250,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 17),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: alnText(12, color: kAlnTextSec), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 8),
          Text(valor, style: alnText(20, weight: FontWeight.w900, color: cor)),
          const SizedBox(height: 3),
          Text(sub, style: alnText(11, color: kAlnTextSec.withValues(alpha: 0.8))),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        children: [
          const Icon(Icons.smart_toy_outlined, size: 40, color: _kProdRoxo),
          const SizedBox(height: 12),
          Text('Nenhum produto cadastrado', style: alnText(15, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Cadastre os produtos que você vende — chatbots, agentes de IA, SaaS, consultorias ou mentorias.',
            textAlign: TextAlign.center,
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _kProdRoxo, foregroundColor: Colors.white),
            onPressed: () => _abrirDialog(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Cadastrar Primeiro Produto', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _buildProdutoCard(BusinessProductItem p) {
    final receitaTotalRef = p.preco + p.setupFee;
    final margemPct = p.preco > 0
        ? (((p.preco - p.custoEntrega) / p.preco) * 100).clamp(0.0, 100.0)
        : 0.0;
    final modeloLabel = switch (p.modeloCobranca) {
      'unico' => 'Pagamento único',
      'hibrido' => 'Setup + Recorrência',
      _ => 'Mensalidade (Recorrente)',
    };

    return Container(
      width: 360,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: p.status == 'ativo' ? _kProdRoxo.withValues(alpha: 0.45) : kAlnBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.smart_toy_rounded, color: _kProdRoxo, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.nome,
                      style: alnText(15, weight: FontWeight.w800, color: p.status == 'ativo' ? Colors.white : kAlnTextSec),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(p.categoria, style: alnText(11, weight: FontWeight.w700, color: _kProdCiano)),
                  ],
                ),
              ),
              if (p.linkVendas != null && p.linkVendas!.isNotEmpty)
                IconButton(
                  tooltip: 'Copiar link de vendas',
                  icon: const Icon(Icons.link_rounded, size: 18, color: _kProdCiano),
                  onPressed: () => _copiarLink(p.linkVendas!),
                ),
              IconButton(
                tooltip: 'Gerar Prompt IA',
                icon: const Icon(Icons.auto_awesome_rounded, size: 18, color: _kProdOuro),
                onPressed: () => _abrirPromptIaDialog(p),
              ),
              IconButton(
                tooltip: 'Editar',
                icon: const Icon(Icons.edit_outlined, size: 18, color: kAlnTextSec),
                onPressed: () => _abrirDialog(produto: p),
              ),
              IconButton(
                tooltip: 'Excluir',
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                onPressed: () => _excluir(p),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.modeloCobranca == 'unico' ? 'Valor' : 'Valor / mês', style: alnText(10.5, color: kAlnTextSec)),
                    Text(brl(p.preco), style: alnText(16, weight: FontWeight.w900, color: _kProdMenta)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Setup / Implantação', style: alnText(10.5, color: kAlnTextSec)),
                    Text(
                      p.setupFee > 0 ? brl(p.setupFee) : 'Sem setup',
                      style: alnText(14, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _tag(modeloLabel, _kProdRoxo),
              if (receitaTotalRef > 0)
                _tag('Margem ${margemPct.toStringAsFixed(0)}%', _kProdOuro),
              _tag(
                switch (p.status) {
                  'ativo' => 'Ativo',
                  'ideia' => '💡 Ideia',
                  'validando' => '🧪 Validando',
                  'em_desenvolvimento' => '🛠️ Em Dev',
                  'rascunho' => 'Rascunho',
                  _ => 'Pausado',
                },
                switch (p.status) {
                  'ativo' => _kProdMenta,
                  'ideia' => _kProdCiano,
                  'validando' => _kProdOuro,
                  'em_desenvolvimento' => _kProdRoxo,
                  _ => Colors.grey,
                },
              ),
              if (p.marketName != null && p.marketName!.isNotEmpty)
                _tag('🌐 ${p.marketName}', _kProdCiano),
              if (p.nicheName != null && p.nicheName!.isNotEmpty)
                _tag('🎯 ${p.nicheName}', _kProdOuro),
              if (p.supplierName != null && p.supplierName!.isNotEmpty)
                _tag(
                  '🏭 ${p.supplierName}${p.supplierItems.isNotEmpty ? ' · ${p.supplierItems.length} itens' : ''}',
                  _kProdCiano,
                ),
            ],
          ),
          if (p.publicoAlvo != null && p.publicoAlvo!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Público-alvo: ${p.publicoAlvo}', style: alnText(11.5, color: const Color(0xFFCBD5E1))),
          ],
          if (p.entregaveis != null && p.entregaveis!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(p.entregaveis!, style: alnText(11.5, color: kAlnTextSec), maxLines: 3, overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
  }

  void _abrirPromptIaDialog(BusinessProductItem p) {
    showDialog<void>(
      context: context,
      builder: (_) => _DialogPromptIaProduto(produto: p),
    );
  }

  Widget _tag(String text, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Text(text, style: alnText(10.5, weight: FontWeight.w700, color: cor)),
    );
  }
}

class _DialogProduto extends ConsumerStatefulWidget {
  final BusinessProductItem? produto;
  final List<String> categoriasExtras;
  final VoidCallback onSaved;

  const _DialogProduto({
    this.produto,
    this.categoriasExtras = const [],
    required this.onSaved,
  });

  @override
  ConsumerState<_DialogProduto> createState() => _DialogProdutoState();
}

class _DialogProdutoState extends ConsumerState<_DialogProduto> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _precoCtrl;
  late final TextEditingController _setupCtrl;
  late final TextEditingController _custoCtrl;
  late final TextEditingController _publicoCtrl;
  late final TextEditingController _linkCtrl;
  late final TextEditingController _entregaveisCtrl;
  late List<String> _categorias;
  late String _categoria;
  late String _modelo;
  late String _status;
  String? _marketId;
  String? _marketName;
  String? _nicheId;
  String? _nicheName;
  String? _supplierId;
  String? _supplierName;
  late List<Map<String, dynamic>> _selectedSupplierItems;
  List<Map<String, dynamic>> _suppliers = [];
  bool _loadingSuppliers = true;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final p = widget.produto;
    _nomeCtrl = TextEditingController(text: p?.nome ?? '');
    _precoCtrl = TextEditingController(text: p != null ? p.preco.toStringAsFixed(2) : '');
    _setupCtrl = TextEditingController(text: p != null && p.setupFee > 0 ? p.setupFee.toStringAsFixed(2) : '');
    _custoCtrl = TextEditingController(text: p != null && p.custoEntrega > 0 ? p.custoEntrega.toStringAsFixed(2) : '');
    _publicoCtrl = TextEditingController(text: p?.publicoAlvo ?? '');
    _linkCtrl = TextEditingController(text: p?.linkVendas ?? '');
    _entregaveisCtrl = TextEditingController(text: p?.entregaveis ?? '');
    _categorias = {
      ..._kCategoriasProduto,
      ...widget.categoriasExtras,
      if (p != null && p.categoria.trim().isNotEmpty) p.categoria.trim(),
    }.toList();
    _categoria = (p != null && _categorias.contains(p.categoria)) ? p.categoria : _categorias.first;
    _modelo = p?.modeloCobranca ?? 'recorrente';
    _status = p?.status ?? 'ativo';
    _marketId = p?.marketId;
    _marketName = p?.marketName;
    _nicheId = p?.nicheId;
    _nicheName = p?.nicheName;
    _supplierId = p?.supplierId;
    _supplierName = p?.supplierName;
    _selectedSupplierItems = p?.supplierItems
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        [];
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    try {
      final res =
          await ref.read(convexClientProvider).query('fga_suppliers:list', {});
      final list = res is List
          ? res.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      if (mounted) {
        setState(() {
          _suppliers = list;
          _loadingSuppliers = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSuppliers = false);
    }
  }

  double _supNum(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('${v ?? ''}'.replaceAll(',', '.')) ?? 0.0;

  int _supQty(dynamic v) {
    final n = v is num ? v.toInt() : int.tryParse('${v ?? 1}') ?? 1;
    return n > 0 ? n : 1;
  }

  double _unitCostOf(Map<String, dynamic> item) {
    final p = _supNum(item['preco']);
    final q = _supQty(item['quantidade']);
    return p / q;
  }

  Future<void> _criarNovaCategoria() async {
    final ctrl = TextEditingController();
    final nova = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Nova categoria', style: alnText(15, weight: FontWeight.w800)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nome da categoria', hintText: 'Ex: Micro-SaaS, Plataforma...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kProdRoxo),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    if (nova == null || nova.isEmpty) return;
    setState(() {
      if (!_categorias.contains(nova)) _categorias.add(nova);
      _categoria = nova;
    });
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _precoCtrl.dispose();
    _setupCtrl.dispose();
    _custoCtrl.dispose();
    _publicoCtrl.dispose();
    _linkCtrl.dispose();
    _entregaveisCtrl.dispose();
    super.dispose();
  }

  double _parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).saveBusinessProduct({
        if (widget.produto != null) 'id': widget.produto!.id,
        'nome': _nomeCtrl.text.trim(),
        'categoria': _categoria,
        'modeloCobranca': _modelo,
        'preco': _parseNum(_precoCtrl.text),
        'setupFee': _parseNum(_setupCtrl.text),
        'custoEntrega': _parseNum(_custoCtrl.text),
        'publicoAlvo': _publicoCtrl.text.trim(),
        'linkVendas': _linkCtrl.text.trim(),
        'entregaveis': _entregaveisCtrl.text.trim(),
        'status': _status,
        'marketId': _marketId,
        'marketName': _marketName,
        'nicheId': _nicheId,
        'nicheName': _nicheName,
        'supplierId': _supplierId,
        'supplierName': _supplierName,
        'supplierItems': _selectedSupplierItems,
      });
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final marketsAsync = ref.watch(businessMarketsProvider);
    final markets = companyRows(marketsAsync.value?['markets']);
    final nichesList = <({String id, String name, String marketId, String marketName})>[];
    for (final m in markets) {
      final mid = '${m['id'] ?? ''}';
      final mname = '${m['name'] ?? ''}';
      if (_marketId != null && _marketId!.isNotEmpty && mid != _marketId) continue;
      final structured = MarketStructuredData.fromDetails(companyRow(m['details']));
      for (final n in structured.niches) {
        nichesList.add((id: n.id, name: n.name, marketId: mid, marketName: mname));
      }
    }

    return AlertDialog(
      backgroundColor: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _kProdRoxo, width: 1.2),
      ),
      title: Text(
        widget.produto == null ? 'Novo Produto' : 'Editar Produto',
        style: alnText(16, weight: FontWeight.w900),
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nomeCtrl,
                  decoration: const InputDecoration(labelText: 'Nome do Produto *', hintText: 'Ex: Chatbot IA para WhatsApp'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome do produto' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _categoria,
                        decoration: const InputDecoration(labelText: 'Categoria'),
                        items: [
                          for (final c in _categorias)
                            DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => setState(() => _categoria = v ?? _categorias.first),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Criar nova categoria',
                      onPressed: _criarNovaCategoria,
                      icon: const Icon(Icons.add_circle_outline_rounded, color: _kProdRoxo),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _modelo,
                        decoration: const InputDecoration(labelText: 'Modelo de Cobrança'),
                        items: const [
                          DropdownMenuItem(
                            value: 'recorrente',
                            child: Text('Recorrente (Mensal)', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'hibrido',
                            child: Text('Setup + Mensalidade', overflow: TextOverflow.ellipsis),
                          ),
                          DropdownMenuItem(
                            value: 'unico',
                            child: Text('Pagamento único', overflow: TextOverflow.ellipsis),
                          ),
                        ],
                        onChanged: (v) => setState(() => _modelo = v ?? 'recorrente'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _precoCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Preço (R\$)'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _setupCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Setup (R\$)'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _custoCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Custo (R\$)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: markets.any((m) => '${m['id']}' == _marketId) ? _marketId : '',
                        decoration: const InputDecoration(labelText: 'Mercado conectado'),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('Nenhum mercado', overflow: TextOverflow.ellipsis)),
                          for (final m in markets)
                            DropdownMenuItem(value: '${m['id']}', child: Text('${m['name']}', overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) {
                          setState(() {
                            if (v == null || v.isEmpty) {
                              _marketId = null;
                              _marketName = null;
                            } else {
                              final m = markets.firstWhere((e) => '${e['id']}' == v);
                              _marketId = v;
                              _marketName = '${m['name']}';
                              if (_nicheId != null) {
                                final structured = MarketStructuredData.fromDetails(companyRow(m['details']));
                                if (!structured.niches.any((n) => n.id == _nicheId)) {
                                  _nicheId = null;
                                  _nicheName = null;
                                }
                              }
                            }
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: nichesList.any((n) => n.id == _nicheId) ? _nicheId : '',
                        decoration: const InputDecoration(labelText: 'Nicho conectado (Público-alvo)'),
                        items: [
                          const DropdownMenuItem(value: '', child: Text('Nenhum / Personalizado', overflow: TextOverflow.ellipsis)),
                          for (final n in nichesList)
                            DropdownMenuItem(value: n.id, child: Text(n.name, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) {
                          setState(() {
                            if (v == null || v.isEmpty) {
                              _nicheId = null;
                              _nicheName = null;
                            } else {
                              final n = nichesList.firstWhere((e) => e.id == v);
                              _nicheId = n.id;
                              _nicheName = n.name;
                              _publicoCtrl.text = n.name;
                              if (_marketId == null || _marketId!.isEmpty) {
                                _marketId = n.marketId;
                                _marketName = n.marketName;
                              }
                            }
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildSupplierSelector(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _publicoCtrl,
                        decoration: const InputDecoration(labelText: 'Público-alvo (ICP)', hintText: 'Preenchido pelo nicho ou texto livre'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: const [
                          DropdownMenuItem(value: 'ativo', child: Text('Ativo', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'ideia', child: Text('💡 Ideia', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'validando', child: Text('🧪 Validando', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'em_desenvolvimento', child: Text('🛠️ Em Desenvolvimento', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'rascunho', child: Text('Rascunho', overflow: TextOverflow.ellipsis)),
                          DropdownMenuItem(value: 'pausado', child: Text('Pausado', overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => setState(() => _status = v ?? 'ativo'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _linkCtrl,
                  decoration: const InputDecoration(labelText: 'Link de Vendas / Demo (opcional)'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _entregaveisCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'O que está incluído / Entregáveis'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kProdRoxo, foregroundColor: Colors.white),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando...' : 'Salvar', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }

  Widget _buildSupplierSelector() {
    Map<String, dynamic>? selectedSup;
    for (final s in _suppliers) {
      final sid = '${s['_id'] ?? s['id'] ?? ''}';
      if (sid.isNotEmpty && sid == _supplierId) {
        selectedSup = s;
        break;
      }
    }
    final availableItems = (selectedSup?['itens'] is List)
        ? (selectedSup!['itens'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    final selectedIds = _selectedSupplierItems
        .map((e) => '${e['id'] ?? e['nome'] ?? ''}')
        .toSet();
    final totalUnitCost = _selectedSupplierItems.fold<double>(
      0.0,
      (sum, item) => sum + _unitCostOf(item),
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kProdCiano.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: selectedSup != null ? '${selectedSup['_id'] ?? selectedSup['id']}' : '',
            decoration: InputDecoration(
              labelText: _loadingSuppliers ? 'Carregando fornecedores...' : 'Fornecedor conectado',
              prefixIcon: const Icon(Icons.local_shipping_outlined, size: 18, color: _kProdCiano),
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('Nenhum fornecedor', overflow: TextOverflow.ellipsis)),
              for (final s in _suppliers)
                DropdownMenuItem(
                  value: '${s['_id'] ?? s['id'] ?? ''}',
                  child: Text('${s['nome'] ?? ''}', overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) {
              setState(() {
                if (v == null || v.isEmpty) {
                  _supplierId = null;
                  _supplierName = null;
                  _selectedSupplierItems = [];
                } else {
                  final s = _suppliers.firstWhere((e) => '${e['_id'] ?? e['id']}' == v);
                  _supplierId = v;
                  _supplierName = '${s['nome'] ?? ''}';
                  _selectedSupplierItems = [];
                }
              });
            },
          ),
          if (selectedSup != null) ...[
            const SizedBox(height: 10),
            if (availableItems.isEmpty)
              Text(
                'Este fornecedor ainda não tem itens cadastrados.',
                style: alnText(11.5, color: kAlnTextSec),
              )
            else ...[
              Text(
                'Itens do fornecedor (selecione para vincular)',
                style: alnText(11, weight: FontWeight.w700, color: _kProdCiano),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in availableItems)
                    Builder(builder: (_) {
                      final key = '${item['id'] ?? item['nome'] ?? ''}';
                      final sel = selectedIds.contains(key);
                      final unit = _unitCostOf(item);
                      final q = _supQty(item['quantidade']);
                      return FilterChip(
                        label: Text(
                          '${item['nome'] ?? ''} (${brl(unit)}${q > 1 ? '/un' : ''})',
                          overflow: TextOverflow.ellipsis,
                          style: alnText(11,
                              weight: sel ? FontWeight.w700 : FontWeight.w500,
                              color: sel ? Colors.white : kAlnTextSec),
                        ),
                        selected: sel,
                        selectedColor: _kProdCiano.withValues(alpha: 0.22),
                        checkmarkColor: _kProdCiano,
                        side: BorderSide(color: sel ? _kProdCiano : kAlnBorder),
                        onSelected: (on) {
                          setState(() {
                            if (on) {
                              _selectedSupplierItems.add(<String, dynamic>{
                                'id': key,
                                'nome': item['nome']?.toString() ?? '',
                                'preco': _supNum(item['preco']),
                                'quantidade': q,
                                'unitCost': unit,
                              });
                            } else {
                              _selectedSupplierItems
                                  .removeWhere((e) => '${e['id'] ?? e['nome'] ?? ''}' == key);
                            }
                          });
                        },
                      );
                    }),
                ],
              ),
              if (_selectedSupplierItems.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Custo unitário somado (${_selectedSupplierItems.length} itens): ${brl(totalUnitCost)}',
                        style: alnText(11.5, weight: FontWeight.w800, color: _kProdMenta),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _custoCtrl.text = totalUnitCost.toStringAsFixed(2);
                        });
                      },
                      icon: const Icon(Icons.calculate_rounded, size: 15, color: _kProdCiano),
                      label: Text('Aplicar ao Custo',
                          style: alnText(11, weight: FontWeight.w700, color: _kProdCiano)),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _DialogPromptIaProduto extends StatefulWidget {
  final BusinessProductItem produto;

  const _DialogPromptIaProduto({required this.produto});

  @override
  State<_DialogPromptIaProduto> createState() => _DialogPromptIaProdutoState();
}

class _DialogPromptIaProdutoState extends State<_DialogPromptIaProduto> {
  static const _modes = <String, ({String label, IconData icon})>{
    'tudo': (label: '360° Completo', icon: Icons.auto_awesome_rounded),
    'vender': (label: 'Vender & Scripts', icon: Icons.sell_outlined),
    'construir': (label: 'Construir & Operação', icon: Icons.build_outlined),
    'trafego': (label: 'Tráfego & Conteúdo', icon: Icons.campaign_outlined),
  };

  String _mode = 'tudo';
  late final TextEditingController _extraCtrl;
  late final TextEditingController _promptCtrl;

  @override
  void initState() {
    super.initState();
    _extraCtrl = TextEditingController();
    _promptCtrl = TextEditingController(text: _buildPrompt());
  }

  @override
  void dispose() {
    _extraCtrl.dispose();
    _promptCtrl.dispose();
    super.dispose();
  }

  String _buildPrompt() {
    final p = widget.produto;
    final modeloLabel = switch (p.modeloCobranca) {
      'recorrente' => 'Mensalidade (Recorrente)',
      'unico' => 'Pagamento Único',
      'hibrido' => 'Setup + Mensalidade',
      _ => p.modeloCobranca,
    };
    final margemPct = p.preco > 0
        ? (((p.preco - p.custoEntrega) / p.preco) * 100).clamp(0, 100).toStringAsFixed(0)
        : '0';

    final buf = StringBuffer()
      ..writeln('Você é meu Estrategista Sênior de Produto, Vendas e Operação.')
      ..writeln('Quero que você me ajude a executar tudo em relação ao produto abaixo com foco prático, direto e acionável.')
      ..writeln()
      ..writeln('=== FICHA COMPLETA DO PRODUTO ===')
      ..writeln('- Nome: ${p.nome}')
      ..writeln('- Categoria: ${p.categoria}')
      ..writeln('- Status atual: ${p.status}')
      ..writeln('- Modelo de Cobrança: $modeloLabel')
      ..writeln('- Preço principal: ${brl(p.preco)}')
      ..writeln('- Setup / Implantação: ${brl(p.setupFee)}')
      ..writeln('- Custo de Entrega: ${brl(p.custoEntrega)} (Margem bruta estimada: $margemPct%)');

    if (p.marketName != null && p.marketName!.trim().isNotEmpty) {
      buf.writeln('- Mercado conectado: ${p.marketName}');
    }
    if (p.nicheName != null && p.nicheName!.trim().isNotEmpty) {
      buf.writeln('- Nicho conectado: ${p.nicheName}');
    }
    if (p.publicoAlvo != null && p.publicoAlvo!.trim().isNotEmpty) {
      buf.writeln('- Público-alvo (ICP): ${p.publicoAlvo!.trim()}');
    }
    if (p.linkVendas != null && p.linkVendas!.trim().isNotEmpty) {
      buf.writeln('- Link de Vendas / Demo: ${p.linkVendas!.trim()}');
    }
    if (p.entregaveis != null && p.entregaveis!.trim().isNotEmpty) {
      buf.writeln('- Entregáveis / O que está incluído:\n  ${p.entregaveis!.trim()}');
    }

    if ((p.supplierName != null && p.supplierName!.trim().isNotEmpty) ||
        p.supplierItems.isNotEmpty) {
      buf.writeln();
      buf.writeln('=== FORNECEDOR E INSUMOS ===');
      if (p.supplierName != null && p.supplierName!.trim().isNotEmpty) {
        buf.writeln('- Fornecedor conectado: ${p.supplierName!.trim()}');
      }
      if (p.supplierItems.isNotEmpty) {
        for (final item in p.supplierItems) {
          final nome = (item['nome'] ?? item['name'] ?? '').toString().trim();
          if (nome.isEmpty) continue;
          final qty = (item['quantidade'] as num?)?.toDouble() ??
              double.tryParse('${item['quantidade'] ?? ''}') ??
              1.0;
          final precoTotal = (item['preco'] as num?)?.toDouble() ??
              double.tryParse('${item['preco'] ?? ''}') ??
              0.0;
          final unitCost = (item['unitCost'] as num?)?.toDouble() ??
              double.tryParse('${item['unitCost'] ?? ''}') ??
              (qty > 0 ? precoTotal / qty : precoTotal);
          final qtyLabel = qty > 1
              ? ' (lote ${qty == qty.roundToDouble() ? qty.toInt() : qty} un · ${brl(precoTotal)})'
              : '';
          buf.writeln('  • $nome — ${brl(unitCost)}/un$qtyLabel');
        }
      }
    }

    final extra = _extraCtrl.text.trim();
    if (extra.isNotEmpty) {
      buf.writeln();
      buf.writeln('=== OBJETIVO / CONTEXTO EXTRA ===');
      buf.writeln(extra);
    }

    buf.writeln();
    buf.writeln('=== O QUE QUERO QUE VOCÊ GERE AGORA ===');
    switch (_mode) {
      case 'vender':
        buf
          ..writeln('1. Posicionamento e Proposta de Valor irresistível (promessa central + prova + diferenciais).')
          ..writeln('2. Estrutura da oferta (ancoragem de preço, bônus, garantia e argumento de ROI para o cliente).')
          ..writeln('3. Scripts prontos para abordagem ativa (WhatsApp, Instagram DM e presencial) + follow-up.')
          ..writeln('4. Top 7 objeções prováveis desse ICP com respostas exatas de contorno e fechamento.');
      case 'construir':
        buf
          ..writeln('1. Escopo enxuto e checklist técnico/operacional para construir e entregar esse produto com velocidade.')
          ..writeln('2. Fluxo ponta a ponta do cliente (da compra ao onboarding, produção/fornecedor e entrega final).')
          ..writeln('3. Automações e templates reutilizáveis para escalar sem aumentar custo manual.')
          ..writeln('4. Análise de margem e pontos de otimização de custo com o fornecedor/operação.');
      case 'trafego':
        buf
          ..writeln('1. Ângulos de comunicação e ganchos (hooks) de alta retenção para esse público.')
          ..writeln('2. 5 roteiros curtos (Reels/TikTok/Shorts) e 3 variações de criativos para tráfego pago.')
          ..writeln('3. Copy completa para página de vendas / mensagem de conversão.')
          ..writeln('4. Sugestão de funil simples de aquisição e métrica-chave para acompanhar.');
      default:
        buf
          ..writeln('1. Diagnóstico rápido do produto (preço, margem, posicionamento e gargalos).')
          ..writeln('2. Plano de construção/entrega enxuta (do MVP ao padrão profissional, usando os insumos/fornecedor).')
          ..writeln('3. Oferta irresistível + scripts práticos de vendas (WhatsApp/DM/presencial) + contorno de objeções.')
          ..writeln('4. Ideias de aquisição (conteúdo, prospecção e anúncios) + plano de ação para os próximos 7 dias.');
    }

    return buf.toString().trim();
  }

  void _refreshPrompt() {
    _promptCtrl.text = _buildPrompt();
  }

  Future<void> _copyPrompt() async {
    await copiarPrompt(context, _promptCtrl.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Prompt de "${widget.produto.nome}" copiado!', style: alnText(13)),
        backgroundColor: kAlnSurfaceAlt,
      ),
    );
  }

  Future<void> _openInJarvis() async {
    final prompt = _promptCtrl.text.trim();
    if (prompt.isEmpty) return;
    final marketId = widget.produto.marketId;
    final pergunta = await comRegiao(context, prompt);
    if (!mounted) return;
    Navigator.of(context).pop();
    await context.push<void>(
      '/alinhamento/mentor',
      extra: MentorLaunch(
        question: pergunta,
        marketId: (marketId != null && marketId.isNotEmpty) ? marketId : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: _kProdOuro.withValues(alpha: 0.35)),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _kProdOuro.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.auto_awesome_rounded, size: 18, color: _kProdOuro),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Prompt IA · ${widget.produto.nome}',
                  style: alnText(16, weight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Prompt pronto com dados comerciais, ICP, entregáveis e fornecedor',
                  style: alnText(11.5, color: kAlnTextSec),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Foco do Prompt', style: alnText(12, weight: FontWeight.w700, color: kAlnTextSec)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _modes.entries.map((entry) {
                  final selected = _mode == entry.key;
                  return ChoiceChip(
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _mode = entry.key;
                        _refreshPrompt();
                      });
                    },
                    avatar: Icon(
                      entry.value.icon,
                      size: 15,
                      color: selected ? _kProdOuro : kAlnTextSec,
                    ),
                    label: Text(
                      entry.value.label,
                      style: alnText(
                        12,
                        weight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? _kProdOuro : kAlnTextSec,
                      ),
                    ),
                    backgroundColor: kAlnSurfaceAlt,
                    selectedColor: _kProdOuro.withValues(alpha: 0.16),
                    side: BorderSide(
                      color: selected ? _kProdOuro : Colors.white.withValues(alpha: 0.08),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _extraCtrl,
                style: alnText(13),
                decoration: InputDecoration(
                  labelText: 'Contexto ou meta extra (opcional)',
                  hintText: 'Ex: Quero vender 20 unidades este mês para restaurantes locais',
                  labelStyle: alnText(12, color: kAlnTextSec),
                  hintStyle: alnText(12, color: kAlnTextSec.withValues(alpha: 0.65)),
                  filled: true,
                  fillColor: kAlnSurfaceAlt,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (_) => _refreshPrompt(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Prompt Gerado (editável)',
                      style: alnText(12, weight: FontWeight.w700, color: kAlnTextSec),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _refreshPrompt,
                    icon: const Icon(Icons.refresh_rounded, size: 15, color: _kProdCiano),
                    label: Text(
                      'Regenerar',
                      style: alnText(11.5, weight: FontWeight.w700, color: _kProdCiano),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _promptCtrl,
                maxLines: 14,
                minLines: 10,
                style: alnText(12.5).copyWith(height: 1.45),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: kAlnBackground,
                  contentPadding: const EdgeInsets.all(14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: _kProdOuro.withValues(alpha: 0.6)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Fechar', style: alnText(13, color: kAlnTextSec)),
            ),
            OutlinedButton.icon(
              onPressed: _copyPrompt,
              style: OutlinedButton.styleFrom(
                foregroundColor: _kProdCiano,
                side: BorderSide(color: _kProdCiano.withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: Text('Copiar Prompt', style: alnText(13, weight: FontWeight.w700, color: _kProdCiano)),
            ),
            ElevatedButton.icon(
              onPressed: _openInJarvis,
              style: ElevatedButton.styleFrom(
                backgroundColor: _kProdRoxo,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.smart_toy_outlined, size: 16),
              label: Text('Abrir no Jarvis', style: alnText(13, weight: FontWeight.w700)),
            ),
          ],
        ),
      ],
    );
  }
}
