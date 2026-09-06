import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import '../../leads/data/leads_constants.dart';
import '../../leads/presentation/leads_import_results.dart';

const Color _accent = Color(0xFF10B981);

const _whatsAppTemplate = '''Oi, [Nome]! Sou da FGA em Itapipoca.

Faço site simples e rápido pra barbearia/salão:

*R\$ 300* (único) — site no ar com WhatsApp, Instagram e localização
*R\$ 120/ano* — domínio + hospedagem (site continua no ar)

Prazo curto. 1 rodada de ajuste. Sem mensalidade.
Serve pra colocar o link na bio do Instagram e o cliente já cair no WhatsApp pra agendar.

Quer que eu monte um *rascunho* do site da [Empresa] pra você ver o link?''';

class _PlaybookStep {
  final String id;
  final String title;
  final String detail;
  final String? route;
  final String? routeLabel;
  final bool embedLeadSearch;
  final bool embedWhatsAppQueue;

  const _PlaybookStep({
    required this.id,
    required this.title,
    required this.detail,
    this.route,
    this.routeLabel,
    this.embedLeadSearch = false,
    this.embedWhatsAppQueue = false,
  });
}

const _steps = <_PlaybookStep>[
  _PlaybookStep(
    id: 'product',
    title: 'Produto FGA Sites',
    detail: 'Garanta o produto "FGA Sites" no catálogo (só referência no Kanban/Leads).',
    route: '/admin/products',
    routeLabel: 'Abrir Produtos',
  ),
  _PlaybookStep(
    id: 'leads10',
    title: '10 leads (só barbearia/salão)',
    detail: 'Busque, selecione até 10 (já entram na fila do WhatsApp) e importe pro CRM.',
    embedLeadSearch: true,
  ),
  _PlaybookStep(
    id: 'zap10',
    title: 'Enviar 10 WhatsApps',
    detail: 'Cada lead com botão. Mensagem já preenchida. Marque ao enviar.',
    embedWhatsAppQueue: true,
  ),
  _PlaybookStep(
    id: 'wait',
    title: 'Registrar respostas',
    detail: 'Quem pediu o rascunho → status interessado/demo no Lead.',
    route: '/admin/leads',
    routeLabel: 'Abrir Leads',
  ),
  _PlaybookStep(
    id: 'lovable',
    title: 'Lovable só quem pediu',
    detail: '30–60 min: hero, serviços, WhatsApp, Instagram, mapa. Envie o link.',
  ),
  _PlaybookStep(
    id: 'pix',
    title: 'PIX R\$ 300',
    detail: 'Pagamento antes de publicar no domínio. Sem PIX = não entrega final.',
  ),
  _PlaybookStep(
    id: 'kanban_deliver',
    title: 'Kanban: Entregar',
    detail: 'Crie card "Entregar — [Empresa]" no produto FGA Sites (prioridade alta).',
    route: '/admin/kanban',
    routeLabel: 'Abrir Kanban',
  ),
  _PlaybookStep(
    id: 'kanban_renew',
    title: 'Kanban: Renovação +11 meses',
    detail: 'Card "Renovação — [Empresa]" com prazo daqui a ~11 meses (R\$ 120/ano).',
    route: '/admin/kanban',
    routeLabel: 'Abrir Kanban',
  ),
];

class FgaSitesPlaybookScreen extends ConsumerStatefulWidget {
  const FgaSitesPlaybookScreen({super.key});

  @override
  ConsumerState<FgaSitesPlaybookScreen> createState() => _FgaSitesPlaybookScreenState();
}

class _FgaSitesPlaybookScreenState extends ConsumerState<FgaSitesPlaybookScreen> {
  String _dayKey = '';
  final Set<String> _done = {};
  bool _loading = true;
  bool _dayStarted = false;

