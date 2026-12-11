import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import '../../leads/data/leads_constants.dart';

const Color _accent = Color(0xFF10B981);

const _sectors = [
  'Barbearia',
  'Salão de beleza',
  'Estética',
  'Manicure e nail designer',
  'Depilação',
  'Pet shop',
  'Clínica veterinária',
  'Restaurante',
  'Lanchonete',
  'Salgataria',
  'Confeitaria',
  'Buffet e eventos',
  'Academia',
  'Estúdio de yoga e pilates',
  'Fisioterapia',
  'Nutrição',
  'Clínica odontológica',
  'Clínica médica',
  'Psicologia',
  'Advocacia',
  'Contabilidade',
  'Corretor de seguros',
  'Imobiliária',
  'Loja de roupas',
  'Loja de calçados',
  'Ótica',
  'Assistência técnica',
  'Refrigeração e ar condicionado',
  'Construção e reforma',
  'Móveis planejados',
  'Fotografia',
  'Escola de cursos',
  'Autoescola',
  'Lavanderia',
  'Floricultura',
];

const _objectives = [
  'Agendar uma conversa',
  'Agendar uma demonstração',
  'Agendar uma visita',
  'Fechar a venda direto',
];

class _ScriptBlock {
  final String title;
  final String detail;
  final String text;
  final Color color;

  const _ScriptBlock({
    required this.title,
    required this.detail,
    required this.text,
    required this.color,
  });
}

/// Assistente em 4 etapas (Setor → Leads → Negócio → Abordagem) que monta o
/// script de pré-venda do FGA Sites para uma empresa específica.
class FgaSitesAbordagemScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? initialLead;

  const FgaSitesAbordagemScreen({super.key, this.initialLead});

  @override
  ConsumerState<FgaSitesAbordagemScreen> createState() => _FgaSitesAbordagemScreenState();
}

class _FgaSitesAbordagemScreenState extends ConsumerState<FgaSitesAbordagemScreen> {
  int _step = 0;

  final _sectorController = TextEditingController();
  final _sectorSearchController = TextEditingController();
  final _cityController = TextEditingController();
  final _empresaController = TextEditingController();
  final _objectiveController = TextEditingController(text: _objectives.first);

  String? _selectedPhone;
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;
  String? _selectedLeadKey;

  String _searchMode = 'auto';
  int _resultLimit = 20;
  List<Map<String, String>> _states = [];
  String? _selectedStateUf;
  bool _loadingStates = false;
  List<Map<String, String>> _cities = [];
  String? _selectedCityName;
  bool _loadingCities = false;

  @override
  void initState() {
    super.initState();
    final lead = widget.initialLead;
    if (lead != null) {
      _sectorController.text = lead['niche']?.toString() ?? '';
      _cityController.text = lead['city']?.toString() ??
          _cityFromAddress(lead['address']?.toString()) ??
          _cityController.text;
      _empresaController.text = lead['name']?.toString() ?? '';
      final objetivo = lead['objective']?.toString();
      if (objetivo != null && objetivo.isNotEmpty) _objectiveController.text = objetivo;
      _selectedPhone = lead['whatsapp']?.toString() ?? lead['phone']?.toString();
      _selectedLeadKey = _leadKey(lead);
    }
    _loadStates();
  }

  Future<void> _loadStates() async {
    setState(() => _loadingStates = true);
    try {
      final response = await http.get(
        Uri.parse('https://servicodados.ibge.gov.br/api/v1/localidades/estados?orderBy=nome'),
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as List;
        final states = decoded
            .map((e) => {
                  'sigla': e['sigla']?.toString() ?? '',
                  'nome': e['nome']?.toString() ?? '',
                })
            .where((s) => s['sigla']!.isNotEmpty)
            .toList();
        if (mounted) setState(() => _states = states);
      }
    } catch (e) {
      debugPrint('[Abordagem] Erro ao carregar estados: $e');
    } finally {
      if (mounted) setState(() => _loadingStates = false);
    }
  }

