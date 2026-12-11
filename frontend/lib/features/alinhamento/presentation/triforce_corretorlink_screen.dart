import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import 'aln_page_widgets.dart';

const Color _bgCard = Color(0xFF101218);
const Color _emeraldAccent = Color(0xFF10B981);
const Color _cyanAccent = Color(0xFF00E5FF);
const Color _purpleAccent = Color(0xFFA855F7);
const Color _amberAccent = Color(0xFFF59E0B);

class TriforceCorretorLinkScreen extends ConsumerStatefulWidget {
  const TriforceCorretorLinkScreen({super.key});

  @override
  ConsumerState<TriforceCorretorLinkScreen> createState() =>
      _TriforceCorretorLinkScreenState();
}

class _TriforceCorretorLinkScreenState
    extends ConsumerState<TriforceCorretorLinkScreen> {
  final _searchCtrl = TextEditingController();

  Map<String, dynamic> _dash = {};
  List<Map<String, dynamic>> _properties = [];
  List<Map<String, dynamic>> _leads = [];
  List<Map<String, dynamic>> _visits = [];

  int _tab = 0; // 0 = Imóveis | 1 = Leads | 2 = Visitas
  String _purposeFilter = 'all';
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final results = await Future.wait([
        convex.query('corretor:dashboard', {}),
        convex.query('corretor:listProperties', {'purpose': _purposeFilter}),
        convex.query('corretor:listLeads', {}),
        convex.query('corretor:listVisits', {}),
      ]);
      if (!mounted) return;
      setState(() {
        _dash = Map<String, dynamic>.from(results[0] as Map? ?? {});
        _properties = (results[1] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _leads = (results[2] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _visits = (results[3] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _brl(num v) => NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$').format(v);

  Future<void> _openNewPropertyDialog() async {
    final titleCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final neighCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    final bedsCtrl = TextEditingController(text: '2');
    String purpose = 'sale';
    String propType = 'apartment';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: const Color(0xFF141720),
          title: const Text('Novo Imóvel', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _field(titleCtrl, 'Título do Imóvel *', 'Ex: Apartamento Vista Mar 3 Quartos'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: purpose,
                          dropdownColor: const Color(0xFF161922),
                          style: const TextStyle(color: Colors.white),
                          decoration: _dec('Finalidade'),
                          items: const [
                            DropdownMenuItem(value: 'sale', child: Text('Venda')),
                            DropdownMenuItem(value: 'rent', child: Text('Aluguel')),
                          ],
                          onChanged: (v) => setDlg(() => purpose = v ?? 'sale'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: propType,
                          dropdownColor: const Color(0xFF161922),
                          style: const TextStyle(color: Colors.white),
                          decoration: _dec('Tipo'),
                          items: const [
                            DropdownMenuItem(value: 'apartment', child: Text('Apartamento')),
                            DropdownMenuItem(value: 'house', child: Text('Casa')),
                            DropdownMenuItem(value: 'commercial', child: Text('Comercial')),
                            DropdownMenuItem(value: 'land', child: Text('Terreno')),
                            DropdownMenuItem(value: 'subdivision', child: Text('Loteamento')),
                          ],
                          onChanged: (v) => setDlg(() => propType = v ?? 'apartment'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _field(priceCtrl, 'Valor (R\$)', '450000', numOnly: true)),
                      const SizedBox(width: 10),
                      Expanded(child: _field(areaCtrl, 'Área (m²)', '85', numOnly: true)),
                      const SizedBox(width: 10),
                      Expanded(child: _field(bedsCtrl, 'Quartos', '2', numOnly: true)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _field(neighCtrl, 'Bairro', 'Centro')),
                      const SizedBox(width: 10),
                      Expanded(child: _field(cityCtrl, 'Cidade', 'Fortaleza')),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _emeraldAccent, foregroundColor: Colors.black),
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Cadastrar Imóvel', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;
    await ref.read(convexClientProvider).mutation('corretor:createProperty', {
      'title': titleCtrl.text.trim(),
      'purpose': purpose,
      'propertyType': propType,
      'price': double.tryParse(priceCtrl.text.replaceAll(',', '.')) ?? 0,
      'areaM2': double.tryParse(areaCtrl.text.replaceAll(',', '.')) ?? 0,
      'bedrooms': int.tryParse(bedsCtrl.text) ?? 0,
      'neighborhood': neighCtrl.text.trim(),
      'city': cityCtrl.text.trim(),
    });
    await _load();
  }

  Future<void> _openNewLeadDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    String? propertyId = _properties.isNotEmpty ? (_properties.first['_id'] ?? _properties.first['id'])?.toString() : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: const Color(0xFF141720),
          title: const Text('Novo Lead Imobiliário', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(nameCtrl, 'Nome do Cliente *', 'Ex: João Pedro'),
                const SizedBox(height: 10),
                _field(phoneCtrl, 'WhatsApp / Telefone', '85999999999'),
                const SizedBox(height: 10),
                if (_properties.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: propertyId,
                    dropdownColor: const Color(0xFF161922),
                    style: const TextStyle(color: Colors.white),
                    decoration: _dec('Imóvel de interesse'),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Geral / Sem imóvel')),
                      ..._properties.map((p) {
                        final id = (p['_id'] ?? p['id'])?.toString();
                        return DropdownMenuItem<String?>(
                          value: id,
                          child: Text(p['title']?.toString() ?? '-', overflow: TextOverflow.ellipsis),
                        );
                      }),
                    ],
                    onChanged: (v) => setDlg(() => propertyId = v),
                  ),
                  const SizedBox(height: 10),
                ],
                _field(msgCtrl, 'Observação / Interesse', 'Ex: Busca financiamento Caixa'),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _cyanAccent, foregroundColor: Colors.black),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Salvar Lead', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;
    await ref.read(convexClientProvider).mutation('corretor:createLead', {
      'name': nameCtrl.text.trim(),
      'phone': phoneCtrl.text.trim(),
      'propertyId': propertyId,
      'message': msgCtrl.text.trim(),
    });
    await _load();
  }

  Future<void> _openNewVisitDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final brokerCtrl = TextEditingController();
    String? propertyId = _properties.isNotEmpty ? (_properties.first['_id'] ?? _properties.first['id'])?.toString() : null;
    DateTime date = DateTime.now().add(const Duration(days: 1));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: const Color(0xFF141720),
          title: const Text('Agendar Visita', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(nameCtrl, 'Nome do Cliente *', 'Ex: Maria Clara'),
                const SizedBox(height: 10),
                _field(phoneCtrl, 'Telefone', '85999999999'),
                const SizedBox(height: 10),
                _field(brokerCtrl, 'Corretor Responsável', 'Ex: Gabriel'),
                const SizedBox(height: 10),
                if (_properties.isNotEmpty)
                  DropdownButtonFormField<String?>(
                    initialValue: propertyId,
                    dropdownColor: const Color(0xFF161922),
                    style: const TextStyle(color: Colors.white),
                    decoration: _dec('Imóvel'),
                    items: _properties.map((p) {
                      final id = (p['_id'] ?? p['id'])?.toString();
                      return DropdownMenuItem<String?>(
                        value: id,
                        child: Text(p['title']?.toString() ?? '-', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (v) => setDlg(() => propertyId = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _purpleAccent, foregroundColor: Colors.white),
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Agendar', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;
    await ref.read(convexClientProvider).mutation('corretor:createVisit', {
      'leadName': nameCtrl.text.trim(),
      'leadPhone': phoneCtrl.text.trim(),
      'brokerName': brokerCtrl.text.trim(),
      'propertyId': propertyId,
      'scheduledAt': date.toIso8601String(),
    });
    await _load();
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      );

  Widget _field(TextEditingController c, String label, String hint, {bool numOnly = false}) {
    return TextField(
      controller: c,
      keyboardType: numOnly ? const TextInputType.numberWithOptions(decimal: true) : null,
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: _dec(label).copyWith(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 960;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: FlowBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(isWide ? 24 : 14, isWide ? 18 : 10, isWide ? 24 : 14, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(isWide),
                  const SizedBox(height: 14),
                  _buildKpis(isWide),
                  const SizedBox(height: 14),
                  _buildTabs(),
                  const SizedBox(height: 12),
                  Expanded(
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator(color: _emeraldAccent))
                        : _error != null
                            ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                            : _tab == 0
                                ? _buildPropertiesView()
                                : _tab == 1
                                    ? _buildLeadsView()
                                    : _buildVisitsView(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isWide) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(colors: [_emeraldAccent, _cyanAccent]),
              ),
              child: const Icon(Icons.real_estate_agent_rounded, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CorretorLink · Gestão Imobiliária',
                  style: GoogleFonts.inter(color: Colors.white, fontSize: isWide ? 20 : 17, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Carteira de imóveis, captação de leads e agenda de visitas',
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded, color: _emeraldAccent),
            ),
            const SizedBox(width: 6),
            ElevatedButton.icon(
              onPressed: _tab == 0
                  ? _openNewPropertyDialog
                  : _tab == 1
                      ? _openNewLeadDialog
                      : _openNewVisitDialog,
              style: ElevatedButton.styleFrom(
                backgroundColor: _emeraldAccent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                _tab == 0 ? 'Novo Imóvel' : (_tab == 1 ? 'Novo Lead' : 'Agendar Visita'),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpis(bool isWide) {
    final cards = [
      _ClKpi('Imóveis Disponíveis', '${_dash['availableProperties'] ?? 0}/${_dash['totalProperties'] ?? 0}', 'Carteira ativa', Icons.home_work_rounded, _emeraldAccent),
      _ClKpi('VGV em Carteira', _brl((_dash['vgvAvailable'] as num?) ?? 0), 'Imóveis à venda', Icons.monetization_on_rounded, _cyanAccent),
      _ClKpi('Leads Novos', '${_dash['newLeads'] ?? 0}/${_dash['totalLeads'] ?? 0}', 'Aguardando contato', Icons.person_add_alt_1_rounded, _amberAccent),
      _ClKpi('Visitas Agendadas', '${_dash['scheduledVisits'] ?? 0}', 'Agenda ativa', Icons.event_available_rounded, _purpleAccent),
    ];
    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 10),
          ],
        ],
      );
    }
    return SizedBox(
      height: 80,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 175, child: cards[i]),
      ),
    );
  }

  Widget _buildTabs() {
    Widget tabBtn(int i, String label, Color c) {
      final sel = _tab == i;
      return InkWell(
        onTap: () => setState(() => _tab = i),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: sel ? c.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: sel ? c.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.08)),
          ),
          child: Text(
            label,
            style: TextStyle(color: sel ? c : Colors.white70, fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        tabBtn(0, 'Imóveis (${_properties.length})', _emeraldAccent),
        tabBtn(1, 'Leads (${_leads.length})', _cyanAccent),
        tabBtn(2, 'Visitas (${_visits.length})', _purpleAccent),
      ],
    );
  }

  Widget _buildPropertiesView() {
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = _properties.where((p) {
      if (q.isEmpty) return true;
      final hay = '${p['title']} ${p['neighborhood']} ${p['city']}'.toLowerCase();
      return hay.contains(q);
    }).toList();

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _dec('Buscar imóvel, bairro ou cidade...').copyWith(
                  prefixIcon: const Icon(Icons.search, color: _emeraldAccent, size: 18),
                ),
              ),
            ),
            const SizedBox(width: 10),
            DropdownButton<String>(
              value: _purposeFilter,
              dropdownColor: const Color(0xFF161922),
              style: const TextStyle(color: Colors.white, fontSize: 13),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('Todos')),
                DropdownMenuItem(value: 'sale', child: Text('Venda')),
                DropdownMenuItem(value: 'rent', child: Text('Aluguel')),
              ],
              onChanged: (v) {
                if (v != null) {
                  setState(() => _purposeFilter = v);
                  _load();
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('Nenhum imóvel cadastrado.', style: TextStyle(color: Colors.white38)))
              : ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final p = list[i];
                    final isRent = p['purpose'] == 'rent';
                    final price = (p['price'] as num?) ?? 0;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _bgCard.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _emeraldAccent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.apartment_rounded, color: _emeraldAccent),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p['title']?.toString() ?? 'Imóvel',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                                ),
                                Text(
                                  '${p['neighborhood'] ?? '-'} • ${p['city'] ?? '-'} • ${p['areaM2'] ?? p['area_m2'] ?? 0}m² • ${p['bedrooms'] ?? 0} qts',
                                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${_brl(price)}${isRent ? '/mês' : ''}',
                            style: const TextStyle(color: _emeraldAccent, fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          IconButton(
                            onPressed: () async {
                              await ref.read(convexClientProvider).mutation('corretor:deleteProperty', {'id': p['_id'] ?? p['id']});
                              _load();
                            },
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 19),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildLeadsView() {
    if (_leads.isEmpty) {
      return const Center(child: Text('Nenhum lead cadastrado.', style: TextStyle(color: Colors.white38)));
    }
    return ListView.separated(
      itemCount: _leads.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final l = _leads[i];
        final st = (l['status'] ?? 'new').toString();
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _bgCard.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            children: [
              const Icon(Icons.person_pin_rounded, color: _cyanAccent, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l['name']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    Text(
                      '${l['phone'] ?? '-'} • ${l['propertyTitle'] ?? l['property_title'] ?? 'Geral'}',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
              DropdownButton<String>(
                value: st,
                dropdownColor: const Color(0xFF161922),
                style: const TextStyle(color: _cyanAccent, fontSize: 12, fontWeight: FontWeight.w700),
                items: const [
                  DropdownMenuItem(value: 'new', child: Text('Novo')),
                  DropdownMenuItem(value: 'contacted', child: Text('Contatado')),
                  DropdownMenuItem(value: 'qualified', child: Text('Qualificado')),
                  DropdownMenuItem(value: 'converted', child: Text('Convertido')),
                  DropdownMenuItem(value: 'lost', child: Text('Perdido')),
                ],
                onChanged: (v) async {
                  if (v == null) return;
                  await ref.read(convexClientProvider).mutation('corretor:updateLeadStatus', {'id': l['_id'] ?? l['id'], 'status': v});
                  _load();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVisitsView() {
    if (_visits.isEmpty) {
      return const Center(child: Text('Nenhuma visita agendada.', style: TextStyle(color: Colors.white38)));
    }
    return ListView.separated(
      itemCount: _visits.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final v = _visits[i];
        final st = (v['status'] ?? 'scheduled').toString();
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _bgCard.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            children: [
              const Icon(Icons.event_rounded, color: _purpleAccent, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${v['leadName'] ?? v['lead_name'] ?? '-'} • ${v['propertyTitle'] ?? v['property_title'] ?? ''}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    Text(
                      'Corretor: ${v['brokerName'] ?? v['broker_name'] ?? '-'}',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
              DropdownButton<String>(
                value: st,
                dropdownColor: const Color(0xFF161922),
                style: const TextStyle(color: _purpleAccent, fontSize: 12, fontWeight: FontWeight.w700),
                items: const [
                  DropdownMenuItem(value: 'scheduled', child: Text('Agendada')),
                  DropdownMenuItem(value: 'completed', child: Text('Concluída')),
                  DropdownMenuItem(value: 'cancelled', child: Text('Cancelada')),
                ],
                onChanged: (val) async {
                  if (val == null) return;
                  await ref.read(convexClientProvider).mutation('corretor:updateVisitStatus', {'id': v['_id'] ?? v['id'], 'status': val});
                  _load();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ClKpi extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final IconData icon;
  final Color color;

  const _ClKpi(this.label, this.value, this.sub, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10.5), overflow: TextOverflow.ellipsis),
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                Text(sub, style: TextStyle(color: color.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
