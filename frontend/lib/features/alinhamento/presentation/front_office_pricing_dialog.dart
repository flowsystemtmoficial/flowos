import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';

Future<void> openFrontOfficePricing(
  BuildContext context, {
  required BizInfra infra,
  VoidCallback? onApplied,
}) =>
    showDialog(
      context: context,
      builder: (_) => FrontOfficePricingDialog(
        infra: infra,
        onApplied: onApplied,
      ),
    );

enum PricingModelType {
  projeto(
    id: 'projeto',
    nome: 'Projeto',
    tag: 'ENTRADA',
    cor: Color(0xFFF59E0B),
    icon: Icons.handyman_rounded,
    comoFunciona: 'Cliente paga a implantação e pronto. De R\$ 5 mil a R\$ 30 mil.',
    oQueVoceGanha: 'Caixa rápido, sem compromisso longo.',
    oQueCusta: 'Você recomeça do zero todo mês.',
  ),
  setupRecorrencia(
    id: 'setup_recorrencia',
    nome: 'Setup mais recorrência',
    tag: 'O MAIS COMUM PARA COMEÇAR',
    cor: Color(0xFF00E5FF),
    icon: Icons.layers_rounded,
    comoFunciona: 'R\$ 10 mil de implantação e R\$ 3 mil por mês.',
    oQueVoceGanha: 'Caixa hoje e previsibilidade amanhã.',
    oQueCusta: 'Exige entrega padronizada para não virar prejuízo.',
  ),
  recorrenciaPura(
    id: 'recorrencia_pura',
    nome: 'Recorrência pura',
    tag: 'ALVO',
    cor: Color(0xFF10B981),
    icon: Icons.all_inclusive_rounded,
    comoFunciona: 'A implantação vira parte da oferta. O cliente paga só a mensalidade.',
    oQueVoceGanha: 'Valor de carteira muito maior.',
    oQueCusta: 'Caixa menor no começo, capital de giro seu.',
  ),
  fixoPerformance(
    id: 'fixo_performance',
    nome: 'Fixo mais performance',
    tag: 'AVANÇADO',
    cor: Color(0xFFA78BFA),
    icon: Icons.trending_up_rounded,
    comoFunciona: 'R\$ 3 mil por mês mais percentual do resultado.',
    oQueVoceGanha: 'Alinhamento total com o cliente.',
    oQueCusta: 'Só funciona se você controlar a variável.',
  );

  final String id;
  final String nome;
  final String tag;
  final Color cor;
  final IconData icon;
  final String comoFunciona;
  final String oQueVoceGanha;
  final String oQueCusta;

  const PricingModelType({
    required this.id,
    required this.nome,
    required this.tag,
    required this.cor,
    required this.icon,
    required this.comoFunciona,
    required this.oQueVoceGanha,
    required this.oQueCusta,
  });

  static PricingModelType fromId(String id) {
    for (final m in PricingModelType.values) {
      if (m.id == id) return m;
    }
    return PricingModelType.setupRecorrencia;
  }
}

class FrontOfficePricingDialog extends ConsumerStatefulWidget {
  final BizInfra infra;
  final VoidCallback? onApplied;

  const FrontOfficePricingDialog({
    super.key,
    required this.infra,
    this.onApplied,
  });

  @override
  ConsumerState<FrontOfficePricingDialog> createState() =>
      _FrontOfficePricingDialogState();
}