  Future<void> _loadCitiesForState(String uf) async {
    setState(() {
      _loadingCities = true;
      _cities = [];
    });
    try {
      final response = await http.get(
        Uri.parse('https://servicodados.ibge.gov.br/api/v1/localidades/estados/$uf/municipios?orderBy=nome'),
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as List;
        final cities = decoded
            .map((e) => {'nome': e['nome']?.toString() ?? ''})
            .where((c) => c['nome']!.isNotEmpty)
            .toList();
        if (mounted) setState(() => _cities = cities);
      }
    } catch (e) {
      debugPrint('[Abordagem] Erro ao carregar cidades: $e');
    } finally {
      if (mounted) setState(() => _loadingCities = false);
    }
  }

  void _onStateSelected(String? uf) {
    setState(() {
      _selectedStateUf = uf;
      _selectedCityName = null;
    });
    if (uf != null) _loadCitiesForState(uf);
  }

  void _sortearNicho() {
    final sorteado = _sectors[math.Random().nextInt(_sectors.length)];
    setState(() {
      _sectorController.text = sorteado;
      _sectorSearchController.clear();
    });
  }

  void _onCitySelected(String? cityName) {
    setState(() {
      _selectedCityName = cityName;
      if (cityName != null && _selectedStateUf != null) {
        _cityController.text = '$cityName, $_selectedStateUf';
      }
    });
  }

  @override
  void dispose() {
    _sectorController.dispose();
    _sectorSearchController.dispose();
    _cityController.dispose();
    _empresaController.dispose();
    _objectiveController.dispose();
    super.dispose();
  }

  String _leadKey(Map<String, dynamic> lead) {
    final placeId = lead['googlePlaceId']?.toString();
    if (placeId != null && placeId.isNotEmpty) return placeId;
    final name = lead['name']?.toString() ?? '';
    final phone = lead['whatsapp']?.toString() ?? lead['phone']?.toString() ?? '';
    return '$name|$phone';
  }

  String? _cityFromAddress(String? address) {
    if (address == null || address.isEmpty) return null;
    final parts = address.split(',').map((p) => p.trim()).toList();
    if (parts.length < 2) return null;
    return parts[parts.length - 2];
  }

  bool get _sectorDone => _sectorController.text.trim().isNotEmpty;
  bool get _leadsDone => _empresaController.text.trim().isNotEmpty;
  bool get _negocioDone =>
      _empresaController.text.trim().isNotEmpty &&
      _cityController.text.trim().isNotEmpty &&
      _objectiveController.text.trim().isNotEmpty;

  bool _stepDone(int index) {
    switch (index) {
      case 0:
        return _sectorDone;
      case 1:
        return _leadsDone;
      case 2:
        return _negocioDone;
      default:
        return false;
    }
  }

  void _goTo(int step) {
    if (step > _step && !_stepDone(_step)) return;
    setState(() => _step = step.clamp(0, 3));
  }

