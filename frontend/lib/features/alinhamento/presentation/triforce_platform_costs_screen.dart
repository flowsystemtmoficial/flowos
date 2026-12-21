import 'package:flutter/material.dart';
import 'infra_workspace_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

/// Categorias de custo de plataforma (também usadas pelo Tri).
const kCustoCategorias = [
  'Infra / VPS',
  'IA / APIs',
  'Domínio / SSL',
  'Mensageria / WhatsApp',
  'Lojas / Taxas',
  'Marketing',
  'Outros',
];

/// SaaS que podem dividir um custo (slug, nome).
const kCustoSaasOpcoes = [
  ('fitflow', 'FitFlow'),
  ('sentinela', 'Sentinela GPS'),
  ('agenda', 'Agenda OS'),
  ('grillflow', 'GrillFlow'),
  ('autoflow', 'AutoFlow'),
  ('conectaplay', 'ConectaPlay'),
  ('triforce', 'Triforce'),
  ('corretorlink', 'CorretorLink'),
  ('imobgrowth', 'ImobGrowth'),
  ('growth-restaurante', 'Growth Restaurante'),
  ('fightgrowth', 'FightGrowth'),
  ('bioflow', 'BioFlow'),
];

/// Incrementado quando o Tri cadastra um custo: a tela de custos aberta recarrega.
final platformCostsReloadProvider = StateProvider<int>((_) => 0);

class TriforcePlatformCostsScreen extends ConsumerStatefulWidget {
  final String platformSlug;
  final String platformTitle;

  /// Aba aberta ao entrar: 0 Custos SaaS, 1 Investimentos & Compras, 2 Estoque de Insumos.
  final int abaInicial;

  /// Rotas das 3 abas. Com elas, tocar numa aba navega (o menu lateral acompanha).
  final List<String>? abaRotas;

  /// Bloco extra na aba de custos: o custo por cliente do nicho (só nas infras).
  final Widget? custoPorCliente;

  const TriforcePlatformCostsScreen({
    super.key,
    required this.platformSlug,
    required this.platformTitle,
    this.abaInicial = 0,
    this.abaRotas,
    this.custoPorCliente,
  });

  @override
  ConsumerState<TriforcePlatformCostsScreen> createState() =>
      _TriforcePlatformCostsScreenState();
}

