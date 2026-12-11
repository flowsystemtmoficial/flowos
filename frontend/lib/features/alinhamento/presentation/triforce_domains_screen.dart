import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;

/// Tela de Gestão de Domínios dentro da seção OPERAÇÃO do Triforce.
class TriforceDomainsScreen extends ConsumerStatefulWidget {
  const TriforceDomainsScreen({super.key});

  @override
  ConsumerState<TriforceDomainsScreen> createState() =>
      _TriforceDomainsScreenState();
}

class _TriforceDomainsScreenState extends ConsumerState<TriforceDomainsScreen> {
  static const _cyan = Color(0xFF06B6D4);
  static const _green = Color(0xFF10B981);
  static const _amber = Color(0xFFF59E0B);
  static const _purple = Color(0xFF8B5CF6);

  static const _platformOptions = <(String slug, String label)>[
    ('fitflow', 'FitFlow'),
    ('sentinela', 'Sentinela GPS'),
    ('agenda', 'Agenda OS'),
    ('grillflow', 'GrillFlow'),
    ('autoflow', 'AutoFlow'),
    ('conectaplay', 'ConectaPlay'),
    ('triforce', 'Triforce'),
    ('corretorlink', 'CorretorLink'),
    ('bioflow', 'BioFlow'),
  ];

