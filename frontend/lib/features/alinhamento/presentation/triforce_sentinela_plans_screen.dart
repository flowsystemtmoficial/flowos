import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import 'aln_page_widgets.dart';

const Color _bgCard = Color(0xFF101218);
const Color _cyanAccent = Color(0xFF00E5FF);
const Color _emeraldAccent = Color(0xFF10B981);
const Color _purpleAccent = Color(0xFFA855F7);
const Color _amberAccent = Color(0xFFF59E0B);

class TriforceSentinelaPlansScreen extends ConsumerStatefulWidget {
  final String ecosystem;
  final String platformTitle;
  final Color accentColor;

  const TriforceSentinelaPlansScreen({
    super.key,
    this.ecosystem = 'guardian_tracker',
    this.platformTitle = 'Sentinela GPS',
    this.accentColor = _cyanAccent,
  });

  @override
  ConsumerState<TriforceSentinelaPlansScreen> createState() =>
      _TriforceSentinelaPlansScreenState();
}

class _TriforceSentinelaPlansScreenState
    extends ConsumerState<TriforceSentinelaPlansScreen> {
  String get _ecosystem => widget.ecosystem;

  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _inventoryItems = [];
  Map<String, dynamic> _rawConfig = {};
  int _activeClients = 0;

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TriforceSentinelaPlansScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ecosystem != widget.ecosystem) {
      _load();
    }
  }

  String get _scopeLabel => switch (_ecosystem) {
        'guardian_tracker' => 'Limite / Escopo de Veículos',
        'bioflow' => 'Limite / Escopo (BioSites & NFC)',
        'fitflow' => 'Limite / Escopo (Unidades & Alunos)',
        _ => 'Limite / Escopo do Plano',
      };

  String get _scopeHint => switch (_ecosystem) {
        'guardian_tracker' => 'Ex: 1 veículo ou Até 5 veículos',
        'bioflow' => 'Ex: 1 BioSite + 1 Plaquinha NFC',
        'fitflow' => 'Ex: 1 unidade · Até 150 alunos',
        _ => 'Ex: 1 unidade ou Usuários ilimitados',
      };

  String get _defaultScopeValue => switch (_ecosystem) {
        'guardian_tracker' => '1 veículo',
        'bioflow' => '1 BioSite + 1 Plaquinha NFC',
        'fitflow' => '1 unidade',
        _ => '1 unidade',
      };

  String get _setupLabel => switch (_ecosystem) {
        'guardian_tracker' => 'Adesão / Instalação (R\$)',
        'bioflow' => 'Implementação / Plaquinha (R\$)',
        _ => 'Adesão / Setup (R\$)',
      };

  String get _featuresHint => switch (_ecosystem) {
        'guardian_tracker' => 'Rastreamento 24h\nBloqueio remoto\nSuporte WhatsApp',
        'bioflow' => 'BioSite personalizado\nPlaquinha NFC inclusa\nAnalytics de cliques',
        'fitflow' => 'Gestão de alunos e cobranças\nPortal do aluno\nSuporte WhatsApp',
        _ => 'Acesso completo ao painel\nRelatórios em tempo real\nSuporte prioritário',
      };

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final results = await Future.wait([
        convex.query('system:getConfigByEcosystem', {'ecosystem': _ecosystem}),
        if (_ecosystem == 'fitflow')
          convex.query('organizations:list', {})
        else if (_ecosystem == 'guardian_tracker')
          convex.query('gt_clients:list', {})
        else
          convex.query('app_clients:list', {'limit': 200}).catchError((_) => <dynamic>[]),
        convex
            .query('platform_inventory:overview', {'platform': _ecosystem})
            .catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;

      final cfg = Map<String, dynamic>.from(results[0] as Map? ?? {});
      final clients = (results[1] as List? ?? []).whereType<Map>().toList();
      final invOverview = results[2] is Map
          ? Map<String, dynamic>.from(results[2] as Map)
          : <String, dynamic>{};
      final invItems = (invOverview['items'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final activeClients = _ecosystem == 'fitflow'
          ? clients.length
          : _ecosystem == 'guardian_tracker'
              ? clients
                  .where((c) => (c['status']?.toString() ?? 'active') == 'active')
                  .length
              : clients
                  .where((c) =>
                      (c['appFlavor'] ?? c['app_flavor'] ?? '')
                          .toString()
                          .toLowerCase()
                          .contains(_ecosystem.toLowerCase()))
                  .length;

      final dbMonthly = (cfg['monthlyPrice'] as num?)?.toDouble() ?? 40.0;
      final dbSetup = (cfg['setupFee'] as num?)?.toDouble() ?? 50.0;

      List<Map<String, dynamic>> parsedPlans = [];
      final rawJson = cfg['agendaOsFeatures']?.toString();
      if (rawJson != null && rawJson.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(rawJson);
          if (decoded is Map && decoded['plans'] is List) {
            parsedPlans = (decoded['plans'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
        } catch (_) {}
      }

      if (parsedPlans.isEmpty) {
        parsedPlans = _defaultSeedPlans(
          monthly: dbMonthly > 0 ? dbMonthly : 40.0,
          setup: dbSetup > 0 ? dbSetup : 50.0,
        );
      }

      setState(() {
        _rawConfig = cfg;
        _plans = parsedPlans;
        _inventoryItems = invItems;
        _activeClients = activeClients;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _defaultSeedPlans({
    required double monthly,
    required double setup,
  }) {
    if (_ecosystem == 'fitflow') {
      final baseMonthly = monthly > 0 ? monthly : 149.90;
      final baseSetup = setup > 0 ? setup : 299.00;
      return [
        {
          'id': 'fitflow_essencial',
          'name': 'Essencial CT',
          'subtitle': 'Gestão completa de alunos, treinos e check-in QR Code',
          'monthlyPrice': baseMonthly,
          'setupFee': baseSetup,
          'vehiclesLimit': '1 unidade (CT)',
          'isPopular': false,
          'isDefault': true,
          'active': true,
          'colorHex': '0xFF00E5FF',
          'features': [
            'Check-in de alunos via QR Code',
            'Controle de graduações e faixas',
            'Gestão financeira e mensalidades',
            'Acesso App Web e PWA',
          ],
        },
        {
          'id': 'fitflow_pro',
          'name': 'Pro Academia',
          'subtitle': 'Cobrança recorrente, contratos digitais e automações',
          'monthlyPrice': baseMonthly + 100.0,
          'setupFee': baseSetup,
          'vehiclesLimit': 'Até 3 unidades',
          'isPopular': true,
          'isDefault': false,
          'active': true,
          'colorHex': '0xFFA855F7',
          'features': [
            'Tudo do plano Essencial CT',
            'Contratos digitais assinados online',
            'Cobrança recorrente automática',
            'Relatórios avançados de retenção',
            'Suporte prioritário no WhatsApp',
          ],
        },
        {
          'id': 'fitflow_whitelabel',
          'name': 'Elite White Label',
          'subtitle': 'App próprio com marca, cores e APK exclusivo da academia',
          'monthlyPrice': baseMonthly + 250.0,
          'setupFee': baseSetup + 200.0,
          'vehiclesLimit': 'Unidades ilimitadas',
          'isPopular': false,
          'isDefault': false,
          'active': true,
          'colorHex': '0xFF10B981',
          'features': [
            'App Android (APK) e PWA White Label',
            'Domínio e branding personalizados',
            'Atualizações OTA dedicadas',
            'Atendimento comercial dedicado',
          ],
        },
      ];
    }

    if (_ecosystem == 'bioflow') {
      return [
        {
          'id': 'plan_bioflow_essencial',
          'name': 'BioSite Essencial',
          'subtitle': 'Página profissional com links e QR Code',
          'monthlyPrice': 29.90,
          'setupFee': 49.90,
          'vehiclesLimit': '1 BioSite + QR Code',
          'isPopular': false,
          'isDefault': true,
          'active': true,
          'colorHex': '0xFF00E5FF',
          'features': [
            'BioSite personalizado com sua marca',
            'Links ilimitados + botão WhatsApp direto',
            'Seção Conheça Nossa História',
            'QR Code em alta resolução para impressão',
          ],
        },
        {
          'id': 'plan_bioflow_pro',
          'name': 'BioFlow Pro + NFC',
          'subtitle': 'BioSite + Plaquinha NFC física de balcão',
          'monthlyPrice': 49.90,
          'setupFee': 79.90,
          'vehiclesLimit': '1 BioSite + 1 Plaquinha NFC',
          'isPopular': true,
          'isDefault': false,
          'active': true,
          'colorHex': '0xFFA855F7',
          'features': [
            'Tudo do plano Essencial',
            '1 Plaquinha NFC física configurada',
            'Estatísticas de visualizações, cliques e CTR',
            'Atualização instantânea sem trocar a placa',
          ],
        },
        {
          'id': 'plan_bioflow_multi',
          'name': 'Multi-Unidades',
          'subtitle': 'Ideal para redes, equipes e múltiplos balcões',
          'monthlyPrice': 119.90,
          'setupFee': 197.00,
          'vehiclesLimit': 'Até 5 BioSites + 5 Plaquinhas NFC',
          'isPopular': false,
          'isDefault': false,
          'active': true,
          'colorHex': '0xFF10B981',
          'features': [
            'Até 5 BioSites independentes',
            '5 Plaquinhas NFC personalizadas',
            'Painel unificado de métricas por unidade',
            'Suporte prioritário no WhatsApp',
          ],
        },
      ];
    }

    if (_ecosystem != 'guardian_tracker') {
      return [
        {
          'id': 'plan_${_ecosystem}_essencial',
          'name': 'Essencial',
          'subtitle': 'Operação completa para começar com agilidade',
          'monthlyPrice': monthly,
          'setupFee': setup,
          'vehiclesLimit': '1 unidade',
          'isPopular': false,
          'isDefault': true,
          'active': true,
          'colorHex': '0xFF00E5FF',
          'features': [
            'Acesso completo ao painel web e mobile',
            'Cadastro de clientes e operação diária',
            'Relatórios e métricas em tempo real',
            'Suporte via WhatsApp',
          ],
        },
        {
          'id': 'plan_${_ecosystem}_pro',
          'name': 'Profissional',
          'subtitle': 'Escala, automações e equipe expandida',
          'monthlyPrice': monthly + 49.0,
          'setupFee': setup,
          'vehiclesLimit': 'Até 5 usuários / unidades',
          'isPopular': true,
          'isDefault': false,
          'active': true,
          'colorHex': '0xFFA855F7',
          'features': [
            'Tudo do plano Essencial',
            'Múltiplos usuários e permissões',
            'Automações e cobranças integradas',
            'Suporte prioritário',
          ],
        },
      ];
    }

    return [
      {
        'id': 'plan_essencial',
        'name': 'Essencial',
        'subtitle': 'Proteção veicular 24h para motos e carros',
        'monthlyPrice': monthly,
        'setupFee': setup,
        'vehiclesLimit': '1 veículo',
        'isPopular': false,
        'isDefault': true,
        'active': true,
        'colorHex': '0xFF00E5FF',
        'features': [
          'Rastreamento GPS em tempo real',
          'Histórico de rotas (30 dias)',
          'Alertas de ignição e movimento',
          'Acesso App Android, iOS e Web',
        ],
      },
      {
        'id': 'plan_premium',
        'name': 'Premium',
        'subtitle': 'Controle total com bloqueio remoto e cercas',
        'monthlyPrice': monthly + 19.90,
        'setupFee': setup,
        'vehiclesLimit': '1 veículo',
        'isPopular': true,
        'isDefault': false,
        'active': true,
        'colorHex': '0xFFA855F7',
        'features': [
          'Tudo do plano Essencial',
          'Bloqueio e desbloqueio remoto',
          'Cercas virtuais ilimitadas',
          'Histórico de rotas (90 dias)',
          'Suporte prioritário no WhatsApp',
        ],
      },
      {
        'id': 'plan_frota',
        'name': 'Frota Empresarial',
        'subtitle': 'Gestão multi-veículos com telemetria avançada',
        'monthlyPrice': (monthly - 5.0).clamp(19.90, 999.0),
        'setupFee': (setup - 10.0).clamp(0.0, 999.0),
        'vehiclesLimit': '5+ veículos (por placa)',
        'isPopular': false,
        'isDefault': false,
        'active': true,
        'colorHex': '0xFF10B981',
        'features': [
          'Painel unificado de frota',
          'Relatórios de km rodado e paradas',
          'Alertas de velocidade em grupo',
          'Atendimento comercial dedicado',
        ],
      },
    ];
  }

  Future<void> _persistPlans({String? feedback}) async {
    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      final defaultPlan = _plans.firstWhere(
        (p) => p['isDefault'] == true,
        orElse: () => _plans.isNotEmpty ? _plans.first : {},
      );
      final defaultMonthly =
          (defaultPlan['monthlyPrice'] as num?)?.toDouble() ?? 40.0;
      final defaultSetup =
          (defaultPlan['setupFee'] as num?)?.toDouble() ?? 50.0;

      await convex.mutation('system:updateEcosystemVisuals', {
        'ecosystem': _ecosystem,
        'logoUrl': _rawConfig['logoUrl']?.toString() ?? '',
        'videoUrl': _rawConfig['videoUrl']?.toString() ?? '',
        'primaryColor': _rawConfig['primaryColor']?.toString() ?? '',
        'monthlyPrice': defaultMonthly,
        'setupFee': defaultSetup,
        'agendaOsFeatures': jsonEncode({'plans': _plans}),
      });
      if (!mounted) return;
      setState(() => _isSaving = false);
      if (feedback != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(feedback),
            backgroundColor: _emeraldAccent,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao salvar planos: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _setDefaultPlan(String id) {
    setState(() {
      for (final p in _plans) {
        p['isDefault'] = p['id'] == id;
      }
    });
    _persistPlans(feedback: 'Plano padrão atualizado e sincronizado!');
  }

  void _togglePlanActive(String id, bool value) {
    setState(() {
      for (final p in _plans) {
        if (p['id'] == id) p['active'] = value;
      }
    });
    _persistPlans(
      feedback: value ? 'Plano ativado.' : 'Plano pausado.',
    );
  }

  Future<void> _deletePlan(Map<String, dynamic> plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161922),
        title: const Text('Excluir plano?', style: TextStyle(color: Colors.white)),
        content: Text(
          'Remover "${plan['name']}" do catálogo do ${widget.platformTitle}?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _plans.removeWhere((p) => p['id'] == plan['id']);
    });
    await _persistPlans(feedback: 'Plano removido.');
  }

  Future<void> _openPlanEditor({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final subtitleCtrl = TextEditingController(
      text: existing?['subtitle']?.toString() ?? '',
    );
    final monthlyCtrl = TextEditingController(
      text: ((existing?['monthlyPrice'] as num?)?.toDouble() ?? 49.90)
          .toStringAsFixed(2),
    );
    final setupCtrl = TextEditingController(
      text: ((existing?['setupFee'] as num?)?.toDouble() ?? 50.0)
          .toStringAsFixed(2),
    );
    final vehiclesCtrl = TextEditingController(
      text: existing?['vehiclesLimit']?.toString() ?? _defaultScopeValue,
    );
    final featuresList = List<String>.from(existing?['features'] as List? ?? []);
    final featuresCtrl = TextEditingController(text: featuresList.join('\n'));
    final coverCtrl = TextEditingController(
      text: existing?['coverImageUrl']?.toString() ?? '',
    );

    bool isOneTime = existing?['billingType'] == 'one_time' ||
        (existing != null &&
            ((existing['monthlyPrice'] as num?)?.toDouble() ?? 0.0) <= 0.0 &&
            ((existing['setupFee'] as num?)?.toDouble() ?? 0.0) > 0.0);
    bool isPopular = existing?['isPopular'] == true;
    bool isDefault = existing?['isDefault'] == true;
    bool uploadingCover = false;
    String colorHex = existing?['colorHex']?.toString() ?? '0xFF00E5FF';

    final Map<String, double> selectedSupplies = {};
    for (final s in (existing?['linkedSupplies'] as List? ?? const [])) {
      if (s is Map && s['itemId'] != null) {
        selectedSupplies[s['itemId'].toString()] =
            (s['qty'] as num?)?.toDouble() ?? 1.0;
      }
    }

    final colorOptions = [
      ('0xFF00E5FF', 'Ciano', _cyanAccent),
      ('0xFFA855F7', 'Roxo', _purpleAccent),
      ('0xFF10B981', 'Esmeralda', _emeraldAccent),
      ('0xFFF59E0B', 'Âmbar', _amberAccent),
    ];

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final previewMonthly = isOneTime
                ? 0.0
                : (double.tryParse(monthlyCtrl.text.replaceAll(',', '.')) ?? 0.0);
            final previewSetup =
                double.tryParse(setupCtrl.text.replaceAll(',', '.')) ?? 0.0;
            final previewLtv = previewSetup + (previewMonthly * 12);

            double suppliesCost = 0.0;
            for (final entry in selectedSupplies.entries) {
              final item = _inventoryItems.cast<Map<String, dynamic>?>().firstWhere(
                    (it) => '${it?['_id'] ?? it?['id'] ?? ''}' == entry.key,
                    orElse: () => null,
                  );
              final unitCost = (item?['custo_unitario'] as num?)?.toDouble() ?? 0.0;
              suppliesCost += unitCost * entry.value;
            }
            final netMargin = (isOneTime ? previewSetup : previewLtv) - suppliesCost;

            return AlertDialog(
              backgroundColor: const Color(0xFF13161F),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
              ),
              title: Row(
                children: [
                  const Icon(Icons.workspace_premium_rounded, color: _cyanAccent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEdit ? 'Editar Plano' : 'Novo Plano · ${widget.platformTitle}',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 500,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _modalField(nameCtrl, 'Nome do Plano *', 'Ex: Google Reviews / Placa Física'),
                      const SizedBox(height: 10),
                      _modalField(
                        subtitleCtrl,
                        'Subtítulo / Proposta de valor',
                        'Ex: Plaquinha NFC configurada pronta para o balcão',
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Modelo de Cobrança',
                        style: GoogleFonts.inter(
                          color: Colors.white60,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Assinatura Mensal'),
                            selected: !isOneTime,
                            onSelected: (_) => setModalState(() => isOneTime = false),
                            selectedColor: _cyanAccent.withValues(alpha: 0.24),
                            backgroundColor: Colors.white.withValues(alpha: 0.05),
                            labelStyle: TextStyle(
                              color: !isOneTime ? _cyanAccent : Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          ChoiceChip(
                            label: const Text('Compra Única (sem mensalidade)'),
                            selected: isOneTime,
                            onSelected: (_) => setModalState(() {
                              isOneTime = true;
                              monthlyCtrl.text = '0.00';
                            }),
                            selectedColor: _amberAccent.withValues(alpha: 0.24),
                            backgroundColor: Colors.white.withValues(alpha: 0.05),
                            labelStyle: TextStyle(
                              color: isOneTime ? _amberAccent : Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (!isOneTime) ...[
                            Expanded(
                              child: _modalField(
                                monthlyCtrl,
                                'Mensalidade (R\$)',
                                '49.90',
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setModalState(() {}),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: _modalField(
                              setupCtrl,
                              isOneTime ? 'Valor da Compra (R\$)' : _setupLabel,
                              isOneTime ? '80.00' : '50.00',
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setModalState(() {}),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _modalField(
                        vehiclesCtrl,
                        _scopeLabel,
                        _scopeHint,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Imagem de Capa (opcional)',
                        style: GoogleFonts.inter(
                          color: Colors.white60,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (coverCtrl.text.trim().isNotEmpty) ...[
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(
                                coverCtrl.text.trim(),
                                height: 110,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  height: 70,
                                  color: Colors.white.withValues(alpha: 0.05),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'Prévia indisponível',
                                    style: TextStyle(color: Colors.white38, fontSize: 11),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: IconButton(
                                tooltip: 'Remover imagem',
                                onPressed: () => setModalState(() => coverCtrl.clear()),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black87,
                                  padding: const EdgeInsets.all(4),
                                  minimumSize: const Size(28, 28),
                                ),
                                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 15),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: _modalField(
                              coverCtrl,
                              'URL da imagem de capa',
                              'https://...',
                              onChanged: (_) => setModalState(() {}),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: uploadingCover
                                ? null
                                : () async {
                                    final picker = ImagePicker();
                                    final file = await picker.pickImage(
                                      source: ImageSource.gallery,
                                      imageQuality: 88,
                                    );
                                    if (file == null) return;
                                    setModalState(() => uploadingCover = true);
                                    try {
                                      final bytes = await file.readAsBytes();
                                      final prefs = await SharedPreferences.getInstance();
                                      final token = prefs.getString('auth_jwt_token') ?? '';
                                      final uploadedUrl = await ref
                                          .read(authServiceProvider)
                                          .uploadFile(
                                            token: token,
                                            fileBytes: bytes,
                                            filename: file.name,
                                          );
                                      setModalState(() {
                                        coverCtrl.text = uploadedUrl;
                                        uploadingCover = false;
                                      });
                                    } catch (e) {
                                      setModalState(() => uploadingCover = false);
                                      if (mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Erro no upload: $e'),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      }
                                    }
                                  },
                            icon: uploadingCover
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.upload_rounded, size: 16),
                            label: Text(uploadingCover ? 'Enviando...' : 'Enviar'),
                          ),
                        ],
                      ),
                      if (_inventoryItems.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Conectar Insumos do Estoque (${selectedSupplies.length})',
                          style: GoogleFonts.inter(
                            color: Colors.white60,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                          ),
                          child: Column(
                            children: [
                              for (final it in _inventoryItems)
                                Builder(
                                  builder: (_) {
                                    final id = '${it['_id'] ?? it['id']}';
                                    final checked = selectedSupplies.containsKey(id);
                                    final qty = selectedSupplies[id] ?? 1.0;
                                    final unitCost =
                                        (it['custo_unitario'] as num?)?.toDouble() ?? 0.0;
                                    final stockQty =
                                        (it['quantidade_atual'] as num?)?.toDouble() ?? 0.0;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 3),
                                      child: Row(
                                        children: [
                                          Checkbox(
                                            value: checked,
                                            activeColor: _emeraldAccent,
                                            onChanged: (v) {
                                              setModalState(() {
                                                if (v == true) {
                                                  selectedSupplies[id] = 1.0;
                                                } else {
                                                  selectedSupplies.remove(id);
                                                }
                                              });
                                            },
                                          ),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${it['nome'] ?? '-'}',
                                                  style: GoogleFonts.inter(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                Text(
                                                  'Saldo: ${stockQty.toStringAsFixed(0)} ${it['unidade'] ?? 'un'} · Custo R\$ ${unitCost.toStringAsFixed(2)}/un',
                                                  style: GoogleFonts.inter(
                                                    color: Colors.white54,
                                                    fontSize: 10.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (checked)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  onPressed: () {
                                                    setModalState(() {
                                                      if (qty <= 1) {
                                                        selectedSupplies.remove(id);
                                                      } else {
                                                        selectedSupplies[id] = qty - 1;
                                                      }
                                                    });
                                                  },
                                                  icon: const Icon(Icons.remove_circle_outline,
                                                      size: 17, color: Colors.white70),
                                                  visualDensity: VisualDensity.compact,
                                                ),
                                                Text(
                                                  qty.toStringAsFixed(0),
                                                  style: GoogleFonts.inter(
                                                    color: _emeraldAccent,
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                                IconButton(
                                                  onPressed: () => setModalState(
                                                    () => selectedSupplies[id] = qty + 1,
                                                  ),
                                                  icon: const Icon(Icons.add_circle_outline,
                                                      size: 17, color: _emeraldAccent),
                                                  visualDensity: VisualDensity.compact,
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      _modalField(
                        featuresCtrl,
                        'Benefícios inclusos (1 por linha)',
                        _featuresHint,
                        maxLines: 4,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Cor do Card',
                        style: GoogleFonts.inter(
                          color: Colors.white60,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: colorOptions.map((c) {
                          final sel = colorHex == c.$1;
                          return ChoiceChip(
                            label: Text(c.$2),
                            selected: sel,
                            onSelected: (_) => setModalState(() => colorHex = c.$1),
                            selectedColor: c.$3.withValues(alpha: 0.25),
                            backgroundColor: Colors.white.withValues(alpha: 0.05),
                            labelStyle: TextStyle(
                              color: sel ? c.$3 : Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: isPopular,
                        activeThumbColor: _purpleAccent,
                        onChanged: (v) => setModalState(() => isPopular = v),
                        title: const Text(
                          'Destacar como "Mais Popular"',
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: isDefault,
                        activeThumbColor: _cyanAccent,
                        onChanged: (v) => setModalState(() => isDefault = v),
                        title: const Text(
                          'Definir como plano padrão do app',
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _emeraldAccent.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _emeraldAccent.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          isOneTime
                              ? (suppliesCost > 0
                                  ? 'Compra única: R\$ ${previewSetup.toStringAsFixed(2)}  •  Insumos: R\$ ${suppliesCost.toStringAsFixed(2)}  •  Margem: R\$ ${netMargin.toStringAsFixed(2)}'
                                  : 'Compra única (sem mensalidade): R\$ ${previewSetup.toStringAsFixed(2)}')
                              : (suppliesCost > 0
                                  ? 'LTV 12m: R\$ ${previewLtv.toStringAsFixed(2)}  •  Custo insumos: R\$ ${suppliesCost.toStringAsFixed(2)}'
                                  : 'LTV estimado em 12 meses: R\$ ${previewLtv.toStringAsFixed(2)}'),
                          style: GoogleFonts.inter(
                            color: _emeraldAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (nameCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx, true);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _cyanAccent,
                    foregroundColor: Colors.black,
                  ),
                  child: const Text(
                    'Salvar Plano',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true) return;

    final monthly = isOneTime
        ? 0.0
        : (double.tryParse(monthlyCtrl.text.replaceAll(',', '.')) ?? 40.0);
    final setup = double.tryParse(setupCtrl.text.replaceAll(',', '.')) ?? 50.0;
    final features = featuresCtrl.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final linkedSuppliesPayload = <Map<String, dynamic>>[];
    for (final entry in selectedSupplies.entries) {
      final item = _inventoryItems.cast<Map<String, dynamic>?>().firstWhere(
            (it) => '${it?['_id'] ?? it?['id'] ?? ''}' == entry.key,
            orElse: () => null,
          );
      linkedSuppliesPayload.add({
        'itemId': entry.key,
        'name': item?['nome']?.toString() ?? 'Insumo',
        'qty': entry.value,
        'unitCost': (item?['custo_unitario'] as num?)?.toDouble() ?? 0.0,
        'unidade': item?['unidade']?.toString() ?? 'un',
      });
    }

    final newPlan = {
      'id': existing?['id'] ?? 'plan_${DateTime.now().millisecondsSinceEpoch}',
      'name': nameCtrl.text.trim(),
      'subtitle': subtitleCtrl.text.trim(),
      'billingType': isOneTime ? 'one_time' : 'recurring',
      'monthlyPrice': monthly,
      'setupFee': setup,
      'vehiclesLimit': vehiclesCtrl.text.trim(),
      'coverImageUrl': coverCtrl.text.trim(),
      'linkedSupplies': linkedSuppliesPayload,
      'isPopular': isPopular,
      'isDefault': isDefault,
      'active': existing?['active'] ?? true,
      'colorHex': colorHex,
      'features': features,
    };

    setState(() {
      if (isDefault) {
        for (final p in _plans) {
          p['isDefault'] = false;
        }
      }
      if (isEdit) {
        final idx = _plans.indexWhere((p) => p['id'] == existing['id']);
        if (idx >= 0) _plans[idx] = newPlan;
      } else {
        _plans.add(newPlan);
      }
    });

    await _persistPlans(
      feedback: isEdit ? 'Plano atualizado!' : 'Novo plano criado!',
    );
  }

  Widget _modalField(
    TextEditingController ctrl,
    String label,
    String hint, {
    int maxLines = 1,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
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
              padding: EdgeInsets.fromLTRB(
                isWide ? 24 : 14,
                isWide ? 18 : 10,
                isWide ? 24 : 14,
                isWide ? 20 : 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(isWide),
                  const SizedBox(height: 16),
                  if (_isLoading)
                    const Expanded(
                      child: Center(
                        child: CircularProgressIndicator(color: _cyanAccent),
                      ),
                    )
                  else if (_errorMessage != null)
                    Expanded(
                      child: Center(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    )
                  else ...[
                    _buildKpiStrip(isWide),
                    const SizedBox(height: 18),
                    Expanded(child: _buildPlansGrid(isWide)),
                  ],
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
                gradient: const LinearGradient(
                  colors: [_cyanAccent, _purpleAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Planos · ${widget.platformTitle}',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: isWide ? 20 : 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Configure mensalidades, adesões e benefícios dos planos',
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isSaving)
              const Padding(
                padding: EdgeInsets.only(right: 12),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: _cyanAccent),
                ),
              ),
            IconButton(
              onPressed: _load,
              tooltip: 'Recarregar',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.06),
              ),
              icon: const Icon(Icons.refresh_rounded, color: _cyanAccent, size: 20),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: () => _openPlanEditor(),
              style: ElevatedButton.styleFrom(
                backgroundColor: _cyanAccent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                'Novo Plano',
                style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiStrip(bool isWide) {
    final activePlans = _plans.where((p) => p['active'] != false).toList();
    final avgMonthly = activePlans.isEmpty
        ? 0.0
        : activePlans.fold<double>(
                0.0,
                (s, p) => s + ((p['monthlyPrice'] as num?)?.toDouble() ?? 0.0),
              ) /
            activePlans.length;
    final defaultPlan = _plans.firstWhere(
      (p) => p['isDefault'] == true,
      orElse: () => _plans.isNotEmpty ? _plans.first : {},
    );
    final defaultMonthly =
        (defaultPlan['monthlyPrice'] as num?)?.toDouble() ?? 40.0;
    final defaultSetup =
        (defaultPlan['setupFee'] as num?)?.toDouble() ?? 50.0;
    final estimatedMrr = _activeClients * defaultMonthly;

    final cards = [
      _PlanKpiCard(
        label: 'Planos Ativos',
        value: '${activePlans.length}/${_plans.length}',
        subtitle: 'Catálogo disponível',
        icon: Icons.layers_rounded,
        color: _cyanAccent,
      ),
      _PlanKpiCard(
        label: 'Ticket Médio Mensal',
        value: 'R\$ ${avgMonthly.toStringAsFixed(2)}',
        subtitle: 'Média dos planos ativos',
        icon: Icons.trending_up_rounded,
        color: _purpleAccent,
      ),
      _PlanKpiCard(
        label: 'Adesão Base',
        value: 'R\$ ${defaultSetup.toStringAsFixed(2)}',
        subtitle: 'Plano padrão: ${defaultPlan['name'] ?? '-'}',
        icon: Icons.build_circle_outlined,
        color: _amberAccent,
      ),
      _PlanKpiCard(
        label: 'MRR Base Estimado',
        value: 'R\$ ${estimatedMrr.toStringAsFixed(2)}',
        subtitle: '$_activeClients cliente(s) ativo(s)',
        icon: Icons.account_balance_wallet_rounded,
        color: _emeraldAccent,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 12),
          ],
        ],
      );
    }

    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 180, child: cards[i]),
      ),
    );
  }

  Widget _buildPlansGrid(bool isWide) {
    if (_plans.isEmpty) {
      return Center(
        child: Text(
          'Nenhum plano cadastrado. Clique em "Novo Plano".',
          style: GoogleFonts.inter(color: Colors.white54),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1200
            ? 3
            : constraints.maxWidth >= 760
                ? 2
                : 1;
        final cardWidth = (constraints.maxWidth - (cols - 1) * 16) / cols;

        return SingleChildScrollView(
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            children: _plans.map((plan) {
              return SizedBox(
                width: cardWidth,
                child: _PlanCard(
                  plan: plan,
                  onEdit: () => _openPlanEditor(existing: plan),
                  onDelete: () => _deletePlan(plan),
                  onSetDefault: () => _setDefaultPlan(plan['id'].toString()),
                  onToggleActive: (v) =>
                      _togglePlanActive(plan['id'].toString(), v),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class _PlanKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _PlanKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: color.withValues(alpha: 0.85),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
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

class _PlanCard extends StatelessWidget {
  final Map<String, dynamic> plan;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSetDefault;
  final ValueChanged<bool> onToggleActive;

  const _PlanCard({
    required this.plan,
    required this.onEdit,
    required this.onDelete,
    required this.onSetDefault,
    required this.onToggleActive,
  });

  Color _parseColor(dynamic hex) {
    final parsed = int.tryParse(hex?.toString() ?? '');
    return parsed != null ? Color(parsed) : _cyanAccent;
  }

  @override
  Widget build(BuildContext context) {
    final accent = _parseColor(plan['colorHex']);
    final isPopular = plan['isPopular'] == true;
    final isDefault = plan['isDefault'] == true;
    final isActive = plan['active'] != false;
    final monthly = (plan['monthlyPrice'] as num?)?.toDouble() ?? 0.0;
    final setup = (plan['setupFee'] as num?)?.toDouble() ?? 0.0;
    final isOneTime =
        plan['billingType'] == 'one_time' || (monthly <= 0 && setup > 0);
    final ltv12 = setup + (monthly * 12);
    final features = List<String>.from(plan['features'] as List? ?? []);
    final coverUrl = plan['coverImageUrl']?.toString().trim() ?? '';
    final linkedSupplies = (plan['linkedSupplies'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final suppliesCost = linkedSupplies.fold<double>(
      0.0,
      (sum, s) =>
          sum +
          ((s['qty'] as num?)?.toDouble() ?? 1.0) *
              ((s['unitCost'] as num?)?.toDouble() ?? 0.0),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: isActive ? 0.92 : 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (isPopular || isDefault ? accent : Colors.white)
              .withValues(alpha: isPopular || isDefault ? 0.65 : 0.1),
          width: isPopular ? 1.6 : 1,
        ),
        boxShadow: isPopular
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.14),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (coverUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                coverUrl,
                height: 120,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              if (isPopular)
                _pill('MAIS POPULAR', accent)
              else if (isDefault)
                _pill('PADRÃO DO APP', _emeraldAccent)
              else if (isOneTime)
                _pill('COMPRA ÚNICA', _amberAccent)
              else
                _pill(
                  plan['vehiclesLimit']?.toString() ?? '1 unidade',
                  Colors.white60,
                ),
              const Spacer(),
              Switch.adaptive(
                value: isActive,
                activeThumbColor: accent,
                onChanged: onToggleActive,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            plan['name']?.toString() ?? 'Plano',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          if ((plan['subtitle']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              plan['subtitle'].toString(),
              style: GoogleFonts.inter(color: Colors.white54, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'R\$ ${(isOneTime ? setup : monthly).toStringAsFixed(2)}',
                style: GoogleFonts.inter(
                  color: accent,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4, left: 4),
                child: Text(
                  isOneTime ? 'pagamento único' : '/mês',
                  style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isOneTime
                ? (suppliesCost > 0
                    ? 'Sem mensalidade  •  Insumos: R\$ ${suppliesCost.toStringAsFixed(2)}  •  Margem: R\$ ${(setup - suppliesCost).toStringAsFixed(2)}'
                    : 'Sem mensalidade  •  ${plan['vehiclesLimit'] ?? 'Compra única'}')
                : 'Adesão: R\$ ${setup.toStringAsFixed(2)}  •  LTV 12m: R\$ ${ltv12.toStringAsFixed(2)}',
            style: GoogleFonts.inter(color: Colors.white60, fontSize: 11.5),
          ),
          if (linkedSupplies.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in linkedSupplies)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _emeraldAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _emeraldAccent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      '📦 ${((s['qty'] as num?)?.toDouble() ?? 1.0).toStringAsFixed(0)}x ${s['name'] ?? 'Insumo'}',
                      style: GoogleFonts.inter(
                        color: _emeraldAccent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
          const SizedBox(height: 14),
          ...features.map(
            (f) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, size: 15, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      f,
                      style: GoogleFonts.inter(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onEdit,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.edit_rounded, size: 15),
                label: const Text('Editar', style: TextStyle(fontSize: 12)),
              ),
              if (!isDefault)
                OutlinedButton.icon(
                  onPressed: onSetDefault,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _emeraldAccent,
                    side: BorderSide(color: _emeraldAccent.withValues(alpha: 0.4)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.star_outline_rounded, size: 15),
                  label: const Text('Definir Padrão', style: TextStyle(fontSize: 12)),
                ),
              IconButton(
                onPressed: onDelete,
                tooltip: 'Excluir plano',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                  size: 19,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