class _FrontOfficePricingDialogState
    extends ConsumerState<FrontOfficePricingDialog> {
  late PricingModelType _selectedModel;
  late double _setup;
  late double _monthly;
  late double _feePercent;
  late TextEditingController _metricCtrl;
  int _targetClients = 12; // entre 10 e 15
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final currentSetup = widget.infra.commercial.setup;
    final currentMonthly = widget.infra.commercial.monthly;
    final currentFee = widget.infra.commercial.feePercent;
    final currentModelId = widget.infra.commercial.pricingModel;

    _setup = currentSetup;
    _monthly = currentMonthly;
    _feePercent = currentFee;

    if (currentModelId.isNotEmpty) {
      _selectedModel = PricingModelType.fromId(currentModelId);
    } else {
      if (currentSetup > 0 && currentMonthly > 0) {
        _selectedModel = PricingModelType.setupRecorrencia;
      } else if (currentSetup > 0) {
        _selectedModel = PricingModelType.projeto;
      } else if (currentMonthly > 0 && currentFee > 0) {
        _selectedModel = PricingModelType.fixoPerformance;
      } else if (currentMonthly > 0) {
        _selectedModel = PricingModelType.recorrenciaPura;
      } else {
        _selectedModel = PricingModelType.setupRecorrencia;
      }
    }

    _applyModelDefaultsIfEmpty();

    _metricCtrl = TextEditingController(
      text: widget.infra.commercial.growth['metric']?.isNotEmpty == true
          ? widget.infra.commercial.growth['metric']!
          : 'Receita incremental gerada pelos canais da infraestrutura',
    );
  }

  @override
  void dispose() {
    _metricCtrl.dispose();
    super.dispose();
  }

  void _applyModelDefaultsIfEmpty() {
    switch (_selectedModel) {
      case PricingModelType.projeto:
        if (_setup <= 0) _setup = 15000;
        _monthly = 0;
        _feePercent = 0;
        break;
      case PricingModelType.setupRecorrencia:
        if (_setup <= 0) _setup = 10000;
        if (_monthly <= 0) _monthly = 3000;
        _feePercent = 0;
        break;
      case PricingModelType.recorrenciaPura:
        _setup = 0;
        if (_monthly <= 0) _monthly = 4000;
        _feePercent = 0;
        break;
      case PricingModelType.fixoPerformance:
        _setup = 0;
        if (_monthly <= 0) _monthly = 3000;
        if (_feePercent <= 0) _feePercent = 10;
        break;
    }
  }

  void _selectModel(PricingModelType model) {
    setState(() {
      _selectedModel = model;
      _applyModelDefaultsIfEmpty();
    });
  }

  String _formatMoney(double val) {
    final rounded = val.round();
    final str = rounded.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
    return 'R\$ $str';
  }

  Future<void> _applyToCommercial() async {
    setState(() => _saving = true);
    final repo = ref.read(businessRepositoryProvider);

    try {
      final updatedCommercial = {
        'pricing_model': _selectedModel.id,
        'setup': _setup,
        'monthly': _monthly,
        'fee_percent': _selectedModel == PricingModelType.fixoPerformance ? _feePercent : 0.0,
        'growth_goal':
            'Modelo ${_selectedModel.nome.toUpperCase()} (${_selectedModel.tag}): Setup ${_formatMoney(_setup)} + Recorrência ${_formatMoney(_monthly)}/mês${_feePercent > 0 ? " + ${_feePercent.toStringAsFixed(0)}% performance" : ""}. Como funciona: ${_selectedModel.comoFunciona}',
        'scope': 'Infraestrutura comercial e inteligência operacional.',
        'metric': _selectedModel == PricingModelType.fixoPerformance
            ? _metricCtrl.text.trim()
            : 'Métrica de entrega e sustentação de infraestrutura.',
        'baseline': 'Linha de base inicial do cliente.',
        'fee_basis': 'Faturamento ou resultado monitorado na infra.',
        'measurement': 'Métricas e relatórios consolidados no backoffice.',
        'settlement_period': 'Mensal',
      };

      await repo.salvar('infrastructure', {
        'id': widget.infra.id,
        'name': widget.infra.name,
        'client': widget.infra.client,
        'environment': widget.infra.environment,
        'status': widget.infra.status,
        'description': widget.infra.description,
        'commercial': updatedCommercial,
      });

      ref.invalidate(businessProvider);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: _selectedModel.cor,
            content: Text(
              'Modelo ${_selectedModel.nome} aplicado com sucesso! Setup: ${_formatMoney(_setup)} · Mensal: ${_formatMoney(_monthly)}/mês',
              style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
            ),
          ),
        );
        widget.onApplied?.call();
      }
    } catch (e) {
      if (mounted) avisoBiz(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final setup = _setup;
    final mrrPerClient = _monthly;

    final totalSetup10 = setup * 10;
    final totalMrr10 = mrrPerClient * 10;
    final totalAnnual10 = totalSetup10 + (totalMrr10 * 12);

    final totalSetup15 = setup * 15;
    final totalMrr15 = mrrPerClient * 15;
    final totalAnnual15 = totalSetup15 + (totalMrr15 * 12);

    final totalSetupSelected = setup * _targetClients;
    final totalMrrSelected = mrrPerClient * _targetClients;
    final totalAnnualSelected = totalSetupSelected + (totalMrrSelected * 12);

    final cor = _selectedModel.cor;

    return Dialog(
      backgroundColor: kAlnSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 900),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.price_change_rounded,
                      color: cor,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Precificação da Infraestrutura · ${widget.infra.name}',
                          style: alnText(17.5, weight: FontWeight.w900),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Escolha entre os 4 modelos estratégicos de monetização e configure seus parâmetros.',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: kAlnTextSec),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 16),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // SELETOR DOS 4 MODELOS
                      Text(
                        'ESCOLHA O MODELO DE PRECIFICAÇÃO DA INFRAESTRUTURA',
                        style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 10),

                      LayoutBuilder(
                        builder: (context, constraints) {
                          final isWide = constraints.maxWidth >= 720;
                          return isWide
                              ? Row(
                                  children: [
                                    for (final model in PricingModelType.values)
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          child: _buildModelSelectorCard(model),
                                        ),
                                      ),
                                  ],
                                )
                              : Column(
                                  children: [
                                    for (final model in PricingModelType.values)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: _buildModelSelectorCard(model),
                                      ),
                                  ],
                                );
                        },
                      ),
                      const SizedBox(height: 20),

                      // QUADRO COMPARATIVO DO MODELO SELECIONADO:
                      // COMO FUNCIONA / O QUE VOCÊ GANHA / O QUE CUSTA
                      _buildModelDeepDive(cor),
                      const SizedBox(height: 20),

                      // SEÇÃO DE CONFIGURAÇÃO DOS VALORES
                      Text(
                        'CONFIGURAR VALORES DESTE MODELO',
                        style: alnText(11.5, weight: FontWeight.w800, color: cor),
                      ),
                      const SizedBox(height: 10),

                      _buildInputsForSelectedModel(cor),
                      const SizedBox(height: 20),

                      // SIMULADOR DE ESCALA DE CLIENTES (10 A 15)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: cor.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.hub_rounded, color: cor, size: 22),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'SIMULADOR DE CARTEIRA E ESCALA (10 A 15 CLIENTES)',
                                    style: alnText(12.5,
                                        weight: FontWeight.w900,
                                        color: cor),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: cor.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: cor.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    '$_targetClients clientes',
                                    style: alnText(12,
                                        weight: FontWeight.w800,
                                        color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Slider(
                              value: _targetClients.toDouble(),
                              min: 10,
                              max: 15,
                              divisions: 5,
                              activeColor: cor,
                              inactiveColor: Colors.white12,
                              onChanged: (v) =>
                                  setState(() => _targetClients = v.round()),
                            ),
                            const SizedBox(height: 8),

                            // Cards de Simulação (10 vs 15 vs Selecionado)
                            LayoutBuilder(
                              builder: (context, c) {
                                final isWide = c.maxWidth >= 600;
                                final cards = [
                                  _EscalaCard(
                                    title: '10 Clientes (Piso)',
                                    setupTotal: totalSetup10,
                                    mrrTotal: totalMrr10,
                                    annualTotal: totalAnnual10,
                                    cor: cor,
                                    isSelected: _targetClients == 10,
                                  ),
                                  _EscalaCard(
                                    title: '$_targetClients Clientes (Simulação)',
                                    setupTotal: totalSetupSelected,
                                    mrrTotal: totalMrrSelected,
                                    annualTotal: totalAnnualSelected,
                                    cor: cor,
                                    isSelected: true,
                                    isHighlight: true,
                                  ),
                                  _EscalaCard(
                                    title: '15 Clientes (Meta)',
                                    setupTotal: totalSetup15,
                                    mrrTotal: totalMrr15,
                                    annualTotal: totalAnnual15,
                                    cor: cor,
                                    isSelected: _targetClients == 15,
                                  ),
                                ];
                                return isWide
                                    ? Row(
                                        children: [
                                          for (final card in cards)
                                            Expanded(
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                                child: card,
                                              ),
                                            ),
                                        ],
                                      )
                                    : Column(
                                        children: [
                                          for (final card in cards)
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: 8),
                                              child: card,
                                            ),
                                        ],
                                      );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 16),

              // Botões de Ação
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text('Fechar', style: alnText(13, color: kAlnTextSec)),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: cor,
                      foregroundColor: const Color(0xFF0F172A),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    onPressed: _saving ? null : _applyToCommercial,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Color(0xFF0F172A)),
                          )
                        : const Icon(Icons.check_circle_rounded, size: 18),
                    label: Text(
                      _saving
                          ? 'Salvando…'
                          : 'Aplicar Modelo ${_selectedModel.nome} na Infra',
                      style: alnText(13, weight: FontWeight.w800, color: const Color(0xFF0F172A)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Card do Seletor de Modelo no Topo
  Widget _buildModelSelectorCard(PricingModelType model) {
    final isSelected = _selectedModel == model;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _selectModel(model),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? model.cor.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? model.cor : Colors.white12,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(model.icon, size: 16, color: isSelected ? model.cor : kAlnTextSec),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: model.cor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: model.cor.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    model.tag,
                    style: alnText(9, weight: FontWeight.w800, color: model.cor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              model.nome,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: alnText(
                13,
                weight: isSelected ? FontWeight.w900 : FontWeight.w700,
                color: isSelected ? Colors.white : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Quadro Comparativo: Como Funciona / O Que Você Ganha / O Que Custa
  Widget _buildModelDeepDive(Color cor) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _selectedModel.tag,
                  style: alnText(10.5, weight: FontWeight.w900, color: cor),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                _selectedModel.nome,
                style: alnText(16, weight: FontWeight.w900, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 14),

          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 720;
              final col1 = _pillarBox(
                title: 'COMO FUNCIONA',
                icon: Icons.lightbulb_rounded,
                content: _selectedModel.comoFunciona,
                cor: cor,
              );
              final col2 = _pillarBox(
                title: 'O QUE VOCÊ GANHA',
                icon: Icons.check_circle_rounded,
                content: _selectedModel.oQueVoceGanha,
                cor: const Color(0xFF10B981),
              );
              final col3 = _pillarBox(
                title: 'O QUE CUSTA (TRADE-OFF)',
                icon: Icons.warning_amber_rounded,
                content: _selectedModel.oQueCusta,
                cor: const Color(0xFFF87171),
              );

              return isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: col1),
                        const SizedBox(width: 10),
                        Expanded(child: col2),
                        const SizedBox(width: 10),
                        Expanded(child: col3),
                      ],
                    )
                  : Column(
                      children: [
                        col1,
                        const SizedBox(height: 8),
                        col2,
                        const SizedBox(height: 8),
                        col3,
                      ],
                    );
            },
          ),
        ],
      ),
    );
  }

  Widget _pillarBox({
    required String title,
    required IconData icon,
    required String content,
    required Color cor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: cor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: alnText(10.5, weight: FontWeight.w800, color: cor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            content,
            style: alnText(12.5, color: Colors.white, weight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  // Inputs dinâmicos para cada um dos 4 modelos
  Widget _buildInputsForSelectedModel(Color cor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // PROJETO: Apenas Setup (de 5k a 30k)
          if (_selectedModel == PricingModelType.projeto) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Valor da Implantação do Projeto (Pago de uma vez):',
                    style: alnText(13, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  _formatMoney(_setup),
                  style: alnText(18, weight: FontWeight.w900, color: cor),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Slider(
              value: _setup.clamp(5000, 30000),
              min: 5000,
              max: 30000,
              divisions: 25,
              activeColor: cor,
              inactiveColor: Colors.white12,
              onChanged: (v) => setState(() => _setup = v),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final v in [5000, 10000, 15000, 20000, 25000, 30000])
                  ActionChip(
                    label: Text(_formatMoney(v.toDouble())),
                    backgroundColor: _setup == v ? cor.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.05),
                    side: BorderSide(color: _setup == v ? cor : Colors.transparent),
                    onPressed: () => setState(() => _setup = v.toDouble()),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '➔ Modelo sem mensalidade. Entrada de caixa à vista ou parcelada no cartão.',
              style: alnText(11.5, color: kAlnTextSec),
            ),
          ],

          // SETUP MAIS RECORRÊNCIA
          if (_selectedModel == PricingModelType.setupRecorrencia) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Setup de Implantação:',
                    style: alnText(13, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  _formatMoney(_setup),
                  style: alnText(17, weight: FontWeight.w900, color: const Color(0xFF38BDF8)),
                ),
              ],
            ),
            Slider(
              value: _setup.clamp(3000, 30000),
              min: 3000,
              max: 30000,
              divisions: 27,
              activeColor: const Color(0xFF38BDF8),
              inactiveColor: Colors.white12,
              onChanged: (v) => setState(() => _setup = v),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final v in [5000, 8000, 10000, 15000, 20000])
                  ActionChip(
                    label: Text(_formatMoney(v.toDouble())),
                    backgroundColor: _setup == v ? const Color(0xFF0284C7) : Colors.white.withValues(alpha: 0.05),
                    onPressed: () => setState(() => _setup = v.toDouble()),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Colors.white10),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: Text(
                    'Recorrência Mensal (Sustentação & Evolução):',
                    style: alnText(13, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${_formatMoney(_monthly)}/mês',
                  style: alnText(17, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                ),
              ],
            ),
            Slider(
              value: _monthly.clamp(1500, 10000),
              min: 1500,
              max: 10000,
              divisions: 17,
              activeColor: const Color(0xFF34D399),
              inactiveColor: Colors.white12,
              onChanged: (v) => setState(() => _monthly = v),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final v in [2000, 3000, 4000, 5000, 7500])
                  ActionChip(
                    label: Text('${_formatMoney(v.toDouble())}/mês'),
                    backgroundColor: _monthly == v ? const Color(0xFF059669) : Colors.white.withValues(alpha: 0.05),
                    onPressed: () => setState(() => _monthly = v.toDouble()),
                  ),
              ],
            ),
          ],

          // RECORRÊNCIA PURA
          if (_selectedModel == PricingModelType.recorrenciaPura) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Mensalidade da Infraestrutura (Implantação Inclusa):',
                    style: alnText(13, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${_formatMoney(_monthly)}/mês',
                  style: alnText(18, weight: FontWeight.w900, color: cor),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Slider(
              value: _monthly.clamp(2000, 15000),
              min: 2000,
              max: 15000,
              divisions: 26,
              activeColor: cor,
              inactiveColor: Colors.white12,
              onChanged: (v) => setState(() => _monthly = v),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final v in [3000, 4000, 5000, 7000, 10000])
                  ActionChip(
                    label: Text('${_formatMoney(v.toDouble())}/mês'),
                    backgroundColor: _monthly == v ? cor.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.05),
                    side: BorderSide(color: _monthly == v ? cor : Colors.transparent),
                    onPressed: () => setState(() => _monthly = v.toDouble()),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '➔ Sem taxa de setup. Acesso facilitado para o cliente com LTV máximo para você.',
              style: alnText(11.5, color: kAlnTextSec),
            ),
          ],

          // FIXO MAIS PERFORMANCE
          if (_selectedModel == PricingModelType.fixoPerformance) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Base Fixa Mensal:',
                    style: alnText(13, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${_formatMoney(_monthly)}/mês',
                  style: alnText(17, weight: FontWeight.w900, color: Colors.white),
                ),
              ],
            ),
            Slider(
              value: _monthly.clamp(1500, 10000),
              min: 1500,
              max: 10000,
              divisions: 17,
              activeColor: cor,
              inactiveColor: Colors.white12,
              onChanged: (v) => setState(() => _monthly = v),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final v in [2000, 3000, 4000, 5000])
                  ActionChip(
                    label: Text('${_formatMoney(v.toDouble())}/mês'),
                    backgroundColor: _monthly == v ? cor.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.05),
                    onPressed: () => setState(() => _monthly = v.toDouble()),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Colors.white10),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: Text(
                    'Percentual de Performance sobre o Resultado:',
                    style: alnText(13, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${_feePercent.toStringAsFixed(0)}%',
                  style: alnText(18, weight: FontWeight.w900, color: cor),
                ),
              ],
            ),
            Slider(
              value: _feePercent.clamp(5, 30),
              min: 5,
              max: 30,
              divisions: 25,
              activeColor: cor,
              inactiveColor: Colors.white12,
              onChanged: (v) => setState(() => _feePercent = v),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _metricCtrl,
              style: alnText(12.5),
              decoration: InputDecoration(
                labelText: 'Métrica / Variável Controlada:',
                labelStyle: alnText(11.5, color: cor),
                hintText: 'Ex: Faturamento gerado nos agendamentos da IA',
                filled: true,
                fillColor: Colors.black.withValues(alpha: 0.3),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EscalaCard extends StatelessWidget {
  final String title;
  final double setupTotal, mrrTotal, annualTotal;
  final Color cor;
  final bool isSelected, isHighlight;

  const _EscalaCard({
    required this.title,
    required this.setupTotal,
    required this.mrrTotal,
    required this.annualTotal,
    required this.cor,
    this.isSelected = false,
    this.isHighlight = false,
  });

  String _format(double v) {
    final str = v.round().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
    return 'R\$ $str';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHighlight
            ? cor.withValues(alpha: 0.18)
            : Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHighlight
              ? cor
              : Colors.white.withValues(alpha: 0.1),
          width: isHighlight ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: alnText(
              11.5,
              weight: FontWeight.w800,
              color: isHighlight ? cor : Colors.white70,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Setup: ${_format(setupTotal)}',
            style: alnText(11.5,
                weight: FontWeight.w700, color: const Color(0xFF34D399)),
          ),
          Text(
            'MRR: ${_format(mrrTotal)}/mês',
            style: alnText(11.5,
                weight: FontWeight.w700, color: const Color(0xFFA78BFA)),
          ),
          const SizedBox(height: 4),
          Text(
            'Ano 1: ${_format(annualTotal)}',
            style: alnText(12,
                weight: FontWeight.w900, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