  bool _isLoading = true;
  bool _isRefreshing = false;
  List<Map<String, dynamic>> _domains = [];
  final _searchCtrl = TextEditingController();
  String _statusFilter = 'todos'; // 'todos' | 'ativo' | 'expirando' | 'pausado' | 'venda'
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _loadData(silent: true),
    );
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (!silent) setState(() => _isLoading = true);

    try {
      final res = await ref.read(convexClientProvider).query('operacao:listDomains', {});
      final list = <Map<String, dynamic>>[];
      if (res is List) {
        for (final row in res) {
          if (row is Map) list.add(Map<String, dynamic>.from(row));
        }
      }
      if (!mounted) return;
      setState(() => _domains = list);
    } catch (e) {
      debugPrint('[TriforceDomains] Erro ao listar domínios: $e');
    } finally {
      _isRefreshing = false;
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  int? _daysUntil(String? iso) {
    if (iso == null || iso.trim().isEmpty) return null;
    final d = DateTime.tryParse(iso.trim());
    if (d == null) return null;
    final today = DateTime.now();
    return d.difference(DateTime(today.year, today.month, today.day)).inDays;
  }

  String _fmtBr(String? iso) {
    if (iso == null || iso.trim().isEmpty) return 'Sem data';
    final d = DateTime.tryParse(iso.trim());
    if (d == null) return iso;
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$text copiado!'), duration: const Duration(seconds: 2)),
    );
  }

  Future<void> _openSite(String domain) async {
    final clean = domain.trim().replaceFirst(RegExp(r'^https?://'), '');
    final url = Uri.parse('https://$clean');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openForm({Map<String, dynamic>? item}) async {
    final domainCtrl = TextEditingController(text: '${item?['domain'] ?? ''}');
    final regCtrl = TextEditingController(text: '${item?['registrar'] ?? 'Registro.br'}');
    final dnsCtrl = TextEditingController(text: '${item?['dnsProvider'] ?? 'Cloudflare'}');
    final hostCtrl = TextEditingController(text: '${item?['hosting'] ?? 'Vercel'}');
    final projCtrl = TextEditingController(text: '${item?['linkedProject'] ?? ''}');
    final costCtrl = TextEditingController(
      text: item?['annualCost'] != null ? '${item!['annualCost']}' : '40.00',
    );
    final notesCtrl = TextEditingController(text: '${item?['notes'] ?? ''}');
    var sslActive = item?['sslActive'] != false;
    var status = '${item?['status'] ?? 'ativo'}';
    DateTime? expiresAt = item?['expiresAt'] != null ? DateTime.tryParse('${item!['expiresAt']}') : null;

    final rawProjNorm = projCtrl.text.toLowerCase().replaceAll(' ', '');
    final selectedPlatforms = <String>{
      for (final p in _platformOptions)
        if (rawProjNorm.contains(p.$1) ||
            rawProjNorm.contains(p.$2.toLowerCase().replaceAll(' ', '')))
          p.$1,
    };
    var syncCost = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: kAlnSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _cyan, width: 1.1),
          ),
          title: Text(
            item == null ? 'Novo Domínio' : 'Editar Domínio',
            style: alnText(16, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: domainCtrl,
                    decoration: const InputDecoration(labelText: 'Domínio *', hintText: 'Ex: fgaos.com.br'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: regCtrl, decoration: const InputDecoration(labelText: 'Registrador'))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: dnsCtrl, decoration: const InputDecoration(labelText: 'DNS'))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: hostCtrl, decoration: const InputDecoration(labelText: 'Hospedagem'))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: projCtrl, decoration: const InputDecoration(labelText: 'Projeto / App conectado'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Conectar a plataformas (rateio automático no Financeiro)',
                      style: alnText(11.5, weight: FontWeight.w700, color: _cyan),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final p in _platformOptions)
                          FilterChip(
                            label: Text(p.$2, style: alnText(11)),
                            selected: selectedPlatforms.contains(p.$1),
                            selectedColor: _cyan.withValues(alpha: 0.22),
                            checkmarkColor: _cyan,
                            side: BorderSide(
                              color: selectedPlatforms.contains(p.$1) ? _cyan : kAlnBorder,
                            ),
                            onSelected: (sel) {
                              setDlg(() {
                                if (sel) {
                                  selectedPlatforms.add(p.$1);
                                } else {
                                  selectedPlatforms.remove(p.$1);
                                }
                                final labels = _platformOptions
                                    .where((o) => selectedPlatforms.contains(o.$1))
                                    .map((o) => o.$2)
                                    .toList();
                                if (labels.isNotEmpty) {
                                  projCtrl.text = labels.join(', ');
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: costCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Custo anual (R\$)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: status,
                          dropdownColor: kAlnSurface,
                          decoration: const InputDecoration(labelText: 'Status'),
                          items: const [
                            DropdownMenuItem(value: 'ativo', child: Text('Ativo')),
                            DropdownMenuItem(value: 'expirando', child: Text('Expirando')),
                            DropdownMenuItem(value: 'pausado', child: Text('Pausado')),
                            DropdownMenuItem(value: 'venda', child: Text('À venda')),
                          ],
                          onChanged: (v) => setDlg(() => status = v ?? 'ativo'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: expiresAt ?? DateTime.now().add(const Duration(days: 365)),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) setDlg(() => expiresAt = picked);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Data de renovação / expiração'),
                      child: Text(
                        expiresAt != null ? _fmtBr(expiresAt!.toIso8601String().substring(0, 10)) : 'Selecionar data (opcional)',
                        style: alnText(13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: sslActive,
                    onChanged: (v) => setDlg(() => sslActive = v == true),
                    contentPadding: EdgeInsets.zero,
                    activeColor: _green,
                    title: Text('SSL / HTTPS ativo', style: alnText(13)),
                  ),
                  CheckboxListTile(
                    value: syncCost,
                    onChanged: (v) => setDlg(() => syncCost = v == true),
                    contentPadding: EdgeInsets.zero,
                    activeColor: _cyan,
                    title: Text(
                      'Lançar/atualizar custo anual no Financeiro das plataformas',
                      style: alnText(12.5),
                    ),
                  ),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Observações (opcional)'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _cyan, foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
    if (saved != true || domainCtrl.text.trim().isEmpty) return;

    final cleanDomain = domainCtrl.text.trim();
    final annualCost = double.tryParse(costCtrl.text.trim().replaceAll(',', '.')) ?? 0;

    await ref.read(convexClientProvider).mutation('operacao:saveDomain', {
      if (item?['id'] != null) 'id': item!['id'],
      'domain': cleanDomain,
      'registrar': regCtrl.text.trim(),
      'dnsProvider': dnsCtrl.text.trim(),
      'hosting': hostCtrl.text.trim(),
      'linkedProject': projCtrl.text.trim(),
      'annualCost': annualCost,
      'sslActive': sslActive,
      'status': status,
      'expiresAt': expiresAt?.toIso8601String().substring(0, 10),
      'notes': notesCtrl.text.trim(),
    });

    if (syncCost && annualCost > 0 && selectedPlatforms.isNotEmpty) {
      await _syncDomainCost(cleanDomain, annualCost, selectedPlatforms.toList());
    }

    await _loadData();
  }

  Future<void> _syncDomainCost(
    String domain,
    double annualCost,
    List<String> platforms,
  ) async {
    try {
      final convex = ref.read(convexClientProvider);
      final existing = await convex.query('platform_costs:list', {'platform': 'all'});
      String? costId;
      final marker = '[domain:$domain]';
      final expectedName = 'Domínio $domain';
      if (existing is List) {
        for (final row in existing.whereType<Map>()) {
          final obs = '${row['observacoes'] ?? ''}';
          final nome = '${row['nome'] ?? ''}';
          if (obs.contains(marker) || nome.toLowerCase() == expectedName.toLowerCase()) {
            costId = '${row['_id'] ?? row['id']}';
            break;
          }
        }
      }
      final args = <String, dynamic>{
        'platform': platforms.first,
        'platforms': platforms,
        'nome': expectedName,
        'categoria': 'Domínio / DNS',
        'valor': annualCost,
        'recorrencia': 'anual',
        'ativo': true,
        'observacoes': '$marker Sincronizado automaticamente via Domínios',
      };
      if (costId != null && costId.isNotEmpty && costId != 'null') {
        await convex.mutation('platform_costs:update', {'costId': costId, ...args});
      } else {
        await convex.mutation('platform_costs:create', args);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Custo anual de $domain lançado no Financeiro (${platforms.length} SaaS).'),
          backgroundColor: _green,
        ),
      );
    } catch (e) {
      debugPrint('[TriforceDomains] Erro ao sincronizar custo: $e');
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Excluir domínio', style: alnText(15, weight: FontWeight.w800)),
        content: Text('Remover "${item['domain']}" da lista?', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(convexClientProvider).mutation('operacao:deleteDomain', {'id': item['id']});
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final ativos = _domains.where((d) => d['status'] == 'ativo').length;
    final vencendo = _domains.where((d) {
      final days = _daysUntil(d['expiresAt']?.toString());
      return d['status'] == 'expirando' || (days != null && days <= 30);
    }).length;
    final custoAnual = _domains.fold<double>(0, (s, d) => s + ((d['annualCost'] as num?)?.toDouble() ?? 0));

    final filtered = _domains.where((d) {
      if (_statusFilter != 'todos' && d['status'] != _statusFilter) return false;
      if (q.isEmpty) return true;
      final hay = [d['domain'], d['registrar'], d['dnsProvider'], d['hosting'], d['linkedProject']]
          .map((e) => '${e ?? ''}'.toLowerCase())
          .join(' ');
      return hay.contains(q);
    }).toList();

    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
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
                color: _cyan.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _cyan.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.language_rounded, color: _cyan, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Operação · Domínios & DNS', style: alnText(17, weight: FontWeight.w800)),
                  Text('Gerencie todos os seus domínios, DNS, SSL e renovações', style: alnText(11.5, color: kAlnTextSec)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _cyan, foregroundColor: Colors.black),
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo Domínio', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _cyan))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                LayoutBuilder(
                  builder: (context, c) {
                    final cards = [
                      _kpi('Total de Domínios', '${_domains.length}', 'Registrados', _cyan, Icons.language_rounded),
                      _kpi('Ativos', '$ativos', 'Em produção', _green, Icons.check_circle_outline_rounded),
                      _kpi('Vencendo / Alerta', '$vencendo', 'Próximos 30 dias', vencendo > 0 ? _amber : _purple, Icons.event_busy_rounded),
                      _kpi('Custo Anual Total', brl(custoAnual), 'Renovações estimadas', _purple, Icons.payments_outlined),
                    ];
                    if (c.maxWidth >= 720) {
                      return Row(
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(child: cards[i]),
                          ],
                        ],
                      );
                    }
                    final half = (c.maxWidth - 10) / 2;
                    return Wrap(spacing: 10, runSpacing: 10, children: [for (final k in cards) SizedBox(width: half, child: k)]);
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchCtrl,
                  style: alnText(13),
                  decoration: InputDecoration(
                    hintText: 'Buscar domínio, registrador, DNS, hospedagem ou projeto...',
                    hintStyle: alnText(13, color: kAlnTextSec),
                    prefixIcon: const Icon(Icons.search_rounded, color: _cyan),
                    filled: true,
                    fillColor: kAlnSurface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAlnBorder)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kAlnBorder)),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in const [
                      ('todos', 'Todos'),
                      ('ativo', 'Ativos'),
                      ('expirando', 'Expirando'),
                      ('pausado', 'Pausados'),
                      ('venda', 'À venda'),
                    ])
                      ChoiceChip(
                        label: Text(f.$2),
                        selected: _statusFilter == f.$1,
                        selectedColor: _cyan.withValues(alpha: 0.22),
                        onSelected: (_) => setState(() => _statusFilter = f.$1),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtered.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(16), border: Border.all(color: kAlnBorder)),
                    child: Column(
                      children: [
                        const Icon(Icons.language_rounded, size: 40, color: _cyan),
                        const SizedBox(height: 10),
                        Text('Nenhum domínio cadastrado', style: alnText(15, weight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('Adicione seus domínios para controlar DNS, SSL, projetos e datas de renovação.', style: alnText(12, color: kAlnTextSec)),
                      ],
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, c) {
                      final cols = c.maxWidth >= 980 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
                      const gap = 12.0;
                      final cardW = (c.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [for (final d in filtered) SizedBox(width: cardW, child: _buildDomainCard(d))],
                      );
                    },
                  ),
              ],
            ),
    );
  }

  Widget _kpi(String label, String val, String sub, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withValues(alpha: 0.35))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: alnText(11.5, color: kAlnTextSec), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 6),
          Text(val, style: alnText(19, weight: FontWeight.w900, color: color)),
          Text(sub, style: alnText(10.5, color: kAlnTextSec.withValues(alpha: 0.8)), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildDomainCard(Map<String, dynamic> d) {
    final domain = '${d['domain'] ?? ''}';
    final status = '${d['status'] ?? 'ativo'}';
    final days = _daysUntil(d['expiresAt']?.toString());
    final color = switch (status) {
      'ativo' => (days != null && days <= 30) ? _amber : _green,
      'expirando' => _amber,
      'venda' => _purple,
      _ => Colors.grey,
    };
    final ssl = d['sslActive'] != false;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _openSite(domain),
                  child: Text(domain, style: alnText(15, weight: FontWeight.w800, color: _cyan), overflow: TextOverflow.ellipsis),
                ),
              ),
              IconButton(tooltip: 'Abrir site', icon: const Icon(Icons.open_in_new_rounded, size: 16, color: _cyan), onPressed: () => _openSite(domain)),
              IconButton(tooltip: 'Copiar domínio', icon: const Icon(Icons.copy_rounded, size: 15, color: kAlnTextSec), onPressed: () => _copy(domain)),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _badge(status.toUpperCase(), color),
              _badge(ssl ? 'SSL ON' : 'SEM SSL', ssl ? _green : Colors.redAccent),
              if ((d['linkedProject'] ?? '').toString().isNotEmpty) _badge('${d['linkedProject']}', _purple),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Registrador: ${d['registrar'] ?? '-'}  •  DNS: ${d['dnsProvider'] ?? '-'}',
            style: alnText(11.5, color: kAlnTextSec),
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            'Hospedagem: ${d['hosting'] ?? '-'}  •  Anual: ${brl((d['annualCost'] as num?)?.toDouble() ?? 0)}',
            style: alnText(11.5, color: kAlnTextSec),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                days == null
                    ? 'Renovação: ${_fmtBr(d['expiresAt']?.toString())}'
                    : (days < 0 ? 'Expirado há ${days.abs()}d' : 'Vence em ${days}d (${_fmtBr(d['expiresAt']?.toString())})'),
                style: alnText(11, weight: FontWeight.w700, color: (days != null && days <= 30) ? _amber : kAlnTextSec),
              ),
              const Spacer(),
              IconButton(tooltip: 'Editar', icon: const Icon(Icons.edit_outlined, size: 16, color: kAlnTextSec), onPressed: () => _openForm(item: d)),
              IconButton(tooltip: 'Excluir', icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.redAccent), onPressed: () => _delete(d)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: alnText(10, weight: FontWeight.w800, color: color)),
    );
  }
}