class _TriforcePlatformCostsScreenState
    extends ConsumerState<TriforcePlatformCostsScreen> {
  static const _emerald = Color(0xFF10B981);
  static const _cyan = Color(0xFF00E5FF);
  static const _amber = Color(0xFFF59E0B);

  static const _categories = kCustoCategorias;

  static const _saasOptions = kCustoSaasOpcoes;

  List<String> _extractPlatforms(Map<String, dynamic> cost) {
    final raw = cost['platforms'];
    final list = <String>[];
    if (raw is List) {
      for (final item in raw) {
        final s = item?.toString().trim().toLowerCase() ?? '';
        if (s.isNotEmpty && !list.contains(s)) list.add(s);
      }
    }
    final single = cost['platform']?.toString().trim().toLowerCase() ?? '';
    if (single.isNotEmpty && !list.contains(single)) list.insert(0, single);
    if (list.isEmpty) list.add(widget.platformSlug.toLowerCase());
    return list;
  }

  String _saasLabel(String slug) {
    final infra = InfraWorkspaceConfig.byKey(slug);
    if (infra != null) return infraDisplayName(ref, infra);
    for (final (id, name) in _saasOptions) {
      if (id == slug) return name;
    }
    return slug;
  }

  bool _loading = true;
  String? _error;
  late int _tabIndex = widget.abaInicial.clamp(0, 2);
  List<Map<String, dynamic>> _costs = [];
  List<Map<String, dynamic>> _domains = [];
  List<Map<String, dynamic>> _invItems = [];
  List<Map<String, dynamic>> _investments = [];
  Map<String, dynamic> _invSummary = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TriforcePlatformCostsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.platformSlug != widget.platformSlug) {
      _load();
    }
  }

  double _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) {
      final clean =
          v.trim().replaceAll('R\$', '').replaceAll(' ', '').replaceAll(',', '.');
      return double.tryParse(clean) ?? 0.0;
    }
    return 0.0;
  }

  String _brl(num value) => 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final client = ref.read(convexClientProvider);
      final results = await Future.wait([
        client.query('platform_costs:list', {'platform': widget.platformSlug}),
        client.query('operacao:listDomains', {}).catchError((_) => <dynamic>[]),
        client
            .query('platform_inventory:overview', {'platform': widget.platformSlug})
            .catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final res = results[0];
      final domRes = results[1];
      final invOverview = results[2] is Map
          ? Map<String, dynamic>.from(results[2] as Map)
          : <String, dynamic>{};
      setState(() {
        _costs = (res as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _domains = (domRes as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _invItems = (invOverview['items'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _investments = (invOverview['investments'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _invSummary = invOverview['summary'] is Map
            ? Map<String, dynamic>.from(invOverview['summary'] as Map)
            : const {};
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _openCostModal({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final nomeCtrl = TextEditingController(text: existing?['nome']?.toString() ?? '');
    final val = _asDouble(existing?['valor']);
    final valorCtrl = TextEditingController(
      text: val > 0 ? val.toStringAsFixed(2).replaceAll('.', ',') : '',
    );
    final obsCtrl = TextEditingController(text: existing?['observacoes']?.toString() ?? '');
    String categoria = existing?['categoria']?.toString() ?? _categories.first;
    if (!_categories.contains(categoria)) categoria = 'Outros';
    String recorrencia = existing?['recorrencia']?.toString() ?? 'mensal';
    bool ativo = existing?['ativo'] != false;
    final selectedPlatforms = (existing != null
            ? _extractPlatforms(existing)
            : [widget.platformSlug.toLowerCase()])
        .toSet();
    String? selectedDomainId =
        (existing?['domain_id'] ?? existing?['domainId'])?.toString().trim();
    if (selectedDomainId != null && selectedDomainId.isEmpty) {
      selectedDomainId = null;
    }
    String? selectedDomainName =
        (existing?['domain_name'] ?? existing?['domainName'])?.toString().trim();
    if (selectedDomainName != null && selectedDomainName.isEmpty) {
      selectedDomainName = null;
    }
    bool autoFilledCost = false;
    bool saving = false;

    final domainItems = <DropdownMenuItem<String?>>[
      const DropdownMenuItem<String?>(
        value: null,
        child: Text('Nenhum domínio conectado'),
      ),
      for (final d in _domains)
        if ('${d['_id'] ?? d['id'] ?? ''}'.isNotEmpty)
          DropdownMenuItem<String?>(
            value: '${d['_id'] ?? d['id']}',
            child: Text(
              '${d['domain'] ?? '-'}${((d['annualCost'] as num?) ?? 0) > 0 ? ' (${_brl((d['annualCost'] as num).toDouble())}/ano)' : ''}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
    ];
    if (selectedDomainId != null &&
        !domainItems.any((item) => item.value == selectedDomainId)) {
      domainItems.add(
        DropdownMenuItem<String?>(
          value: selectedDomainId,
          child: Text(selectedDomainName ?? selectedDomainId),
        ),
      );
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text(
            isEdit ? 'Editar Custo — ${widget.platformTitle}' : 'Novo Custo — ${widget.platformTitle}',
            style: alnText(16, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_domains.isNotEmpty || selectedDomainId != null) ...[
                    DropdownButtonFormField<String?>(
                      initialValue: selectedDomainId,
                      isExpanded: true,
                      dropdownColor: kAlnSurfaceAlt,
                      style: alnText(13),
                      decoration: const InputDecoration(
                        labelText: 'Conectar Domínio (opcional)',
                        prefixIcon: Icon(Icons.language_rounded, size: 18, color: _cyan),
                      ),
                      items: domainItems,
                      onChanged: (v) {
                        setModalState(() {
                          selectedDomainId = v;
                          if (v == null) {
                            selectedDomainName = null;
                            return;
                          }
                          final match = _domains.cast<Map<String, dynamic>?>().firstWhere(
                                (d) => '${d?['_id'] ?? d?['id'] ?? ''}' == v,
                                orElse: () => null,
                              );
                          if (match != null) {
                            final dName = match['domain']?.toString() ?? '';
                            selectedDomainName = dName;
                            if (nomeCtrl.text.trim().isEmpty ||
                                nomeCtrl.text.trim().startsWith('Domínio ')) {
                              nomeCtrl.text = 'Domínio $dName';
                            }
                            categoria = 'Domínio / SSL';
                            recorrencia = 'anual';
                            final annual = (match['annualCost'] as num?)?.toDouble() ?? 0;
                            if (annual > 0 &&
                                (valorCtrl.text.trim().isEmpty || autoFilledCost)) {
                              valorCtrl.text =
                                  annual.toStringAsFixed(2).replaceAll('.', ',');
                              autoFilledCost = true;
                            }
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: nomeCtrl,
                    style: alnText(13),
                    decoration: const InputDecoration(
                      labelText: 'Descrição do custo *',
                      hintText: 'Ex: VPS Contabo, API Gemini, Domínio .com.br',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: valorCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          style: alnText(13),
                          decoration: const InputDecoration(
                            labelText: 'Valor (R\$) *',
                            hintText: '0,00',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('rec_$recorrencia'),
                          initialValue: recorrencia,
                          dropdownColor: kAlnSurfaceAlt,
                          style: alnText(13),
                          decoration: const InputDecoration(labelText: 'Recorrência'),
                          items: const [
                            DropdownMenuItem(value: 'mensal', child: Text('Mensal')),
                            DropdownMenuItem(value: 'anual', child: Text('Anual')),
                            DropdownMenuItem(value: 'unico', child: Text('Único / Setup')),
                          ],
                          onChanged: (v) =>
                              setModalState(() => recorrencia = v ?? 'mensal'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('cat_$categoria'),
                    initialValue: categoria,
                    dropdownColor: kAlnSurfaceAlt,
                    style: alnText(13),
                    decoration: const InputDecoration(labelText: 'Categoria'),
                    items: _categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) => setModalState(() => categoria = v ?? 'Outros'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: obsCtrl,
                    maxLines: 2,
                    style: alnText(13),
                    decoration: const InputDecoration(
                      labelText: 'Observações (opcional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'SaaS que dividem este custo (${selectedPlatforms.length})',
                      style: alnText(12, weight: FontWeight.w700, color: Colors.white70),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (slug, label) in _saasOptions)
                          FilterChip(
                            label: Text(label),
                            selected: selectedPlatforms.contains(slug),
                            selectedColor: _emerald.withValues(alpha: 0.25),
                            checkmarkColor: _emerald,
                            backgroundColor: kAlnSurfaceAlt,
                            labelStyle: alnText(
                              11.5,
                              weight: selectedPlatforms.contains(slug)
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selectedPlatforms.contains(slug)
                                  ? Colors.white
                                  : kAlnTextSec,
                            ),
                            side: BorderSide(
                              color: selectedPlatforms.contains(slug)
                                  ? _emerald
                                  : kAlnBorder,
                            ),
                            onSelected: (on) {
                              setModalState(() {
                                if (on) {
                                  selectedPlatforms.add(slug);
                                } else if (selectedPlatforms.length > 1) {
                                  selectedPlatforms.remove(slug);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                  if (selectedPlatforms.length > 1) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Rateio automático entre ${selectedPlatforms.length} SaaS (valor ÷ ${selectedPlatforms.length} para cada um).',
                        style: alnText(11, color: _cyan, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: ativo,
                    onChanged: (v) => setModalState(() => ativo = v),
                    title: Text('Custo ativo', style: alnText(13)),
                    activeThumbColor: _emerald,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _emerald),
              onPressed: saving
                  ? null
                  : () async {
                      final nome = nomeCtrl.text.trim();
                      if (nome.isEmpty) return;
                      setModalState(() => saving = true);
                      try {
                        final client = ref.read(convexClientProvider);
                        final listPlatforms = selectedPlatforms.toList();
                        final payload = {
                          'platform': listPlatforms.first,
                          'platforms': listPlatforms,
                          'nome': nome,
                          'categoria': categoria,
                          'valor': _asDouble(valorCtrl.text),
                          'recorrencia': recorrencia,
                          'ativo': ativo,
                          'observacoes': obsCtrl.text.trim(),
                          'domainId': selectedDomainId,
                          'domainName': selectedDomainName,
                        };
                        if (isEdit) {
                          await client.mutation('platform_costs:update', {
                            'costId': existing['_id'] ?? existing['id'],
                            ...payload,
                          });
                        } else {
                          await client.mutation('platform_costs:create', payload);
                        }
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Erro ao salvar: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              child: Text(
                saving ? 'Salvando...' : (isEdit ? 'Salvar' : 'Cadastrar'),
                style: alnText(12.5, weight: FontWeight.w800, color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _deleteCost(Map<String, dynamic> cost) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: kAlnSurface,
            title: const Text('Excluir custo?'),
            content: Text('Remover "${cost['nome']}"?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Excluir'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    await ref.read(convexClientProvider).mutation('platform_costs:delete', {
      'costId': cost['_id'] ?? cost['id'],
    });
    _load();
  }

  Future<void> _openExternalUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;
    final normalized =
        trimmed.startsWith('http://') || trimmed.startsWith('https://')
            ? trimmed
            : 'https://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  String _fmtQty(dynamic v) {
    final d = _asDouble(v);
    if (d == d.roundToDouble()) return d.toInt().toString();
    return d.toStringAsFixed(2).replaceAll('.', ',');
  }

  Future<void> _openPurchaseModal({String? preselectedItemId}) async {
    String tipo = 'compra';
    String? selectedItemId = preselectedItemId ??
        (_invItems.isNotEmpty
            ? '${_invItems.first['_id'] ?? _invItems.first['id'] ?? ''}'
            : '__new__');
    if (selectedItemId.isEmpty) selectedItemId = '__new__';

    final preItem = _invItems.cast<Map<String, dynamic>?>().firstWhere(
          (it) => '${it?['_id'] ?? it?['id'] ?? ''}' == selectedItemId,
          orElse: () => null,
        );

    final nomeCtrl = TextEditingController();
    final novoItemCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '10');
    final valorCtrl = TextEditingController();
    final fornCtrl = TextEditingController(
      text: preItem?['fornecedor']?.toString() ?? 'Mercado Livre',
    );
    final linkCtrl = TextEditingController(
      text: preItem?['link_recompra']?.toString() ?? '',
    );
    final minCtrl = TextEditingController(text: '3');
    final perKitCtrl = TextEditingController(text: '1');
    final obsCtrl = TextEditingController();
    bool essencial = true;
    bool saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final qty = _asDouble(qtyCtrl.text);
          final total = _asDouble(valorCtrl.text);
          final unit = qty > 0 ? total / qty : 0.0;
          final isNewItem = tipo == 'compra' && selectedItemId == '__new__';

          return AlertDialog(
            backgroundColor: kAlnSurface,
            title: Text(
              'Nova Compra / Investimento — ${widget.platformTitle}',
              style: alnText(16, weight: FontWeight.w800),
            ),
            content: SizedBox(
              width: 500,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: tipo,
                      dropdownColor: kAlnSurfaceAlt,
                      style: alnText(13),
                      decoration: const InputDecoration(labelText: 'Tipo de lançamento'),
                      items: const [
                        DropdownMenuItem(
                          value: 'compra',
                          child: Text('Compra de Insumo (soma no estoque)'),
                        ),
                        DropdownMenuItem(
                          value: 'investimento',
                          child: Text('Investimento Avulso (sem estoque)'),
                        ),
                      ],
                      onChanged: (v) => setModalState(() => tipo = v ?? 'compra'),
                    ),
                    if (tipo == 'compra') ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: selectedItemId,
                        isExpanded: true,
                        dropdownColor: kAlnSurfaceAlt,
                        style: alnText(13),
                        decoration: const InputDecoration(
                          labelText: 'Insumo no Estoque',
                          prefixIcon: Icon(Icons.inventory_2_rounded, size: 18, color: _cyan),
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: '__new__',
                            child: Text('+ Criar novo insumo automaticamente'),
                          ),
                          for (final it in _invItems)
                            DropdownMenuItem(
                              value: '${it['_id'] ?? it['id']}',
                              child: Text(
                                '${it['nome']} (Saldo: ${_fmtQty(it['quantidade_atual'])} ${it['unidade'] ?? 'un'})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          setModalState(() {
                            selectedItemId = v ?? '__new__';
                            final match = _invItems.cast<Map<String, dynamic>?>().firstWhere(
                                  (it) => '${it?['_id'] ?? it?['id'] ?? ''}' == selectedItemId,
                                  orElse: () => null,
                                );
                            if (match != null) {
                              if ((match['fornecedor']?.toString() ?? '').isNotEmpty) {
                                fornCtrl.text = match['fornecedor'].toString();
                              }
                              if ((match['link_recompra']?.toString() ?? '').isNotEmpty) {
                                linkCtrl.text = match['link_recompra'].toString();
                              }
                            }
                          });
                        },
                      ),
                    ],
                    if (isNewItem) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: novoItemCtrl,
                        style: alnText(13),
                        decoration: const InputDecoration(
                          labelText: 'Nome do insumo no estoque (opcional)',
                          hintText: 'Ex: Tag NFC 13,56MHz ou Display A6 Preto',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: nomeCtrl,
                      style: alnText(13),
                      decoration: const InputDecoration(
                        labelText: 'Descrição da compra / lote *',
                        hintText: 'Ex: Kit 10 Tag NFC 13,56MHz - Mercado Livre',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: qtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: alnText(13),
                            onChanged: (_) => setModalState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Qtd no pacote *',
                              hintText: '10',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: valorCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: alnText(13),
                            onChanged: (_) => setModalState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Valor total pago (R\$) *',
                              hintText: '19,00',
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (total > 0 && qty > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: _emerald.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _emerald.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          'Custo unitário calculado: ${_brl(unit)} / un',
                          style: alnText(12, weight: FontWeight.w700, color: _emerald),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: fornCtrl,
                            style: alnText(13),
                            decoration: const InputDecoration(
                              labelText: 'Fornecedor',
                              hintText: 'Mercado Livre',
                            ),
                          ),
                        ),
                        if (isNewItem) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: minCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: alnText(13),
                              decoration: const InputDecoration(
                                labelText: 'Estoque mínimo',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: perKitCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: alnText(13),
                              decoration: const InputDecoration(
                                labelText: 'Qtd p/ 1 kit',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: linkCtrl,
                      style: alnText(13),
                      decoration: const InputDecoration(
                        labelText: 'Link do anúncio / recompra (opcional)',
                        hintText: 'https://www.mercadolivre.com.br/...',
                        prefixIcon: Icon(Icons.link_rounded, size: 18, color: _cyan),
                      ),
                    ),
                    if (isNewItem) ...[
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: essencial,
                        activeThumbColor: _emerald,
                        onChanged: (v) => setModalState(() => essencial = v),
                        title: Text('Insumo essencial para montar o produto/kit',
                            style: alnText(12.5)),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: obsCtrl,
                      maxLines: 2,
                      style: alnText(13),
                      decoration: const InputDecoration(labelText: 'Observações (opcional)'),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _emerald),
                onPressed: saving
                    ? null
                    : () async {
                        final rawDesc = nomeCtrl.text.trim();
                        final rawItem = novoItemCtrl.text.trim();
                        final desc = rawDesc.isNotEmpty ? rawDesc : rawItem;
                        if (desc.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Informe a descrição da compra ou o nome do insumo.'),
                              backgroundColor: Colors.orangeAccent,
                            ),
                          );
                          return;
                        }
                        setModalState(() => saving = true);
                        try {
                          await ref.read(convexClientProvider).mutation(
                            'platform_inventory:registerPurchase',
                            {
                              'platform': widget.platformSlug,
                              'tipo': tipo,
                              'inventoryItemId':
                                  (tipo == 'compra' && selectedItemId != '__new__')
                                      ? selectedItemId
                                      : null,
                              'createNewItem': isNewItem,
                              'novoItemNome': novoItemCtrl.text.trim().isNotEmpty
                                  ? novoItemCtrl.text.trim()
                                  : desc,
                              'nome': desc,
                              'quantidade': _asDouble(qtyCtrl.text) <= 0
                                  ? 1
                                  : _asDouble(qtyCtrl.text),
                              'valorTotal': _asDouble(valorCtrl.text),
                              'fornecedor': fornCtrl.text.trim(),
                              'linkProduto': linkCtrl.text.trim(),
                              'estoqueMinimo': _asDouble(minCtrl.text),
                              'kitPorProduto': _asDouble(perKitCtrl.text),
                              'essencial': essencial,
                              'observacoes': obsCtrl.text.trim(),
                            },
                          );
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          setModalState(() => saving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Erro ao registrar: $e'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        }
                      },
                child: Text(
                  saving ? 'Salvando...' : 'Registrar',
                  style: alnText(12.5, weight: FontWeight.w800, color: Colors.black),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _openInventoryItemModal({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final nomeCtrl = TextEditingController(text: existing?['nome']?.toString() ?? '');
    final unCtrl = TextEditingController(text: existing?['unidade']?.toString() ?? 'un');
    final qtyCtrl = TextEditingController(
      text: existing != null ? _fmtQty(existing['quantidade_atual']) : '0',
    );
    final minCtrl = TextEditingController(
      text: existing != null ? _fmtQty(existing['estoque_minimo']) : '3',
    );
    final unitCostCtrl = TextEditingController(
      text: existing != null && _asDouble(existing['custo_unitario']) > 0
          ? _asDouble(existing['custo_unitario']).toStringAsFixed(2).replaceAll('.', ',')
          : '',
    );
    final perKitCtrl = TextEditingController(
      text: existing != null ? _fmtQty(existing['kit_por_produto']) : '1',
    );
    final fornCtrl = TextEditingController(
      text: existing?['fornecedor']?.toString() ?? 'Mercado Livre',
    );
    final linkCtrl = TextEditingController(
      text: existing?['link_recompra']?.toString() ?? '',
    );
    bool essencial = existing?['essencial'] != false;
    bool saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text(
            isEdit ? 'Editar Insumo' : 'Novo Insumo — ${widget.platformTitle}',
            style: alnText(16, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nomeCtrl,
                    style: alnText(13),
                    decoration: const InputDecoration(
                      labelText: 'Nome do material / insumo *',
                      hintText: 'Ex: Display de Mesa A6 Preto',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: alnText(13),
                          decoration: const InputDecoration(labelText: 'Saldo atual'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: minCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: alnText(13),
                          decoration: const InputDecoration(labelText: 'Estoque mínimo'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: unCtrl,
                          style: alnText(13),
                          decoration: const InputDecoration(labelText: 'Unidade'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: unitCostCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: alnText(13),
                          decoration: const InputDecoration(labelText: 'Custo unitário (R\$)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: perKitCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: alnText(13),
                          decoration: const InputDecoration(
                            labelText: 'Qtd usada por kit',
                            hintText: '1 (ou 0 se avulso)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: fornCtrl,
                    style: alnText(13),
                    decoration: const InputDecoration(labelText: 'Fornecedor padrão'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: linkCtrl,
                    style: alnText(13),
                    decoration: const InputDecoration(
                      labelText: 'Link de recompra (Mercado Livre, etc.)',
                      prefixIcon: Icon(Icons.link_rounded, size: 18, color: _cyan),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: essencial,
                    activeThumbColor: _emerald,
                    onChanged: (v) => setModalState(() => essencial = v),
                    title: Text('Insumo essencial do kit montado', style: alnText(13)),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _emerald),
              onPressed: saving
                  ? null
                  : () async {
                      final nome = nomeCtrl.text.trim();
                      if (nome.isEmpty) return;
                      setModalState(() => saving = true);
                      try {
                        await ref.read(convexClientProvider).mutation(
                          'platform_inventory:upsertItem',
                          {
                            if (isEdit) 'itemId': existing['_id'] ?? existing['id'],
                            'platform': widget.platformSlug,
                            'nome': nome,
                            'unidade': unCtrl.text.trim().isEmpty ? 'un' : unCtrl.text.trim(),
                            'quantidadeAtual': _asDouble(qtyCtrl.text),
                            'estoqueMinimo': _asDouble(minCtrl.text),
                            'custoUnitario': _asDouble(unitCostCtrl.text),
                            'kitPorProduto': _asDouble(perKitCtrl.text),
                            'fornecedor': fornCtrl.text.trim(),
                            'linkRecompra': linkCtrl.text.trim(),
                            'essencial': essencial,
                          },
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Erro ao salvar insumo: $e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              child: Text(
                saving ? 'Salvando...' : (isEdit ? 'Salvar' : 'Cadastrar'),
                style: alnText(12.5, weight: FontWeight.w800, color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _openConsumeStockModal({
    String defaultMode = 'kit',
    String? preselectedItemId,
  }) async {
    if (_invItems.isEmpty) return;
    String mode = defaultMode;
    String? selectedItemId = preselectedItemId ??
        '${_invItems.first['_id'] ?? _invItems.first['id']}';
    final qtyCtrl = TextEditingController(text: '1');
    final obsCtrl = TextEditingController();
    bool saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text(
            'Registrar Saída / Baixa de Estoque',
            style: alnText(16, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  dropdownColor: kAlnSurfaceAlt,
                  style: alnText(13),
                  decoration: const InputDecoration(labelText: 'Tipo de baixa'),
                  items: const [
                    DropdownMenuItem(
                      value: 'kit',
                      child: Text('Kit Montado (desconta todos insumos essenciais)'),
                    ),
                    DropdownMenuItem(
                      value: 'item',
                      child: Text('Insumo Avulso (apenas 1 item)'),
                    ),
                  ],
                  onChanged: (v) => setModalState(() => mode = v ?? 'kit'),
                ),
                if (mode == 'item') ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedItemId,
                    isExpanded: true,
                    dropdownColor: kAlnSurfaceAlt,
                    style: alnText(13),
                    decoration: const InputDecoration(labelText: 'Insumo'),
                    items: [
                      for (final it in _invItems)
                        DropdownMenuItem(
                          value: '${it['_id'] ?? it['id']}',
                          child: Text(
                            '${it['nome']} (Saldo: ${_fmtQty(it['quantidade_atual'])})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setModalState(() => selectedItemId = v),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: alnText(13),
                  decoration: InputDecoration(
                    labelText: mode == 'kit' ? 'Quantidade de kits *' : 'Quantidade *',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: obsCtrl,
                  style: alnText(13),
                  decoration: const InputDecoration(
                    labelText: 'Motivo / Cliente (opcional)',
                    hintText: 'Ex: Entrega Plaquinha - Barbearia Talento Fino',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _amber),
              onPressed: saving
                  ? null
                  : () async {
                      final qty = _asDouble(qtyCtrl.text);
                      if (qty <= 0) return;
                      setModalState(() => saving = true);
                      try {
                        await ref.read(convexClientProvider).mutation(
                          'platform_inventory:consumeStock',
                          {
                            'platform': widget.platformSlug,
                            'mode': mode,
                            'inventoryItemId': mode == 'item' ? selectedItemId : null,
                            'quantidade': qty,
                            'observacoes': obsCtrl.text.trim(),
                          },
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('$e'),
                              backgroundColor: Colors.redAccent,
                            ),
                          );
                        }
                      }
                    },
              child: Text(
                saving ? 'Processando...' : 'Confirmar Baixa',
                style: alnText(12.5, weight: FontWeight.w800, color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _deleteInventoryItem(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: kAlnSurface,
            title: const Text('Excluir insumo?'),
            content: Text('Remover "${item['nome']}" do controle de estoque?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Excluir'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    await ref.read(convexClientProvider).mutation('platform_inventory:deleteItem', {
      'itemId': item['_id'] ?? item['id'],
    });
    _load();
  }

  Future<void> _deleteInvestment(Map<String, dynamic> inv) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: kAlnSurface,
            title: const Text('Excluir lançamento?'),
            content: Text(
              'Remover "${inv['nome']}"? Se for uma compra ou baixa vinculada a insumo, o saldo do estoque será revertido.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Excluir'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    await ref.read(convexClientProvider).mutation('platform_inventory:deleteInvestment', {
      'investmentId': inv['_id'] ?? inv['id'],
      'revertStock': true,
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(platformCostsReloadProvider, (_, _) => _load());
    double monthlyCost = 0;
    double annualExtra = 0;
    double oneTimeCost = 0;
    for (final c in _costs) {
      if (c['ativo'] == false) continue;
      final totalVal = _asDouble(c['valor']);
      final plats = _extractPlatforms(c);
      final v = totalVal / plats.length;
      final rec = c['recorrencia']?.toString() ?? 'mensal';
      if (rec == 'mensal') {
        monthlyCost += v;
      } else if (rec == 'anual') {
        monthlyCost += v / 12.0;
        annualExtra += v;
      } else {
        oneTimeCost += v;
      }
    }
    final projectedAnnual = monthlyCost * 12.0;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(
              color: kAlnSurface,
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _emerald.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.account_balance_wallet_rounded,
                          color: _emerald, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${widget.platformTitle} · Financeiro & Custos',
                              overflow: TextOverflow.ellipsis,
                              style: alnText(16, weight: FontWeight.w800)),
                          Text('Custos mensais, anuais e de infraestrutura para manter o SaaS',
                              style: alnText(11.5, color: kAlnTextSec)),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_tabIndex == 2 && _invItems.isNotEmpty) ...[
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _amber,
                          side: BorderSide(color: _amber.withValues(alpha: 0.5)),
                        ),
                        onPressed: () => _openConsumeStockModal(defaultMode: 'kit'),
                        icon: const Icon(Icons.remove_circle_outline_rounded, size: 17),
                        label: Text('Baixar Kit (-1)',
                            style: alnText(12, weight: FontWeight.w700, color: _amber)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _tabIndex == 1
                            ? _cyan
                            : (_tabIndex == 2 ? _amber : _emerald),
                      ),
                      onPressed: () {
                        if (_tabIndex == 0) {
                          _openCostModal();
                        } else if (_tabIndex == 1) {
                          _openPurchaseModal();
                        } else {
                          _openInventoryItemModal();
                        }
                      },
                      icon: const Icon(Icons.add_rounded, size: 17, color: Colors.black),
                      label: Text(
                        _tabIndex == 0
                            ? 'Novo Custo'
                            : (_tabIndex == 1 ? 'Nova Compra' : 'Novo Insumo'),
                        style: alnText(12.5,
                            weight: FontWeight.w800, color: Colors.black),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Atualizar',
                      onPressed: _loading ? null : _load,
                      icon: const Icon(Icons.refresh_rounded,
                          size: 20, color: Colors.white70),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: const BoxDecoration(
              color: kAlnSurfaceAlt,
              border: Border(bottom: BorderSide(color: kAlnBorder)),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _tabChip(
                  index: 0,
                  icon: Icons.repeat_rounded,
                  label: 'Custos SaaS (${_costs.length})',
                  color: _emerald,
                ),
                _tabChip(
                  index: 1,
                  icon: Icons.shopping_bag_rounded,
                  label: 'Investimentos & Compras (${_investments.length})',
                  color: _cyan,
                ),
                _tabChip(
                  index: 2,
                  icon: Icons.inventory_2_rounded,
                  label: 'Estoque de Insumos (${_invItems.length})',
                  color: _amber,
                  alertCount: (_invSummary['itensCriticos'] as num?)?.toInt() ?? 0,
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _emerald))
                : _error != null
                    ? Center(
                        child: Text('Erro ao carregar custos: $_error',
                            style: alnText(13, color: Colors.white70)),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1120),
                            child: _tabIndex == 0
                                ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 14,
                                  children: [
                                    _kpi('Custo Mensal (OPEX)', _brl(monthlyCost),
                                        'Inclui mensalidades + anuais/12', _emerald),
                                    _kpi('Projeção Anual', _brl(projectedAnnual),
                                        'Anuais diretos: ${_brl(annualExtra)}', _cyan),
                                    _kpi('Setup / Únicos', _brl(oneTimeCost),
                                        '${_costs.where((c) => c['ativo'] != false).length} custos ativos', _amber),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                if (widget.custoPorCliente != null) ...[
                                  widget.custoPorCliente!,
                                  const SizedBox(height: 20),
                                ],
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: kAlnSurface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: kAlnBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('Custos Cadastrados (${_costs.length})',
                                          style: alnText(14, weight: FontWeight.w700)),
                                      const SizedBox(height: 12),
                                      if (_costs.isEmpty)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 28),
                                          child: Center(
                                            child: Text(
                                              'Nenhum custo cadastrado para ${widget.platformTitle} ainda.',
                                              style: alnText(12.5, color: kAlnTextSec),
                                            ),
                                          ),
                                        )
                                      else
                                        ListView.separated(
                                          shrinkWrap: true,
                                          physics: const NeverScrollableScrollPhysics(),
                                          itemCount: _costs.length,
                                          separatorBuilder: (_, _) =>
                                              const Divider(color: kAlnBorder, height: 14),
                                          itemBuilder: (_, index) {
                                            final c = _costs[index];
                                            final ativo = c['ativo'] != false;
                                            final rec = c['recorrencia']?.toString() ?? 'mensal';
                                            final plats = _extractPlatforms(c);
                                            final totalVal = _asDouble(c['valor']);
                                            final shareVal = totalVal / plats.length;
                                            final sharedLabel = plats.length > 1
                                                ? ' · Rateado em ${plats.length} SaaS (Total ${_brl(totalVal)}: ${plats.map(_saasLabel).join(', ')})'
                                                : '';
                                            final domainName =
                                                (c['domain_name'] ?? c['domainName'])
                                                        ?.toString()
                                                        .trim() ??
                                                    '';
                                            return Row(
                                              children: [
                                                Container(
                                                  width: 9,
                                                  height: 9,
                                                  decoration: BoxDecoration(
                                                    color: ativo ? _emerald : Colors.white24,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Wrap(
                                                        spacing: 8,
                                                        runSpacing: 4,
                                                        crossAxisAlignment: WrapCrossAlignment.center,
                                                        children: [
                                                          Text('${c['nome'] ?? '-'}',
                                                              style: alnText(13,
                                                                  weight: FontWeight.w700,
                                                                  color: ativo
                                                                      ? Colors.white
                                                                      : Colors.white38)),
                                                          if (domainName.isNotEmpty)
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(
                                                                  horizontal: 7, vertical: 2),
                                                              decoration: BoxDecoration(
                                                                color: _cyan.withValues(alpha: 0.14),
                                                                borderRadius:
                                                                    BorderRadius.circular(999),
                                                                border: Border.all(
                                                                    color: _cyan.withValues(
                                                                        alpha: 0.45)),
                                                              ),
                                                              child: Row(
                                                                mainAxisSize: MainAxisSize.min,
                                                                children: [
                                                                  const Icon(
                                                                    Icons.language_rounded,
                                                                    size: 11,
                                                                    color: _cyan,
                                                                  ),
                                                                  const SizedBox(width: 4),
                                                                  Text(
                                                                    domainName,
                                                                    style: alnText(10.5,
                                                                        weight: FontWeight.w700,
                                                                        color: _cyan),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                      Text(
                                                        '${c['categoria'] ?? 'Geral'} · $rec$sharedLabel${(c['observacoes']?.toString() ?? '').isNotEmpty ? ' · ${c['observacoes']}' : ''}',
                                                        style: alnText(11, color: kAlnTextSec),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Text(
                                                  _brl(shareVal),
                                                  style: alnText(13,
                                                      weight: FontWeight.w800,
                                                      color: ativo ? _emerald : Colors.white38),
                                                ),
                                                IconButton(
                                                  tooltip: 'Editar',
                                                  onPressed: () => _openCostModal(existing: c),
                                                  icon: const Icon(Icons.edit_rounded,
                                                      size: 17, color: Colors.white60),
                                                ),
                                                IconButton(
                                                  tooltip: 'Excluir',
                                                  onPressed: () => _deleteCost(c),
                                                  icon: const Icon(Icons.delete_outline_rounded,
                                                      size: 17, color: Colors.redAccent),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                                : (_tabIndex == 1
                                    ? _buildInvestmentsTab()
                                    : _buildInventoryTab()),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _tabChip({
    required int index,
    required IconData icon,
    required String label,
    required Color color,
    int alertCount = 0,
  }) {
    final active = _tabIndex == index;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        final rotas = widget.abaRotas;
        if (rotas != null && rotas.length > index) {
          context.go(rotas[index]);
        } else {
          setState(() => _tabIndex = index);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.18) : kAlnSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? color : kAlnBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? color : kAlnTextSec),
            const SizedBox(width: 7),
            Text(
              label,
              style: alnText(
                12,
                weight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? Colors.white : kAlnTextSec,
              ),
            ),
            if (alertCount > 0) ...[
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$alertCount',
                  style: alnText(10, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildInvestmentsTab() {
    final totalInvestido = _asDouble(_invSummary['totalInvestido']);
    final valorEmEstoque = _asDouble(_invSummary['valorEmEstoque']);
    final custoUnitarioKit = _asDouble(_invSummary['custoUnitarioKit']);
    final kitsDisponiveis = (_invSummary['kitsDisponiveis'] as num?)?.toInt() ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            _kpi(
              'Total Investido',
              _brl(totalInvestido),
              'Compras de materiais e lotes físicos',
              _cyan,
            ),
            _kpi(
              'Custo Unitário do Kit',
              _brl(custoUnitarioKit),
              'Soma dos insumos essenciais por unidade',
              _emerald,
            ),
            _kpi(
              'Valor em Estoque',
              _brl(valorEmEstoque),
              '$kitsDisponiveis kit(s) completo(s) disponível(is)',
              _amber,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Compras, Investimentos & Baixas (${_investments.length})',
                    style: alnText(14, weight: FontWeight.w700),
                  ),
                  TextButton.icon(
                    onPressed: () => _openPurchaseModal(),
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 16, color: _cyan),
                    label: Text('Registrar Compra', style: alnText(12, color: _cyan, weight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_investments.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'Nenhuma compra ou investimento físico lançado para ${widget.platformTitle} ainda.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _investments.length,
                  separatorBuilder: (_, _) => const Divider(color: kAlnBorder, height: 14),
                  itemBuilder: (_, index) {
                    final inv = _investments[index];
                    final tipo = inv['tipo']?.toString() ?? 'compra';
                    final isBaixa = tipo == 'baixa';
                    final badgeColor = isBaixa
                        ? _amber
                        : (tipo == 'investimento' ? _cyan : _emerald);
                    final link = inv['link_produto']?.toString().trim() ?? '';
                    final forn = inv['fornecedor']?.toString().trim() ?? '';
                    final itemNome = inv['item_nome']?.toString().trim() ?? '';
                    final dateStr = inv['data_compra']?.toString().split('T').first ?? '';

                    return Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                          ),
                          child: Text(
                            tipo.toUpperCase(),
                            style: alnText(10, weight: FontWeight.w800, color: badgeColor),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${inv['nome'] ?? '-'}',
                                style: alnText(13, weight: FontWeight.w700),
                              ),
                              Text(
                                [
                                  if (dateStr.isNotEmpty) dateStr,
                                  '${_fmtQty(inv['quantidade'])} un (${_brl(_asDouble(inv['custo_unitario']))}/un)',
                                  if (forn.isNotEmpty) forn,
                                  if (itemNome.isNotEmpty) 'Estoque: $itemNome',
                                  if ((inv['observacoes']?.toString() ?? '').isNotEmpty)
                                    inv['observacoes'].toString(),
                                ].join(' · '),
                                style: alnText(11, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          isBaixa
                              ? '-${_brl(_asDouble(inv['valor_total']))}'
                              : _brl(_asDouble(inv['valor_total'])),
                          style: alnText(
                            13,
                            weight: FontWeight.w800,
                            color: isBaixa ? _amber : _cyan,
                          ),
                        ),
                        if (link.isNotEmpty)
                          IconButton(
                            tooltip: 'Abrir anúncio / link',
                            onPressed: () => _openExternalUrl(link),
                            icon: const Icon(Icons.open_in_new_rounded, size: 17, color: _cyan),
                          ),
                        IconButton(
                          tooltip: 'Excluir lançamento',
                          onPressed: () => _deleteInvestment(inv),
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 17, color: Colors.redAccent),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInventoryTab() {
    final kitsDisponiveis = (_invSummary['kitsDisponiveis'] as num?)?.toInt() ?? 0;
    final custoUnitarioKit = _asDouble(_invSummary['custoUnitarioKit']);
    final itensCriticos = (_invSummary['itensCriticos'] as num?)?.toInt() ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            _kpi(
              'Kits Montáveis Prontos',
              '$kitsDisponiveis un',
              'Limitado pelo insumo essencial de menor saldo',
              kitsDisponiveis > 0 ? _emerald : Colors.redAccent,
            ),
            _kpi(
              'Custo por Kit Montado',
              _brl(custoUnitarioKit),
              'Soma do custo unitário dos itens essenciais',
              _cyan,
            ),
            _kpi(
              'Alertas de Reposição',
              '$itensCriticos',
              itensCriticos > 0
                  ? 'Insumos abaixo do estoque mínimo!'
                  : 'Todos os insumos com estoque saudável',
              itensCriticos > 0 ? Colors.redAccent : _emerald,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Insumos & Materiais Essenciais (${_invItems.length})',
                    style: alnText(14, weight: FontWeight.w700),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _openPurchaseModal(),
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 15, color: _cyan),
                        label: Text('Repor / Comprar', style: alnText(11.5, color: _cyan, weight: FontWeight.w700)),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _openInventoryItemModal(),
                        icon: const Icon(Icons.add_rounded, size: 15, color: _amber),
                        label: Text('Novo Insumo', style: alnText(11.5, color: _amber, weight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_invItems.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'Nenhum insumo cadastrado ainda. Registre uma compra do Mercado Livre ou crie um insumo manualmente.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _invItems.length,
                  separatorBuilder: (_, _) => const Divider(color: kAlnBorder, height: 14),
                  itemBuilder: (_, index) {
                    final it = _invItems[index];
                    final id = '${it['_id'] ?? it['id']}';
                    final qty = _asDouble(it['quantidade_atual']);
                    final min = _asDouble(it['estoque_minimo']);
                    final isLow = qty <= min;
                    final essencial = it['essencial'] != false;
                    final perKit = _asDouble(it['kit_por_produto']);
                    final unitCost = _asDouble(it['custo_unitario']);
                    final forn = it['fornecedor']?.toString().trim() ?? '';
                    final link = it['link_recompra']?.toString().trim() ?? '';
                    final un = it['unidade']?.toString() ?? 'un';

                    return Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: isLow ? Colors.redAccent : _emerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${it['nome'] ?? '-'}',
                                    style: alnText(13, weight: FontWeight.w700),
                                  ),
                                  if (isLow)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.redAccent.withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.6)),
                                      ),
                                      child: Text(
                                        'REPOR ESTOQUE',
                                        style: alnText(9.5, weight: FontWeight.w800, color: Colors.redAccent),
                                      ),
                                    ),
                                  if (essencial && perKit > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: _cyan.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '${_fmtQty(perKit)} $un/kit',
                                        style: alnText(9.5, weight: FontWeight.w700, color: _cyan),
                                      ),
                                    ),
                                ],
                              ),
                              Text(
                                [
                                  'Mínimo: ${_fmtQty(min)} $un',
                                  'Custo: ${_brl(unitCost)}/$un',
                                  if (forn.isNotEmpty) forn,
                                ].join(' · '),
                                style: alnText(11, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${_fmtQty(qty)} $un',
                          style: alnText(
                            14,
                            weight: FontWeight.w900,
                            color: isLow ? Colors.redAccent : _emerald,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (link.isNotEmpty)
                          IconButton(
                            tooltip: 'Recomprar no fornecedor',
                            onPressed: () => _openExternalUrl(link),
                            icon: const Icon(Icons.shopping_cart_checkout_rounded,
                                size: 17, color: _cyan),
                          ),
                        IconButton(
                          tooltip: 'Adicionar compra',
                          onPressed: () => _openPurchaseModal(preselectedItemId: id),
                          icon: const Icon(Icons.add_circle_outline_rounded,
                              size: 17, color: _emerald),
                        ),
                        IconButton(
                          tooltip: 'Dar baixa',
                          onPressed: () => _openConsumeStockModal(
                            defaultMode: 'item',
                            preselectedItemId: id,
                          ),
                          icon: const Icon(Icons.remove_circle_outline_rounded,
                              size: 17, color: _amber),
                        ),
                        IconButton(
                          tooltip: 'Editar insumo',
                          onPressed: () => _openInventoryItemModal(existing: it),
                          icon: const Icon(Icons.edit_rounded, size: 17, color: Colors.white60),
                        ),
                        IconButton(
                          tooltip: 'Excluir insumo',
                          onPressed: () => _deleteInventoryItem(it),
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 17, color: Colors.redAccent),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpi(String title, String value, String sub, Color color) {
    return Container(
      width: 350,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 8),
          Text(value, style: alnText(22, weight: FontWeight.w800, color: color)),
          const SizedBox(height: 4),
          Text(sub, style: alnText(11, color: kAlnTextSec)),
        ],
      ),
    );
  }
}