  final _nicheController = TextEditingController(text: 'barbearias');
  final _cityController = TextEditingController(text: 'Itapipoca');
  List<Map<String, dynamic>> _searchResults = [];
  Set<int> _selectedIndexes = {};
  bool _isSearching = false;
  bool _isImporting = false;

  List<Map<String, dynamic>> _dayLeads = [];
  final Set<String> _contactedKeys = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nicheController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  String _todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  String _leadKey(Map<String, dynamic> lead) {
    final placeId = lead['googlePlaceId']?.toString();
    if (placeId != null && placeId.isNotEmpty) return placeId;
    final name = lead['name']?.toString() ?? '';
    final phone = lead['whatsapp']?.toString() ?? lead['phone']?.toString() ?? '';
    return '$name|$phone';
  }

  String _messageFor(Map<String, dynamic> lead) {
    final company = (lead['name']?.toString() ?? '').trim();
    final nome = company.isEmpty ? 'aí' : company;
    return _whatsAppTemplate
        .replaceAll('[Nome]', nome)
        .replaceAll('[Empresa]', company.isEmpty ? 'sua barbearia' : company);
  }

  Future<void> _load() async {
    final day = _todayKey();
    _dayKey = day;

    // Cache local enquanto a API responde (e fallback se offline).
    await _loadLocalCache(day);

    try {
      final convex = ref.read(convexClientProvider);
      final remote = await convex.query('gt_sites:getDay', {'dayKey': day});
      if (remote is Map && mounted) {
        final map = Map<String, dynamic>.from(remote);
        final hasRemote = map['dayStarted'] == true ||
            ((map['doneSteps'] as List?)?.isNotEmpty ?? false) ||
            ((map['dayLeads'] as List?)?.isNotEmpty ?? false) ||
            ((map['contactedKeys'] as List?)?.isNotEmpty ?? false);
        if (hasRemote) {
          _applyRemote(map);
          await _persistLocal();
        } else if (_dayStarted || _done.isNotEmpty || _dayLeads.isNotEmpty) {
          // Migra checklist local → banco na primeira sincronização.
          await _persist();
        }
      }
    } catch (e) {
      debugPrint('[FgaSites] getDay falhou, usando cache local: $e');
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadLocalCache(String day) async {
    final prefs = await SharedPreferences.getInstance();
    final started = prefs.getBool('fga_sites_day_started_$day') ?? false;
    final saved = prefs.getStringList('fga_sites_steps_$day') ?? [];
    final contacted = prefs.getStringList('fga_sites_contacted_$day') ?? [];
    final leadsRaw = prefs.getString('fga_sites_leads_$day');
    final niche = prefs.getString('fga_sites_niche_$day');
    final city = prefs.getString('fga_sites_city_$day');
    final searchRaw = prefs.getString('fga_sites_search_$day');
    final selectedRaw = prefs.getStringList('fga_sites_selected_$day') ?? [];

    var leads = <Map<String, dynamic>>[];
    if (leadsRaw != null && leadsRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(leadsRaw) as List;
        leads = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) {
        leads = [];
      }
    }

    var search = <Map<String, dynamic>>[];
    if (searchRaw != null && searchRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(searchRaw) as List;
        search = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) {
        search = [];
      }
    }

    if (!mounted) return;
    setState(() {
      _dayStarted = started;
      _done
        ..clear()
        ..addAll(saved);
      _contactedKeys
        ..clear()
        ..addAll(contacted);
      _dayLeads = leads;
      _searchResults = search;
      _selectedIndexes = selectedRaw
          .map((e) => int.tryParse(e))
          .whereType<int>()
          .toSet();
      if (niche != null && niche.isNotEmpty) _nicheController.text = niche;
      if (city != null && city.isNotEmpty) _cityController.text = city;
    });
  }

