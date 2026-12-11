import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/flow_background.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF16161C);
const Color cardBgColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);
const Color accentColor = Color(0xFF45F245); // Verde neon para lucros
const Color costColor = Color(0xFFFF5252);   // Vermelho para custos
const Color primaryColor = Color(0xFFA855F7); // Roxo do FlowOS

class PricingModule {
  final String id;
  final String name;
  final String description;
  final double cost;
  final double basePrice;
  double price;
  bool isSelected;

  PricingModule({
    required this.id,
    required this.name,
    required this.description,
    required this.cost,
    required this.basePrice,
    required this.price,
    this.isSelected = false,
  });

  PricingModule copy() {
    return PricingModule(
      id: id,
      name: name,
      description: description,
      cost: cost,
      basePrice: basePrice,
      price: price,
      isSelected: isSelected,
    );
  }
}

class FlowOSPricingCalculatorScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;
  final bool embeddedInTriforce;

  const FlowOSPricingCalculatorScreen({
    super.key,
    required this.productId,
    this.productData,
    this.embeddedInTriforce = false,
  });

  @override
  ConsumerState<FlowOSPricingCalculatorScreen> createState() => _FlowOSPricingCalculatorScreenState();
}

class _FlowOSPricingCalculatorScreenState extends ConsumerState<FlowOSPricingCalculatorScreen> {
  final _clientNameController = TextEditingController(text: 'Cliente Exemplo');
  final _customModuleNameController = TextEditingController();
  final _customModuleCostController = TextEditingController();
  final _customModulePriceController = TextEditingController();

  String _clientSize = 'pequeno';
  String _selectedPackage = 'custom';

  double get _globalMarkup {
    switch (_clientSize) {
      case 'pequeno':
        return 1.0;
      case 'medio':
        return 1.3;
      case 'grande':
        return 1.6;
      default:
        return 1.0;
    }
  }

  List<PricingModule> _modules = [];

  final currencyFormat = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

  @override
  void initState() {
    super.initState();
    _resetModules();
  }

  void _resetModules() {
    setState(() {
      _modules = [
        PricingModule(
          id: 'gestao',
          name: 'Módulo de Gestão',
          description: 'Gestão completa de agendamentos, clientes, equipe e caixa básico.',
          cost: 0.00,
          basePrice: 99.90,
          price: 99.90,
          isSelected: true,
        ),
        PricingModule(
          id: 'whatsapp',
          name: 'Módulo de WhatsApp',
          description: 'Disparo de lembretes automáticos e mensagens integradas via API.',
          cost: 40.00,
          basePrice: 139.90,
          price: 139.90,
          isSelected: true,
        ),
        PricingModule(
          id: 'whitelabel',
          name: 'App do Cliente White-Label',
          description: 'Aplicativo próprio publicado nas lojas com a marca do cliente.',
          cost: 25.00,
          basePrice: 199.90,
          price: 199.90,
          isSelected: false,
        ),
        PricingModule(
          id: 'site',
          name: 'Site / Página Web do Cliente',
          description: 'Site institucional personalizado, responsivo e integrado com o sistema de agendamento.',
          cost: 3.33,
          basePrice: 89.90,
          price: 89.90,
          isSelected: false,
        ),
        PricingModule(
          id: 'financeiro',
          name: 'Módulo Financeiro & Cobrança',
          description: 'Controle de fluxo de caixa avançado, emissão de cobranças automáticas Pix/Boleto e conciliação.',
          cost: 0.00,
          basePrice: 79.90,
          price: 79.90,
          isSelected: false,
        ),
        PricingModule(
          id: 'suporte',
          name: 'Suporte Premium VIP',
          description: 'Suporte prioritário 24/7 com gerente de conta dedicado.',
          cost: 0.00,
          basePrice: 79.90,
          price: 79.90,
          isSelected: false,
        ),
      ];
      _clientSize = 'pequeno';
      _selectedPackage = 'custom';
    });
  }

  @override
  void dispose() {
    _clientNameController.dispose();
    _customModuleNameController.dispose();
    _customModuleCostController.dispose();
    _customModulePriceController.dispose();
    super.dispose();
  }