  void _next() {
    if (!_stepDone(_step)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha esta etapa antes de continuar.')),
      );
      return;
    }
    final reachingAbordagem = _step == 2;
    setState(() => _step = (_step + 1).clamp(0, 3));
    if (reachingAbordagem) _logAbordagemHistory();
  }

  Future<void> _logAbordagemHistory() async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_sites:logAbordagem', {
        'empresa': _empresaController.text.trim(),
        'nicho': _sectorController.text.trim(),
        'cidade': _cityController.text.trim(),
        'objetivo': _objectiveController.text.trim(),
        'phone': _selectedPhone ?? '',
      });
    } catch (e) {
      debugPrint('[FgaSitesAbordagem] logAbordagem falhou: $e');
    }
  }

  void _back() {
    setState(() => _step = (_step - 1).clamp(0, 3));
  }

  Future<void> _searchLeads() async {
    final niche = _sectorController.text.trim();
    final city = (_selectedStateUf != null && _selectedCityName != null)
        ? '$_selectedCityName, $_selectedStateUf'
        : _cityController.text.trim();
    if (niche.isEmpty || _selectedStateUf == null || _selectedCityName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escolha o setor, o estado e a cidade para buscar.')),
      );
      return;
    }
    setState(() {
      _isSearching = true;
      _searchResults = [];
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_leads:searchPlaces', {
        'niche': niche,
        'city': city,
        'productId': 'sites',
        'requireNoWebsite': true,
        'requireWhatsapp': true,
        'sortBy': 'rating',
        'limit': _resultLimit,
      });
      final list = (result as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
      if (!mounted) return;
      setState(() => _searchResults = list);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro na busca: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _pickLead(Map<String, dynamic> lead) {
    setState(() {
      _empresaController.text = lead['name']?.toString() ?? '';
      _cityController.text = _cityFromAddress(lead['address']?.toString()) ?? _cityController.text;
      _selectedPhone = lead['whatsapp']?.toString() ?? lead['phone']?.toString();
      _selectedLeadKey = _leadKey(lead);
    });
  }

  List<_ScriptBlock> _buildScript() {
    final empresa = _empresaController.text.trim().isEmpty ? 'sua empresa' : _empresaController.text.trim();
    final nicho = _sectorController.text.trim().isEmpty ? 'seu nicho' : _sectorController.text.trim();
    final cidade = _cityController.text.trim().isEmpty ? 'sua cidade' : _cityController.text.trim();
    final objetivo = _objectiveController.text.trim().isEmpty
        ? _objectives.first
        : _objectiveController.text.trim();

    return [
      _ScriptBlock(
        title: '1. Abertura',
        detail: 'Curta. Só confirma que está falando com quem decide.',
        color: _accent,
        text: 'Olá! Tudo bem? Falo com o responsável pela $empresa?',
      ),
      _ScriptBlock(
        title: '2. Apresentação',
        detail: 'Quem você é, em uma frase.',
        color: const Color(0xFFA855F7),
        text: 'Meu nome é [seu nome]. Eu crio sites para $nicho aqui em $cidade — páginas feitas '
            'para o cliente achar e entrar em contato, não só um cartão de visitas online.',
      ),
      _ScriptBlock(
        title: '3. Diagnóstico',
        detail: 'Mostra que você olhou. Só afirme o que dá pra verificar.',
        color: const Color(0xFFEC4899),
        text: 'Procurei pela $empresa no Google e não achei um site — só cadastro no Maps. Quem '
            'procura por $nicho aqui em $cidade e não encontra uma página com serviços e contato '
            'acaba clicando em quem tem. Não é falta de cliente, é o cliente não achando vocês.',
      ),
      _ScriptBlock(
        title: '4. Proposta de valor',
        detail: 'O que ele ganha, em coisas concretas.',
        color: const Color(0xFFF59E0B),
        text: 'Eu montaria para a $empresa uma página com:\n'
            '• Seus serviços explicados de um jeito que o cliente entende\n'
            '• Botão de WhatsApp em todas as seções, para o contato ser em um clique\n'
            '• Otimização para aparecer nas buscas de $nicho aqui em $cidade\n\n'
            'Fica pronto rápido e você aprova antes de qualquer coisa ir ao ar.',
      ),
      _ScriptBlock(
        title: '5. Fechamento',
        detail: 'Fecha o próximo passo, ligado ao objetivo.',
        color: _accent,
        text: 'Posso te mandar um rascunho sem compromisso? A ideia é a gente '
            '${objetivo[0].toLowerCase()}${objetivo.substring(1)} assim que você vir o link.',
      ),
    ];
  }

  String _fullScript() => _buildScript().map((b) => '${b.title}\n${b.text}').join('\n\n');

  Future<void> _copyText(String text, {String message = 'Copiado'}) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: _accent));
  }

  Future<void> _sendWhatsApp() async {
    final text = _fullScript();
    final url = _selectedPhone != null && _selectedPhone!.isNotEmpty
        ? LeadsConstants.whatsAppUrl(_selectedPhone, text: text)
        : 'https://wa.me/?text=${Uri.encodeComponent(text)}';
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

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Sua abordagem profissional',
          icon: Icons.forum_outlined,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _buildStepper(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: switch (_step) {
                      0 => _buildSetorStep(),
                      1 => _buildLeadsStep(),
                      2 => _buildNegocioStep(),
                      _ => _buildAbordagemStep(),
                    },
                  ),
                ),
              ),
              if (_step < 3) _buildNavigationBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepper() {
    const labels = ['Setor', 'Leads', 'Negócio', 'Abordagem'];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            _buildStepIndicator(i, labels[i]),
            if (i < labels.length - 1) _buildStepConnector(i),
          ],
        ],
      ),
    );
  }

  Widget _buildStepIndicator(int index, String label) {
    final isActive = _step == index;
    final reallyCompleted = index < _step;
    final color = isActive ? _accent : (reallyCompleted ? _accent : Colors.white38);

    return Expanded(
      child: InkWell(
        onTap: () => _goTo(index),
        borderRadius: BorderRadius.circular(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: reallyCompleted
                    ? _accent
                    : (isActive ? _accent.withValues(alpha: 0.15) : Colors.transparent),
                border: Border.all(color: color, width: isActive ? 2.2 : 1.4),
                boxShadow: isActive
                    ? [BoxShadow(color: _accent.withValues(alpha: 0.35), blurRadius: 10, spreadRadius: 1)]
                    : null,
              ),
              child: Icon(
                reallyCompleted ? Icons.check_rounded : Icons.circle,
                size: reallyCompleted ? 16 : 8,
                color: reallyCompleted ? Colors.black : color,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label.toUpperCase(),
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white38,
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepConnector(int index) {
    final done = index < _step;
    return Container(
      width: 18,
      height: 1.4,
      margin: const EdgeInsets.only(bottom: 16),
      color: done ? _accent : Colors.white12,
    );
  }

  Widget _buildNavigationBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10),
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06))),
      ),
      child: Row(
        children: [
          if (_step > 0)
            Expanded(
              child: OutlinedButton(
                onPressed: _back,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Voltar'),
              ),
            ),
          if (_step > 0) const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: _next,
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                _step == 2 ? 'Gerar abordagem' : 'Continuar',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({required String title, required String subtitle, required Widget child}) {
    return Container(
      key: ValueKey(title),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildSetorStep() {
    final query = _sectorSearchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _sectors
        : _sectors.where((s) => s.toLowerCase().contains(query)).toList();
    final exactMatch = _sectors.any((s) => s.toLowerCase() == query);
    final hasValidSelection = _sectorController.text.trim().isNotEmpty &&
        _sectors.any((s) => s.toLowerCase() == _sectorController.text.trim().toLowerCase());

    return _buildCard(
      title: 'Qual o setor do negócio?',
      subtitle: 'Define o vocabulário e as regras do texto.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: TextField(
                  controller: _sectorSearchController,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 20),
                    hintText: 'Buscar setor (ex: pizzaria, advocacia, pet)',
                    hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12.5),
                    filled: true,
                    fillColor: const Color(0xFF0B0C10),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Colors.white10),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${_sectors.length} setores',
                style: const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _sortearNicho,
            icon: const Icon(Icons.casino_outlined, size: 16, color: _accent),
            label: const Text('Sortear um nicho', style: TextStyle(color: _accent, fontWeight: FontWeight.bold)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _accent),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Nenhum setor encontrado para "${_sectorSearchController.text.trim()}".',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900
                    ? 4
                    : constraints.maxWidth >= 600
                        ? 3
                        : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisExtent: 38,
                    crossAxisSpacing: 4,
                  ),
                  itemBuilder: (_, i) => _sectorTile(filtered[i]),
                );
              },
            ),
          if (query.isNotEmpty && !exactMatch && !hasValidSelection)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InkWell(
                onTap: () => setState(() {
                  _sectorController.text = _sectorSearchController.text.trim();
                }),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'Não encontrou? Toque para usar "${_sectorSearchController.text.trim()}" mesmo assim.',
                    style: const TextStyle(color: _accent, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          if (_sectorController.text.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Selecionado: ${_sectorController.text.trim()}',
              style: const TextStyle(color: _accent, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectorTile(String label) {
    final selected = _sectorController.text.trim().toLowerCase() == label.toLowerCase();
    return InkWell(
      onTap: () => setState(() => _sectorController.text = label),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              size: 15,
              color: selected ? _accent : Colors.white24,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? _accent : Colors.white70,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeadsStep() {
    return _buildCard(
      title: 'Encontre seus clientes',
      subtitle: 'Ache negócios reais do seu nicho. Já sabe qual é? Pode avançar.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _accent.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: _accent, size: 16),
                const SizedBox(width: 8),
                Text('Nicho: ', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12.5)),
                Expanded(
                  child: Text(
                    _sectorController.text.trim().isEmpty ? '—' : _sectorController.text.trim(),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _accent, fontWeight: FontWeight.bold, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _modeButton('Busca automática', Icons.travel_explore, 'auto')),
              const SizedBox(width: 8),
              Expanded(child: _modeButton('Busca manual', Icons.search, 'manual')),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: _buildCountryField()),
              const SizedBox(width: 8),
              Expanded(flex: 4, child: _buildStateDropdown()),
              const SizedBox(width: 8),
              Expanded(flex: 5, child: _buildCityDropdown()),
            ],
          ),
          if (_searchMode == 'auto') ...[
            const SizedBox(height: 14),
            Text(
              'Trazer',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _limitChip(10),
                const SizedBox(width: 8),
                _limitChip(20),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Só os melhores avaliados no Google, sem site e com WhatsApp.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: (_isSearching ||
                      _sectorController.text.trim().isEmpty ||
                      _selectedStateUf == null ||
                      _selectedCityName == null)
                  ? null
                  : _searchLeads,
              icon: _isSearching
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : const Icon(Icons.search),
              label: Text(_isSearching ? 'Buscando...' : 'Buscar no Google Maps'),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
            if (_searchResults.isNotEmpty) ...[
              const SizedBox(height: 14),
              ..._searchResults.map((lead) {
                final key = _leadKey(lead);
                final selected = _selectedLeadKey == key;
                final rating = lead['googleRating'];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: selected ? _accent.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: selected ? _accent : Colors.white10),
                  ),
                  child: ListTile(
                    onTap: () => _pickLead(lead),
                    title: Text(lead['name']?.toString() ?? 'Sem nome', style: const TextStyle(color: Colors.white, fontSize: 13)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          lead['address']?.toString() ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white38, fontSize: 11),
                        ),
                        if (rating != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              children: [
                                const Icon(Icons.star, color: Color(0xFFF59E0B), size: 12),
                                const SizedBox(width: 3),
                                Text(
                                  rating.toString(),
                                  style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    trailing: Icon(
                      selected ? Icons.check_circle : Icons.circle_outlined,
                      color: selected ? _accent : Colors.white24,
                    ),
                  ),
                );
              }),
            ] else if (!_isSearching && _selectedCityName != null) ...[
              const SizedBox(height: 14),
              Text(
                'Toque em buscar para ver os negócios sem site e com WhatsApp.',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 11.5),
              ),
            ],
          ] else ...[
            const SizedBox(height: 14),
            const Divider(color: Colors.white10),
            const SizedBox(height: 6),
            Text(
              'Digite a empresa direto',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _empresaController,
              style: const TextStyle(color: Colors.white),
              decoration: _fieldDeco('Empresa', hint: 'ex: Bicho Mania'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            Text(
              'Busca manual é ilimitada e não consome nada.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _modeButton(String label, IconData icon, String mode) {
    final selected = _searchMode == mode;
    return InkWell(
      onTap: () => setState(() => _searchMode = mode),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? _accent : Colors.white12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: selected ? _accent : Colors.white54),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: selected ? _accent : Colors.white54, fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCountryField() {
    return InputDecorator(
      decoration: _fieldDeco('País'),
      child: const Text('Brasil', style: TextStyle(color: Colors.white, fontSize: 13)),
    );
  }

  Widget _buildStateDropdown() {
    return DropdownButtonFormField<String>(
      value: _selectedStateUf,
      isExpanded: true,
      dropdownColor: const Color(0xFF15161C),
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: _fieldDeco('Estado', hint: _loadingStates ? 'Carregando...' : 'Escolha o estado'),
      items: _states
          .map((s) => DropdownMenuItem(value: s['sigla'], child: Text(s['sigla'] ?? '')))
          .toList(),
      onChanged: _loadingStates ? null : _onStateSelected,
    );
  }

  Widget _buildCityDropdown() {
    final enabled = _selectedStateUf != null && !_loadingCities;
    return DropdownButtonFormField<String>(
      value: _selectedCityName,
      isExpanded: true,
      dropdownColor: const Color(0xFF15161C),
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: _fieldDeco(
        'Cidade',
        hint: _selectedStateUf == null ? 'Escolha o estado antes' : (_loadingCities ? 'Carregando...' : 'Escolha a cidade'),
      ),
      items: _cities
          .map((c) => DropdownMenuItem(value: c['nome'], child: Text(c['nome'] ?? '', overflow: TextOverflow.ellipsis)))
          .toList(),
      onChanged: enabled ? _onCitySelected : null,
    );
  }

  Widget _limitChip(int value) {
    final selected = _resultLimit == value;
    return InkWell(
      onTap: () => setState(() => _resultLimit = value),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.2) : Colors.white10,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? _accent : Colors.white12),
        ),
        child: Text(
          '$value negócios',
          style: TextStyle(color: selected ? _accent : Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildNegocioStep() {
    return _buildCard(
      title: 'Confirme os dados do negócio',
      subtitle: 'Isso define o texto da abordagem.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _empresaController,
            style: const TextStyle(color: Colors.white),
            decoration: _fieldDeco('Empresa'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _sectorController,
            style: const TextStyle(color: Colors.white),
            decoration: _fieldDeco('Nicho'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _cityController,
            style: const TextStyle(color: Colors.white),
            decoration: _fieldDeco('Cidade'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          Text(
            'Objetivo',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _objectives.map((o) {
              final selected = _objectiveController.text.trim() == o;
              return InkWell(
                onTap: () => setState(() => _objectiveController.text = o),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? _accent.withValues(alpha: 0.2) : Colors.white10,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: selected ? _accent : Colors.white12),
                  ),
                  child: Text(
                    o,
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
          const SizedBox(height: 10),
          TextField(
            controller: _objectiveController,
            style: const TextStyle(color: Colors.white),
            decoration: _fieldDeco('Outro objetivo (opcional)'),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }

  Widget _buildAbordagemStep() {
    final blocks = _buildScript();
    return Column(
      key: const ValueKey('abordagem'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Sua abordagem profissional',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        const SizedBox(height: 4),
        const Text(
          'Script de pré-venda em blocos. Use inteiro ou copie por etapa.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0B0C10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Wrap(
            spacing: 18,
            runSpacing: 10,
            children: [
              _summaryField('EMPRESA', _empresaController.text.trim()),
              _summaryField('NICHO', _sectorController.text.trim()),
              _summaryField('CIDADE', _cityController.text.trim()),
              _summaryField('OBJETIVO', _objectiveController.text.trim()),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copyText(_fullScript(), message: 'Script completo copiado'),
                icon: const Icon(Icons.copy_all, size: 16, color: _accent),
                label: const Text('Copiar tudo', style: TextStyle(color: _accent)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: _accent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _sendWhatsApp,
                icon: const Icon(Icons.send, size: 16),
                label: const Text('Enviar no WhatsApp'),
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...blocks.map((b) => _buildScriptBlockCard(b)),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.center,
          child: TextButton(
            onPressed: () => _goTo(0),
            child: const Text('Editar dados', style: TextStyle(color: Colors.white38)),
          ),
        ),
      ],
    );
  }

  Widget _summaryField(String label, String value) {
    return SizedBox(
      width: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 9.5, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
          const SizedBox(height: 2),
          Text(
            value.isEmpty ? '—' : value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildScriptBlockCard(_ScriptBlock block) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(color: block.color, shape: BoxShape.circle),
              ),
              Expanded(
                child: Text(
                  block.title,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              IconButton(
                tooltip: 'Copiar bloco',
                onPressed: () => _copyText(block.text, message: '${block.title} copiado'),
                icon: const Icon(Icons.copy, size: 16, color: Colors.white54),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: Text(block.detail, style: const TextStyle(color: Colors.white38, fontSize: 11.5)),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(left: 16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white10),
            ),
            child: Text(block.text, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4)),
          ),
        ],
      ),
    );
  }
}