  void _applyRemote(Map<String, dynamic> remote) {
    final done = (remote['doneSteps'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final contacted =
        (remote['contactedKeys'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final leads = (remote['dayLeads'] as List?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        [];
    final search = (remote['searchResults'] as List?)
            ?.map((e) => Map<String, dynamic>.from(e as Map))
            .toList() ??
        [];
    final selected = (remote['selectedIndexes'] as List?)
            ?.map((e) => e is int ? e : int.tryParse(e.toString()))
            .whereType<int>()
            .toSet() ??
        <int>{};
    final niche = remote['niche']?.toString();
    final city = remote['city']?.toString();

    setState(() {
      _dayStarted = remote['dayStarted'] == true;
      _done
        ..clear()
        ..addAll(done);
      _contactedKeys
        ..clear()
        ..addAll(contacted);
      _dayLeads = leads;
      _searchResults = search;
      _selectedIndexes = selected;
      if (niche != null && niche.isNotEmpty) _nicheController.text = niche;
      if (city != null && city.isNotEmpty) _cityController.text = city;
    });
  }

  Future<void> _persistLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fga_sites_day_started_$_dayKey', _dayStarted);
    await prefs.setStringList('fga_sites_steps_$_dayKey', _done.toList());
    await prefs.setStringList('fga_sites_contacted_$_dayKey', _contactedKeys.toList());
    await prefs.setString('fga_sites_leads_$_dayKey', jsonEncode(_dayLeads));
    await prefs.setString('fga_sites_niche_$_dayKey', _nicheController.text.trim());
    await prefs.setString('fga_sites_city_$_dayKey', _cityController.text.trim());
    await prefs.setString('fga_sites_search_$_dayKey', jsonEncode(_searchResults));
    await prefs.setStringList(
      'fga_sites_selected_$_dayKey',
      _selectedIndexes.map((e) => e.toString()).toList(),
    );
  }

  Future<void> _persist() async {
    await _persistLocal();
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_sites:saveDay', {
        'dayKey': _dayKey.isEmpty ? _todayKey() : _dayKey,
        'dayStarted': _dayStarted,
        'doneSteps': _done.toList(),
        'contactedKeys': _contactedKeys.toList(),
        'dayLeads': _dayLeads,
        'niche': _nicheController.text.trim(),
        'city': _cityController.text.trim(),
        'searchResults': _searchResults,
        'selectedIndexes': _selectedIndexes.toList(),
      });
    } catch (e) {
      debugPrint('[FgaSites] saveDay falhou (cache local ok): $e');
    }
  }

  Future<void> _startDay() async {
    setState(() {
      _dayStarted = true;
      _done.clear();
      _searchResults = [];
      _selectedIndexes = {};
      _dayLeads = [];
      _contactedKeys.clear();
    });
    await _persist();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Dia iniciado. Busque os 10 leads no passo abaixo.'),
        backgroundColor: _accent,
      ),
    );
  }

  Future<void> _toggle(String id) async {
    setState(() {
      if (_done.contains(id)) {
        _done.remove(id);
      } else {
        _done.add(id);
      }
    });
    await _persist();
  }

  Future<void> _copyWhatsApp() async {
    await Clipboard.setData(const ClipboardData(text: _whatsAppTemplate));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Texto do WhatsApp copiado'), backgroundColor: _accent),
    );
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
        'productId': 'sites',
      });
      final list = (result as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
      final selected = <int>{};
      for (var i = 0; i < list.length && selected.length < 10; i++) {
        if (list[i]['alreadyImported'] != true) selected.add(i);
      }
      if (mounted) {
        setState(() {
          _searchResults = list;
          _selectedIndexes = selected;
          _syncQueueFromSelection();
        });
        await _persist();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro na busca: $e'), backgroundColor: Colors.redAccent),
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
      var indexes = _selectedIndexes.toList()..sort();
      if (indexes.length > 10) indexes = indexes.take(10).toList();
      final toImport = indexes.map((i) {
        final lead = Map<String, dynamic>.from(_searchResults[i]);
        lead['productId'] = 'sites';
        return lead;
      }).toList();

      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation('gt_leads:importBatch', {'leads': toImport});
      final imported = result?['imported'] ?? 0;
      final skipped = result?['skipped'] ?? 0;
      final saved = (result?['leads'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          toImport;
      if (!mounted) return;

      setState(() {
        _dayLeads = saved.isNotEmpty ? saved : toImport;
        _contactedKeys.clear();
        _done.add('leads10');
        if (_dayLeads.isEmpty) _done.remove('zap10');
      });
      await _persist();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Importados: $imported | Ignorados: $skipped — ${_dayLeads.length} na fila do WhatsApp',
          ),
          backgroundColor: _accent,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao importar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _syncQueueFromSelection() {
    final indexes = _selectedIndexes.toList()..sort();
    _dayLeads = indexes.take(10).map((i) {
      final lead = Map<String, dynamic>.from(_searchResults[i]);
      lead['productId'] = 'sites';
      return lead;
    }).toList();
    _contactedKeys.removeWhere((k) => !_dayLeads.any((l) => _leadKey(l) == k));
    if (_dayLeads.isNotEmpty) {
      _done.add('leads10');
    }
    if (_dayLeads.isEmpty || !_dayLeads.every((l) => _contactedKeys.contains(_leadKey(l)))) {
      _done.remove('zap10');
    } else if (_dayLeads.isNotEmpty) {
      _done.add('zap10');
    }
  }

  void _toggleResult(int index) {
    final lead = _searchResults[index];
    if (lead['alreadyImported'] == true) return;
    setState(() {
      if (_selectedIndexes.contains(index)) {
        _selectedIndexes.remove(index);
      } else {
        if (_selectedIndexes.length >= 10) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Meta do dia: no máximo 10 leads.')),
          );
          return;
        }
        _selectedIndexes.add(index);
      }
      _syncQueueFromSelection();
    });
    _persist();
  }

  void _toggleAllImportable() {
    final importable = <int>[];
    for (var i = 0; i < _searchResults.length; i++) {
      if (_searchResults[i]['alreadyImported'] != true) importable.add(i);
    }
    final capped = importable.take(10).toSet();
    final allSelected = capped.isNotEmpty && capped.every(_selectedIndexes.contains);
    setState(() {
      if (allSelected) {
        _selectedIndexes.removeAll(capped);
      } else {
        _selectedIndexes
          ..clear()
          ..addAll(capped);
      }
      _syncQueueFromSelection();
    });
    _persist();
  }

  Future<void> _openWhatsApp(Map<String, dynamic> lead) async {
    final phone = lead['whatsapp']?.toString() ?? lead['phone']?.toString();
    final url = LeadsConstants.whatsAppUrl(phone, text: _messageFor(lead));
    if (url.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Este lead não tem telefone/WhatsApp.')),
      );
      return;
    }
    final uri = Uri.parse(url);
    final ok = await canLaunchUrl(uri);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o WhatsApp.'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    final key = _leadKey(lead);
    if (!_contactedKeys.contains(key)) {
      setState(() {
        _contactedKeys.add(key);
        if (_dayLeads.isNotEmpty && _dayLeads.every((l) => _contactedKeys.contains(_leadKey(l)))) {
          _done.add('zap10');
        }
      });
      await _markCrmContacted(lead);
      await _persist();
    }
  }

  Future<void> _toggleContacted(Map<String, dynamic> lead) async {
    final key = _leadKey(lead);
    final marking = !_contactedKeys.contains(key);
    setState(() {
      if (!marking) {
        _contactedKeys.remove(key);
        _done.remove('zap10');
      } else {
        _contactedKeys.add(key);
        if (_dayLeads.isNotEmpty && _dayLeads.every((l) => _contactedKeys.contains(_leadKey(l)))) {
          _done.add('zap10');
        }
      }
    });
    if (marking) await _markCrmContacted(lead);
    await _persist();
  }

  Future<void> _markCrmContacted(Map<String, dynamic> lead) async {
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation('gt_leads:markContacted', {
        'id': lead['_id'] ?? lead['id'],
        'googlePlaceId': lead['googlePlaceId'],
        'phone': lead['phone'],
        'whatsapp': lead['whatsapp'],
      });
      if (result is Map && result['_id'] != null) {
        lead['_id'] = result['_id'];
        if (result['status'] != null) lead['status'] = result['status'];
      }
    } catch (e) {
      debugPrint('[FgaSites] markContacted falhou: $e');
    }
  }

  Future<void> _patchLeadCrm(Map<String, dynamic> lead, Map<String, dynamic> updates) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_leads:update', {
        'id': lead['_id'] ?? lead['id'],
        'googlePlaceId': lead['googlePlaceId'],
        ...updates,
      });
    } catch (e) {
      debugPrint('[FgaSites] update lead falhou: $e');
    }
  }

  Future<void> _editLeadNiche(Map<String, dynamic> lead) async {
    final controller = TextEditingController(text: lead['niche']?.toString() ?? '');
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0C10),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (ctx, setModal) {
              final current = controller.text.trim();
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Nicho · ${lead['name'] ?? ''}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: LeadsConstants.niches.map((n) {
                      final selected = current.toLowerCase() == n.toLowerCase();
                      return InkWell(
                        onTap: () {
                          controller.text = n;
                          setModal(() {});
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: selected ? _accent.withValues(alpha: 0.2) : Colors.white10,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: selected ? _accent : Colors.white12),
                          ),
                          child: Text(
                            n,
                            style: TextStyle(
                              color: selected ? _accent : Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    style: const TextStyle(color: Colors.white),
                    decoration: _fieldDeco('Outro nicho'),
                    onChanged: (_) => setModal(() {}),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: current.isEmpty ? null : () => Navigator.pop(ctx, current),
                    style: FilledButton.styleFrom(backgroundColor: _accent, foregroundColor: Colors.black),
                    child: const Text('Salvar nicho', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    controller.dispose();
    if (chosen == null || chosen.isEmpty) return;
    setState(() => lead['niche'] = chosen);
    await _patchLeadCrm(lead, {'niche': chosen});
    await _persist();
  }

  Future<void> _markNumberUnavailable(Map<String, dynamic> lead) async {
    final notes = [
      lead['notes']?.toString().trim(),
      'Número WhatsApp indisponível/incorreto.',
    ].where((n) => n != null && n!.isNotEmpty).join('\n');
    lead['status'] = 'numero_invalido';
    lead['notes'] = notes;
    await _patchLeadCrm(lead, {'status': 'numero_invalido', 'notes': notes});
    await _removeFromQueue(lead);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${lead['name'] ?? 'Lead'}: número marcado como inválido'),
        backgroundColor: const Color(0xFFF59E0B),
      ),
    );
  }

  InputDecoration _fieldDeco(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
      filled: true,
      fillColor: const Color(0xFF0B0C10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  Widget _buildLeadSearchPanel() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(color: Colors.white10),
          const Text(
            'Buscar no Google Maps',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _nicheChip('barbearias'),
              _nicheChip('salão de beleza'),
              _nicheChip('barbearia Itapipoca'),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _nicheController,
            enabled: _dayStarted && !_isSearching,
            style: const TextStyle(color: Colors.white),
            decoration: _fieldDeco('Nicho', hint: 'barbearias'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _cityController,
            enabled: _dayStarted && !_isSearching,
            style: const TextStyle(color: Colors.white),
            decoration: _fieldDeco('Cidade', hint: 'Itapipoca'),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: (!_dayStarted || _isSearching) ? null : _searchPlaces,
            icon: _isSearching
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : const Icon(Icons.search),
            label: Text(_isSearching ? 'Buscando...' : 'Buscar barbearias/salões'),
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          if (_selectedIndexes.length > 10)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Selecione no máximo 10.', style: TextStyle(color: Colors.orangeAccent, fontSize: 12)),
            ),
          const SizedBox(height: 12),
          LeadsImportResults(
            results: _searchResults,
            selectedIndexes: _selectedIndexes,
            isImporting: _isImporting,
            onToggle: _toggleResult,
            onToggleAll: _toggleAllImportable,
            onImport: _importSelected,
          ),
        ],
      ),
    );
  }

  Future<void> _addMappedLeads(List<Map<String, dynamic>> selected) async {
    var added = 0;
    setState(() {
      for (final raw in selected) {
        if (_dayLeads.length >= 10) break;
        final lead = Map<String, dynamic>.from(raw);
        lead['productId'] = lead['productId'] ?? 'sites';
        if (_dayLeads.any((l) => _leadKey(l) == _leadKey(lead))) continue;
        _dayLeads.add(lead);
        added++;
      }
      if (_dayLeads.isNotEmpty) _done.add('leads10');
    });
    await _persist();
    if (!mounted || added == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$added lead(s) na fila do WhatsApp'),
        backgroundColor: _accent,
      ),
    );
  }

  Future<void> _removeFromQueue(Map<String, dynamic> lead) async {
    final key = _leadKey(lead);
    setState(() {
      _dayLeads.removeWhere((l) => _leadKey(l) == key);
      _contactedKeys.remove(key);
      if (_dayLeads.isEmpty) _done.remove('leads10');
      _done.remove('zap10');
    });
    await _persist();
  }

  Future<void> _showMappedLeadsPicker() async {
    if (!_dayStarted) return;
    final inQueue = _dayLeads.map(_leadKey).toSet();
    var loading = true;
    var error = '';
    var query = '';
    var catalog = <Map<String, dynamic>>[];
    final picked = <String>{};
    var fetchStarted = false;

    Future<void> fetch(StateSetter setModal) async {
      setModal(() {
        loading = true;
        error = '';
      });
      try {
        final convex = ref.read(convexClientProvider);
        final result = await convex.query('gt_leads:list', {
          'productId': 'sites',
          if (query.trim().isNotEmpty) 'search': query.trim(),
        });
        final list = (result as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
        catalog = list.where((lead) {
          final status = lead['status']?.toString() ?? 'novo';
          if (status == 'cliente' || status == 'perdido' || status == 'numero_invalido') return false;
          return !inQueue.contains(_leadKey(lead));
        }).toList();
      } catch (e) {
        error = e.toString();
        catalog = [];
      }
      setModal(() => loading = false);
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0C10),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            if (!fetchStarted) {
              fetchStarted = true;
              WidgetsBinding.instance.addPostFrameCallback((_) => fetch(setModal));
            }
            final remaining = 10 - _dayLeads.length;
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.72,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Leads já mapeados',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      remaining <= 0
                          ? 'Fila cheia (10). Tire alguém para adicionar.'
                          : 'FGA Sites no CRM · cabe mais $remaining',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      style: const TextStyle(color: Colors.white),
                      decoration: _fieldDeco('Buscar', hint: 'nome, cidade, telefone'),
                      onSubmitted: (v) {
                        query = v;
                        fetch(setModal);
                      },
                      onChanged: (v) => query = v,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: loading ? null : () => fetch(setModal),
                        child: const Text('Buscar', style: TextStyle(color: _accent)),
                      ),
                    ),
                    Expanded(
                      child: loading
                          ? const Center(child: CircularProgressIndicator(color: _accent))
                          : error.isNotEmpty
                              ? Center(child: Text(error, style: const TextStyle(color: Colors.redAccent)))
                              : catalog.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'Nenhum lead mapeado disponível.',
                                        style: TextStyle(color: Colors.white38),
                                      ),
                                    )
                                  : ListView.builder(
                                      itemCount: catalog.length,
                                      itemBuilder: (_, i) {
                                        final lead = catalog[i];
                                        final key = _leadKey(lead);
                                        final selected = picked.contains(key);
                                        final name = lead['name']?.toString() ?? 'Sem nome';
                                        final phone =
                                            lead['whatsapp']?.toString() ?? lead['phone']?.toString() ?? '';
                                        final status = lead['status']?.toString() ?? 'novo';
                                        return CheckboxListTile(
                                          value: selected,
                                          activeColor: _accent,
                                          checkColor: Colors.black,
                                          onChanged: remaining <= 0
                                              ? null
                                              : (v) {
                                                  setModal(() {
                                                    if (v == true) {
                                                      if (picked.length >= remaining) return;
                                                      picked.add(key);
                                                    } else {
                                                      picked.remove(key);
                                                    }
                                                  });
                                                },
                                          title: Text(name, style: const TextStyle(color: Colors.white, fontSize: 13)),
                                          subtitle: Text(
                                            '${LeadsConstants.statusLabels[status] ?? status}'
                                            '${phone.isEmpty ? '' : ' · $phone'}',
                                            style: const TextStyle(color: Colors.white38, fontSize: 11),
                                          ),
                                        );
                                      },
                                    ),
                    ),
                    FilledButton(
                      onPressed: picked.isEmpty
                          ? null
                          : () {
                              final chosen = catalog.where((l) => picked.contains(_leadKey(l))).toList();
                              Navigator.pop(ctx);
                              _addMappedLeads(chosen);
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        picked.isEmpty ? 'Adicionar à fila' : 'Adicionar ${picked.length} à fila',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildWhatsAppQueue() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(color: Colors.white10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _dayStarted ? _showMappedLeadsPicker : null,
              icon: const Icon(Icons.person_add_alt_1, size: 18, color: _accent),
              label: const Text('Adicionar lead mapeado', style: TextStyle(color: _accent)),
            ),
          ),
          if (_dayLeads.isEmpty)
            const Text(
              'Selecione no Maps acima ou adicione um lead já no CRM.',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            )
          else ...[
            Text(
              'Fila de hoje · ${_contactedKeys.length}/${_dayLeads.length} enviados',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            ..._dayLeads.map(_buildDayLeadTile),
          ],
        ],
      ),
    );
  }

  Widget _buildDayLeadTile(Map<String, dynamic> lead) {
    final key = _leadKey(lead);
    final sent = _contactedKeys.contains(key);
    final name = lead['name']?.toString() ?? 'Sem nome';
    final phone = lead['whatsapp']?.toString() ?? lead['phone']?.toString();
    final hasPhone = phone != null && phone.replaceAll(RegExp(r'\D'), '').isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      decoration: BoxDecoration(
        color: sent ? _accent.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: sent ? _accent.withValues(alpha: 0.35) : Colors.white10),
      ),
      child: Row(
        children: [
          Checkbox(
            value: sent,
            activeColor: _accent,
            checkColor: Colors.black,
            onChanged: _dayStarted ? (_) => _toggleContacted(lead) : null,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    decoration: sent ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  (lead['niche']?.toString().trim().isNotEmpty == true)
                      ? lead['niche'].toString()
                      : 'Nicho não definido',
                  style: TextStyle(
                    color: (lead['niche']?.toString().trim().isNotEmpty == true)
                        ? _accent
                        : Colors.orangeAccent,
                    fontSize: 11,
                  ),
                ),
                if (lead['address'] != null)
                  Text(
                    lead['address'].toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                if (!hasPhone)
                  const Text('Sem telefone', style: TextStyle(color: Colors.orangeAccent, fontSize: 11)),
              ],
            ),
          ),
          PopupMenuButton<String>(
            enabled: _dayStarted,
            color: const Color(0xFF15161C),
            icon: const Icon(Icons.more_vert, color: Colors.white54, size: 20),
            onSelected: (value) {
              if (value == 'niche') _editLeadNiche(lead);
              if (value == 'bad_phone') _markNumberUnavailable(lead);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'niche', child: Text('Alterar nicho')),
              PopupMenuItem(value: 'bad_phone', child: Text('Número indisponível')),
            ],
          ),
          IconButton(
            tooltip: 'Tirar da fila',
            onPressed: _dayStarted ? () => _removeFromQueue(lead) : null,
            icon: const Icon(Icons.close, color: Colors.white38, size: 18),
          ),
          IconButton(
            tooltip: 'Abrir WhatsApp',
            onPressed: (!_dayStarted || !hasPhone) ? null : () => _openWhatsApp(lead),
            icon: Icon(
              Icons.chat,
              color: hasPhone ? const Color(0xFF25D366) : Colors.white24,
            ),
          ),
        ],
      ),
    );
  }

  Widget _nicheChip(String label) {
    final selected = _nicheController.text.trim().toLowerCase() == label.toLowerCase();
    return InkWell(
      onTap: !_dayStarted
          ? null
          : () {
              setState(() => _nicheController.text = label);
            },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.2) : Colors.white10,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? _accent : Colors.white12),
        ),
        child: Text(
          label,
          style: TextStyle(color: selected ? _accent : Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doneCount = _steps.where((s) => _done.contains(s.id)).length;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'FGA SITES',
          icon: Icons.rocket_launch_outlined,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          actions: [
            IconButton(
              tooltip: 'Copiar WhatsApp',
              onPressed: _copyWhatsApp,
              icon: const Icon(Icons.content_copy, color: Colors.white),
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _accent))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    _OfferCard(onCopy: _copyWhatsApp),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0C10),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _dayStarted
                                ? 'Checklist de hoje ($_dayKey) · $doneCount/${_steps.length}'
                                : 'Ainda não iniciou o dia',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _dayStarted
                                ? 'Nicho: barbearias e salões · Itapipoca'
                                : 'Toque em Iniciar o dia para zerar e seguir o processo.',
                            style: const TextStyle(color: Colors.white54, fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _accent,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: _startDay,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(
                              _dayStarted ? 'Reiniciar checklist de hoje' : 'Iniciar o dia',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    ..._steps.map((step) {
                      final checked = _done.contains(step.id);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B0C10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: checked ? _accent.withValues(alpha: 0.45) : Colors.white10,
                          ),
                        ),
                        child: Column(
                          children: [
                            CheckboxListTile(
                              value: checked,
                              activeColor: _accent,
                              checkColor: Colors.black,
                              onChanged: _dayStarted ? (_) => _toggle(step.id) : null,
                              title: Text(
                                step.title,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  decoration: checked ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(step.detail, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                              ),
                              controlAffinity: ListTileControlAffinity.leading,
                            ),
                            if (step.embedLeadSearch) _buildLeadSearchPanel(),
                            if (step.embedWhatsAppQueue) _buildWhatsAppQueue(),
                            if (step.route != null && !step.embedLeadSearch && !step.embedWhatsAppQueue)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () => context.push(step.route!),
                                  child: Text(step.routeLabel ?? 'Abrir', style: const TextStyle(color: _accent)),
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    const Text(
                      'Regra: Lovable só depois do “manda o link”. PIX antes de publicar.',
                      style: TextStyle(color: Colors.white38, fontSize: 11),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  final VoidCallback onCopy;

  const _OfferCard({required this.onCopy});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_accent.withValues(alpha: 0.18), const Color(0xFF0B0C10)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('OFERTA TRAVADA', style: TextStyle(color: _accent, fontWeight: FontWeight.bold, fontSize: 11)),
          const SizedBox(height: 8),
          const Text(
            'R\$ 300 na entrega + R\$ 120/ano (domínio + host)',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 6),
          const Text(
            '1 página · 1 ajuste · sem mensalidade · nicho: barbearia/salão',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onCopy,
            icon: const Icon(Icons.content_copy, size: 16, color: _accent),
            label: const Text('Copiar texto do WhatsApp', style: TextStyle(color: _accent)),
          ),
        ],
      ),
    );
  }
}