  void _addCustomModule() {
    final name = _customModuleNameController.text.trim();
    final cost = double.tryParse(_customModuleCostController.text.trim()) ?? 0.0;
    final price = double.tryParse(_customModulePriceController.text.trim()) ?? 0.0;

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, informe o nome do módulo customizado.'),
          backgroundColor: Colors.amber,
        ),
      );
      return;
    }

    setState(() {
      _modules.add(
        PricingModule(
          id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
          name: name,
          description: 'Módulo customizado adicionado pelo usuário.',
          cost: cost,
          basePrice: price,
          price: price * _globalMarkup,
          isSelected: true,
        ),
      );
      _selectedPackage = 'custom';
      _customModuleNameController.clear();
      _customModuleCostController.clear();
      _customModulePriceController.clear();
    });

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Módulo "$name" adicionado com sucesso!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _showAddCustomModuleDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F2833),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Colors.white10),
          ),
          title: Text(
            'Novo Módulo Customizado',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _customModuleNameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration(
                    label: 'Nome do Módulo',
                    hint: 'Ex: Integração NF-e',
                    icon: Icons.extension_outlined,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _customModuleCostController,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: 'Custo de Produção (R\$)',
                    hint: 'Ex: 15.00',
                    icon: Icons.money_off,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _customModulePriceController,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: _inputDecoration(
                    label: 'Preço Sugerido de Venda (R\$)',
                    hint: 'Ex: 45.00',
                    icon: Icons.monetization_on,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _customModuleNameController.clear();
                _customModuleCostController.clear();
                _customModulePriceController.clear();
                Navigator.pop(context);
              },
              child: const Text('CANCELAR', style: TextStyle(color: textSecondary)),
            ),
            ElevatedButton(
              onPressed: _addCustomModule,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('ADICIONAR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white70, fontSize: 12),
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white30),
      prefixIcon: Icon(icon, color: Colors.white38, size: 20),
      filled: true,
      fillColor: const Color(0xFF0B0C10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: primaryColor, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }

  void _updateClientMarkup(String size) {
    setState(() {
      _clientSize = size;
      for (var mod in _modules) {
        mod.price = mod.basePrice * _globalMarkup;
      }
    });
  }

  Widget _buildSizeTab(String size, String label, Color color) {
    final bool isSelected = _clientSize == size;
    return Expanded(
      child: GestureDetector(
        onTap: () => _updateClientMarkup(size),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? color.withValues(alpha: 0.3) : Colors.transparent,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? color : Colors.white60,
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  double _calculateSetupFee(List<PricingModule> selected) {
    if (selected.isEmpty) return 0.0;
    
    // Taxa base de onboarding (treinamento + ativação da conta)
    double baseSetup = 150.0;
    
    for (var m in selected) {
      if (m.id == 'whatsapp') {
        baseSetup += 100.0; // Instância de VPS e pairing
      } else if (m.id == 'whitelabel') {
        baseSetup += 450.0; // Compilação de APK/iOS e publicação
      } else if (m.id == 'site') {
        baseSetup += 150.0; // DNS e customização de layout
      } else if (m.id == 'financeiro') {
        baseSetup += 100.0; // Homologação de gateway de pagamentos
      }
    }
    
    // Aplica o markup do porte do cliente sobre a taxa de adesão
    return baseSetup * _globalMarkup;
  }

  void _selectPackage(String packageId) {
    setState(() {
      _selectedPackage = packageId;
      if (packageId == 'custom') return;

      // First, unselect everything
      for (var mod in _modules) {
        mod.isSelected = false;
      }

      switch (packageId) {
        case 'essencial':
          final mGestao = _modules.firstWhere((m) => m.id == 'gestao', orElse: () => _modules[0]);
          mGestao.isSelected = true;
          break;
        case 'pro':
          final mGestao = _modules.firstWhere((m) => m.id == 'gestao', orElse: () => _modules[0]);
          final mWhatsapp = _modules.firstWhere((m) => m.id == 'whatsapp', orElse: () => _modules[0]);
          final mSite = _modules.firstWhere((m) => m.id == 'site', orElse: () => _modules[0]);
          mGestao.isSelected = true;
          mWhatsapp.isSelected = true;
          mSite.isSelected = true;
          break;
        case 'elite':
          final mGestao = _modules.firstWhere((m) => m.id == 'gestao', orElse: () => _modules[0]);
          final mWhatsapp = _modules.firstWhere((m) => m.id == 'whatsapp', orElse: () => _modules[0]);
          final mWhitelabel = _modules.firstWhere((m) => m.id == 'whitelabel', orElse: () => _modules[0]);
          final mSite = _modules.firstWhere((m) => m.id == 'site', orElse: () => _modules[0]);
          final mFinanceiro = _modules.firstWhere((m) => m.id == 'financeiro', orElse: () => _modules[0]);
          
          mGestao.isSelected = true;
          mWhatsapp.isSelected = true;
          mWhitelabel.isSelected = true;
          mSite.isSelected = true;
          mFinanceiro.isSelected = true;
          break;
      }
    });
  }

  double _calculateTotalPrice(List<PricingModule> selected) {
    if (selected.isEmpty) return 0.0;
    if (_selectedPackage == 'essencial') {
      return 99.90 * _globalMarkup;
    } else if (_selectedPackage == 'pro') {
      return 199.90 * _globalMarkup;
    } else if (_selectedPackage == 'elite') {
      return 499.90 * _globalMarkup;
    } else {
      double sum = 0.0;
      for (var m in selected) {
        sum += m.price;
      }
      return sum;
    }
  }

  double _calculateTotalCost(List<PricingModule> selected) {
    double sum = 0.0;
    for (var m in selected) {
      sum += m.cost;
    }
    return sum;
  }

  void _showProposalDialog() {
    final selected = _modules.where((m) => m.isSelected).toList();
    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione pelo menos um módulo para gerar a proposta.'),
          backgroundColor: Colors.amber,
        ),
      );
      return;
    }

    final double totalCost = _calculateTotalCost(selected);
    final double totalPrice = _calculateTotalPrice(selected);
    final double setupFee = _calculateSetupFee(selected);
    final double profit = totalPrice - totalCost;
    final double marginPercent = totalPrice > 0 ? (profit / totalPrice) * 100 : 0;

    final String client = _clientNameController.text.trim();
    final String dateStr = DateFormat('dd/MM/yyyy').format(DateTime.now());

    final proposalText = StringBuffer();
    proposalText.writeln('📋 *PROPOSTA COMERCIAL - FLOWOS*');
    proposalText.writeln('👤 *Cliente:* $client');
    proposalText.writeln('📅 *Data:* $dateStr');
    proposalText.writeln('--------------------------------------------------');
    proposalText.writeln('Olá! Segue o detalhamento dos módulos selecionados para sua solução personalizada:\n');

    for (var m in selected) {
      proposalText.writeln('▪ *${m.name}*');
      proposalText.writeln('  _${m.description}_');
      if (_selectedPackage == 'custom') {
        proposalText.writeln('  Valor Mensal: ${currencyFormat.format(m.price)}\n');
      } else {
        proposalText.writeln('  _Incluso no plano_\n');
      }
    }

    proposalText.writeln('--------------------------------------------------');
    proposalText.writeln('🔑 *TAXA DE ADESÃO (SETUP):* ${currencyFormat.format(setupFee)} (Taxa Única)');
    proposalText.writeln('💰 *MENSALIDADE TOTAL:* ${currencyFormat.format(totalPrice)}/mês');
    proposalText.writeln('\nQualquer dúvida, estamos à disposição para alinhar os detalhes!');

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1F2833),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Colors.white10),
          ),
          title: Row(
            children: [
              const Icon(Icons.assignment_turned_in, color: accentColor),
              const SizedBox(width: 10),
              Text(
                'Proposta Gerada',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Cópia rápida para enviar via WhatsApp ou Email:',
                  style: TextStyle(color: textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Container(
                  constraints: const BoxConstraints(maxHeight: 250),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B0C10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      proposalText.toString(),
                      style: GoogleFonts.robotoMono(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Resumo Interno (FGA):',
                      style: GoogleFonts.inter(
                        color: Colors.amberAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Adesão: ${currencyFormat.format(setupFee)} | Mensalidade: ${currencyFormat.format(totalPrice)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'Custo Interno: ${currencyFormat.format(totalCost)} | Margem de Lucro: ${marginPercent.toStringAsFixed(1)}%',
                  style: const TextStyle(color: textSecondary, fontSize: 11),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('FECHAR', style: TextStyle(color: textSecondary)),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: proposalText.toString()));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Proposta copiada para a área de transferência!'),
                    backgroundColor: Colors.green,
                  ),
                );
              },
              icon: const Icon(Icons.copy, color: Colors.black, size: 18),
              label: const Text(
                'COPIAR PROPOSTA',
                style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String productName = widget.productData?['name'] ?? 'Produto';
    final Color prodColor = widget.productData?['color'] ?? primaryColor;

    // Cálculos gerais
    final selectedModules = _modules.where((m) => m.isSelected).toList();
    final double totalCost = _calculateTotalCost(selectedModules);
    final double totalPrice = _calculateTotalPrice(selectedModules);

    final double setupFee = _calculateSetupFee(selectedModules);
    final double totalProfit = totalPrice - totalCost;
    final double overallMargin = totalPrice > 0 ? (totalProfit / totalPrice) * 100 : 0.0;

    // Cor dinâmica da margem
    Color marginStatusColor;
    if (overallMargin >= 60) {
      marginStatusColor = accentColor; // Alta lucratividade (verde)
    } else if (overallMargin >= 30) {
      marginStatusColor = Colors.orangeAccent; // Moderada (laranja)
    } else {
      marginStatusColor = costColor; // Baixa / Prejuízo (vermelho)
    }

    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWide = screenWidth >= 1000;

    final scaffold = Scaffold(
      backgroundColor: widget.embeddedInTriforce ? scaffoldBgColor : Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: !widget.embeddedInTriforce,
        iconTheme: const IconThemeData(color: Colors.white),
          title: Text(
            'Calculadora: $productName',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white70),
              tooltip: 'Resetar Valores',
              onPressed: _resetModules,
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildClientConfigCard(prodColor),
                              const SizedBox(height: 20),
                              _buildPackageSelector(prodColor),
                              const SizedBox(height: 20),
                              _buildModulesHeader(),
                              const SizedBox(height: 12),
                              _buildModulesList(prodColor),
                              const SizedBox(height: 80), // Espaço inferior
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 2,
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildSummaryPanel(totalCost, totalPrice, totalProfit, overallMargin, marginStatusColor, setupFee),
                              const SizedBox(height: 20),
                              _buildActionButtons(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildClientConfigCard(prodColor),
                        const SizedBox(height: 24),
                        _buildPackageSelector(prodColor),
                        const SizedBox(height: 24),
                        _buildSummaryPanel(totalCost, totalPrice, totalProfit, overallMargin, marginStatusColor, setupFee),
                        const SizedBox(height: 24),
                        _buildModulesHeader(),
                        const SizedBox(height: 12),
                        _buildModulesList(prodColor),
                        const SizedBox(height: 24),
                        _buildActionButtons(),
                        const SizedBox(height: 48),
                      ],
                    ),
                  ),
          ),
        ),
    );
    if (widget.embeddedInTriforce) return scaffold;
    return FlowBackground(child: scaffold);
  }

  Widget _buildClientConfigCard(Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.business_center, color: color, size: 22),
              const SizedBox(width: 10),
              Text(
                'Identificação & Markup',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _clientNameController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'Nome do Cliente / Empresa',
                    labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
                    hintText: 'Ex: Barbearia do João',
                    hintStyle: const TextStyle(color: Colors.white30),
                    filled: true,
                    fillColor: const Color(0xFF0B0C10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white10),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Colors.white10),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: color, width: 1.5),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Porte do Cliente (Markup):',
                      style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 40,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0C10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Row(
                        children: [
                          _buildSizeTab('pequeno', 'Pequeno (1.0x)', color),
                          _buildSizeTab('medio', 'Médio (1.3x)', color),
                          _buildSizeTab('grande', 'Grande (1.6x)', color),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPackageSelector(Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: color, size: 22),
              const SizedBox(width: 10),
              Text(
                'Planos & Pacotes Fechados',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 600;
              return isNarrow
                  ? Column(
                      children: [
                        _buildPackageCard('custom', 'Customizado', 'Seleção livre de módulos', 'Sumarizado', color),
                        const SizedBox(height: 10),
                        _buildPackageCard('essencial', 'Essencial', 'Módulo de Gestão básico', 'R\$ 99,90/mês', color),
                        const SizedBox(height: 10),
                        _buildPackageCard('pro', 'Plano Pro', 'Gestão + Whats + Site', 'R\$ 199,90/mês', color, isPopular: true),
                        const SizedBox(height: 10),
                        _buildPackageCard('elite', 'Plano Elite', 'Completo (Gestão, WL, Site, Fin.)', 'R\$ 499,90/mês', color),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: _buildPackageCard('custom', 'Customizado', 'Seleção livre', 'Sumarizado', color)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildPackageCard('essencial', 'Essencial', 'Gestão básica', 'R\$ 99,90/mês', color)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildPackageCard('pro', 'Plano Pro', 'Gestão + Whats + Site', 'R\$ 199,90/mês', color, isPopular: true)),
                        const SizedBox(width: 10),
                        Expanded(child: _buildPackageCard('elite', 'Plano Elite', 'Tudo Incluso', 'R\$ 499,90/mês', color)),
                      ],
                    );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPackageCard(String packageId, String title, String subtitle, String priceStr, Color color, {bool isPopular = false}) {
    final bool isSelected = _selectedPackage == packageId;
    return GestureDetector(
      onTap: () => _selectPackage(packageId),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected 
              ? color.withValues(alpha: 0.12) 
              : const Color(0xFF0B0C10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected 
                ? color 
                : (isPopular ? color.withValues(alpha: 0.3) : Colors.white10),
            width: isSelected ? 1.8 : 1.0,
          ),
          boxShadow: isSelected
              ? [BoxShadow(color: color.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(0, 4))]
              : null,
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 10.5,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Text(
                  priceStr,
                  style: GoogleFonts.robotoMono(
                    color: isSelected ? color : Colors.white70,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            if (isPopular)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'POPULAR',
                    style: TextStyle(color: Colors.black, fontSize: 7.5, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildModulesHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(Icons.widgets_outlined, color: textSecondary, size: 20),
            const SizedBox(width: 8),
            Text(
              'Selecione e Ajuste os Módulos',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        ElevatedButton.icon(
          onPressed: _showAddCustomModuleDialog,
          icon: const Icon(Icons.add, color: Colors.black, size: 18),
          label: const Text(
            'ADICIONAR MÓDULO',
            style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.amberAccent,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModulesList(Color color) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _modules.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final mod = _modules[index];
        final double modProfit = mod.price - mod.cost;
        final double modMargin = mod.price > 0 ? (modProfit / mod.price) * 100 : 0;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: mod.isSelected
                ? cardBgColor.withValues(alpha: 0.6)
                : surfaceColor.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: mod.isSelected
                  ? color.withValues(alpha: 0.4)
                  : Colors.white.withValues(alpha: 0.05),
              width: mod.isSelected ? 1.5 : 1.0,
            ),
            boxShadow: mod.isSelected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    )
                  ]
                : [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: mod.isSelected,
                    activeColor: color,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    onChanged: (val) {
                      setState(() {
                        mod.isSelected = val ?? false;
                        _selectedPackage = 'custom';
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              mod.name,
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            if (mod.id.startsWith('custom_')) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.amberAccent.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.4), width: 0.8),
                                ),
                                child: const Text(
                                  'CUSTOM',
                                  style: TextStyle(color: Colors.amberAccent, fontSize: 8, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          mod.description,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (mod.id.startsWith('custom_'))
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: costColor, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        setState(() {
                          _modules.removeAt(index);
                          _selectedPackage = 'custom';
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0C10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CUSTO INTERNO',
                            style: TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            currencyFormat.format(mod.cost),
                            style: GoogleFonts.robotoMono(
                              color: costColor,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0C10),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PREÇO DE VENDA',
                            style: TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            currencyFormat.format(mod.price),
                            style: GoogleFonts.robotoMono(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0C10),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: modMargin >= 50
                            ? accentColor.withValues(alpha: 0.15)
                            : modMargin >= 20
                                ? Colors.orangeAccent.withValues(alpha: 0.15)
                                : costColor.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'MARGEM',
                          style: TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${modMargin.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: modMargin >= 50
                                ? accentColor
                                : modMargin >= 20
                                    ? Colors.orangeAccent
                                    : costColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryPanel(
    double totalCost,
    double totalPrice,
    double totalProfit,
    double overallMargin,
    Color marginStatusColor,
    double setupFee,
  ) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'RESUMO FINANCEIRO',
            style: GoogleFonts.inter(
              color: primaryColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          _buildSummaryRow(
            label: 'Custo Total de Produção',
            value: totalCost,
            color: costColor,
            icon: Icons.money_off_rounded,
          ),
          const SizedBox(height: 12),
          _buildSummaryRow(
            label: 'Taxa de Adesão Sugerida (Setup)',
            value: setupFee,
            color: Colors.cyanAccent,
            icon: Icons.vpn_key_rounded,
            isBold: true,
          ),
          const SizedBox(height: 12),
          _buildSummaryRow(
            label: 'Mensalidade Total Cobrada',
            value: totalPrice,
            color: Colors.white,
            icon: Icons.monetization_on_rounded,
            isBold: true,
          ),
          const SizedBox(height: 16),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 16),
          _buildSummaryRow(
            label: 'Lucro Líquido Projetado (Mensal)',
            value: totalProfit,
            color: accentColor,
            icon: Icons.trending_up_rounded,
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0C10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: marginStatusColor.withValues(alpha: 0.15), width: 1),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Margem de Lucro Geral:',
                      style: TextStyle(color: textSecondary, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${overallMargin.toStringAsFixed(1)}%',
                      style: TextStyle(
                        color: marginStatusColor,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: overallMargin > 0 ? (overallMargin / 100).clamp(0.0, 1.0) : 0.0,
                    minHeight: 8,
                    backgroundColor: Colors.white10,
                    color: marginStatusColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  overallMargin >= 60
                      ? 'Excelente rentabilidade! Margem saudável.'
                      : overallMargin >= 30
                          ? 'Lucratividade média. Aceitável.'
                          : 'Atenção: Margem baixa. Considere aumentar os preços.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: marginStatusColor.withValues(alpha: 0.85),
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow({
    required String label,
    required double value,
    required Color color,
    required IconData icon,
    bool isBold = false,
  }) {
    return Row(
      children: [
        Icon(icon, color: color.withValues(alpha: 0.7), size: 18),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            color: isBold ? textPrimary : textSecondary,
            fontSize: isBold ? 14 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        const Spacer(),
        Text(
          currencyFormat.format(value),
          style: GoogleFonts.robotoMono(
            color: color,
            fontSize: isBold ? 18 : 15,
            fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
          ),
        ),
      ],
    );
  }

  void _copyPricingAsMarkdown() {
    final selected = _modules.where((m) => m.isSelected).toList();
    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecione pelo menos um módulo para copiar a precificação.'),
          backgroundColor: Colors.amber,
        ),
      );
      return;
    }

    final double totalPrice = _calculateTotalPrice(selected);

    final double setupFee = _calculateSetupFee(selected);
    final String client = _clientNameController.text.trim().isEmpty 
        ? 'Cliente Exemplo' 
        : _clientNameController.text.trim();
    final String dateStr = DateFormat('dd/MM/yyyy').format(DateTime.now());

    final markdown = StringBuffer();
    markdown.writeln('# 📋 Proposta Comercial - FlowOS');
    markdown.writeln('**Cliente:** $client');
    
    String planName = 'Personalizado / Customizado';
    if (_selectedPackage == 'essencial') {
      planName = 'Plano Essencial';
    } else if (_selectedPackage == 'pro') {
      planName = 'Plano Pro';
    } else if (_selectedPackage == 'elite') {
      planName = 'Plano Elite';
    }
    markdown.writeln('**Plano Selecionado:** $planName');
    markdown.writeln('**Data:** $dateStr');
    markdown.writeln();
    markdown.writeln('---');
    markdown.writeln();
    markdown.writeln('## 📦 Detalhamento dos Módulos Selecionados');
    markdown.writeln();
    markdown.writeln('| Módulo | Descrição | Valor Mensal |');
    markdown.writeln('| :--- | :--- | :---: |');

    for (var m in selected) {
      final priceStr = _selectedPackage == 'custom' 
          ? currencyFormat.format(m.price) 
          : 'Incluso no plano';
      markdown.writeln('| **${m.name}** | ${m.description} | $priceStr |');
    }

    markdown.writeln();
    markdown.writeln('---');
    markdown.writeln();
    markdown.writeln('### 💰 Resumo Financeiro');
    if (_selectedPackage != 'custom') {
      markdown.writeln('* **Plano Contratado:** $planName');
    }
    markdown.writeln('* **Taxa de Adesão (Setup):** ${currencyFormat.format(setupFee)} (Taxa Única)');
    markdown.writeln('* **Mensalidade Total:** ${currencyFormat.format(totalPrice)}/mês');

    Clipboard.setData(ClipboardData(text: markdown.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Precificação em Markdown copiada para a área de transferência!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Widget _buildActionButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _showProposalDialog,
            icon: const Icon(Icons.description, color: Colors.black, size: 20),
            label: const Text(
              'GERAR PROPOSTA COMERCIAL',
              style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            onPressed: _copyPricingAsMarkdown,
            icon: const Icon(Icons.copy_all, color: Colors.white, size: 18),
            label: const Text(
              'COPIAR EM MARKDOWN',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1F2833),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Colors.white10),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back, color: textSecondary, size: 18),
            label: const Text(
              'VOLTAR AOS DETALHES',
              style: TextStyle(color: textSecondary, fontWeight: FontWeight.bold, fontSize: 12),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.white10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
