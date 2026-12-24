import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../../financeiro/data/financeiro_repository.dart';
import '../data/business.dart';
import '../data/business_finance_settings.dart';
import 'alinhamento_theme.dart';
import 'business_fornecedores_screen.dart';
import 'business_tool_catalog.dart';
import 'business_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Fonte única de sub-abas de Financeiro Operacional (Sidebar, Drawer e Hub).
const kBizFinanceiroSubItems = [
  (label: 'Dashboard · Sobrevivência', icon: Icons.analytics_rounded, sub: 0, color: Color(0xFF00E5FF)),
  (label: 'Pró-labore · Custo de Vida', icon: Icons.person_rounded, sub: 1, color: Color(0xFF38BDF8)),
  (label: 'Ferramentas & Preços', icon: Icons.handyman_rounded, sub: 2, color: Color(0xFFFBBF24)),
  (label: 'Impostos', icon: Icons.account_balance_rounded, sub: 3, color: Color(0xFFA78BFA)),
  (label: 'Reservas de Caixa', icon: Icons.shield_rounded, sub: 4, color: Color(0xFF10B981)),
  (label: 'Fornecedores', icon: Icons.local_shipping_rounded, sub: 5, color: Color(0xFF00E5FF)),
];

/// Hub Financeiro da Seção de Negócio (Business):
/// Piso Operacional, Meta de Sobrevivência, Pró-labore, Ferramentas, Impostos e Reservas.
class BusinessFinanceiroScreen extends ConsumerStatefulWidget {
  final BusinessData data;
  final int initialSubTab;

  const BusinessFinanceiroScreen({
    super.key,
    required this.data,
    this.initialSubTab = 0,
  });

  @override
  ConsumerState<BusinessFinanceiroScreen> createState() =>
      _BusinessFinanceiroScreenState();
}

class _BusinessFinanceiroScreenState
    extends ConsumerState<BusinessFinanceiroScreen> {
  late int _subTab;

  @override
  void initState() {
    super.initState();
    _subTab = widget.initialSubTab;
  }

  @override
  void didUpdateWidget(covariant BusinessFinanceiroScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSubTab != widget.initialSubTab && _subTab != widget.initialSubTab) {
      setState(() => _subTab = widget.initialSubTab);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      final subParam = GoRouterState.of(context).uri.queryParameters['sub'];
      if (subParam != null) {
        final parsed = int.tryParse(subParam);
        if (parsed != null && parsed != _subTab) {
          setState(() => _subTab = parsed);
        }
      }
    } catch (_) {}
  }

  String _formatMoney(double val) {
    final rounded = val.round();
    final str = rounded.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
    return 'R\$ $str';
  }

  Future<void> _saveSettings(BusinessFinanceSettings newSettings) async {
    final client = ref.read(convexClientProvider);
    try {
      await client.mutation('alinhamento:saveFinanceSettings', newSettings.toJson());
      ref.invalidate(businessFinanceSettingsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF10B981),
            content: Text(
              'Configurações financeiras do negócio salvas com sucesso!',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) avisoBiz(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(businessFinanceSettingsProvider);
    final saidasAsync = ref.watch(saidasProvider);

    return settingsAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CircularProgressIndicator(color: kAlnPrimary),
        ),
      ),
      error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessFinanceSettingsProvider)),
      data: (settings) {
        // Custo total das ferramentas cadastradas na operação
        final ferramentasCustoTotal = widget.data.tools.fold(
          0.0,
          (acc, tool) => acc + tool.costMonthly,
        );

        // Custo de vida do financeiro pessoal
        final personalExpenseMonth = saidasAsync.asData?.value.resumo.compromissoMensal ?? 0.0;
        final proLaboreEfetivo = settings.proLabore > 0
            ? settings.proLabore
            : (personalExpenseMonth > 0 ? personalExpenseMonth : 6000.0);

        // Impostos
        final impostosEfetivos = settings.taxFixedMonthly > 0
            ? settings.taxFixedMonthly
            : (widget.data.receitaTotal > 0
                ? (widget.data.receitaTotal * (settings.taxRate / 100))
                : (proLaboreEfetivo * (settings.taxRate / 100)));

        // Reserva mensal
        final reservaMensalEfetiva = settings.reserveMonthlyContribution;

        // PISO FINANCEIRO OPERACIONAL TOTAL
        final pisoFinanceiro =
            proLaboreEfetivo + ferramentasCustoTotal + impostosEfetivos + reservaMensalEfetiva;

        // Ticket médio das infraestruturas cadastradas
        final infrasAtivas = widget.data.infrastructures.where((i) => i.status == 'ativa').toList();
        final infrasComMensalidade = widget.data.infrastructures.where((i) => i.commercial.monthly > 0).toList();
        final double ticketMedioCalculado;
        if (infrasComMensalidade.isNotEmpty) {
          final somaMonthly = infrasComMensalidade.fold(0.0, (acc, i) => acc + i.commercial.monthly);
          ticketMedioCalculado = somaMonthly / infrasComMensalidade.length;
        } else {
          ticketMedioCalculado = settings.customTicket > 0 ? settings.customTicket : 3000.0;
        }

        // Meta de sobrevivência em clientes
        final metaClientesSobrevivencia = ticketMedioCalculado > 0
            ? (pisoFinanceiro / ticketMedioCalculado).ceil()
            : 0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── SELETOR DE SUB-ABAS FINANCEIRAS ──
            _buildSubTabs(),
            const SizedBox(height: 18),

            // ── CONTEÚDO DA SUB-ABA ──
            if (_subTab == 0)
              _buildDashboardTab(
                settings: settings,
                pisoFinanceiro: pisoFinanceiro,
                proLabore: proLaboreEfetivo,
                ferramentas: ferramentasCustoTotal,
                impostos: impostosEfetivos,
                reserva: reservaMensalEfetiva,
                ticketMedio: ticketMedioCalculado,
                metaClientes: metaClientesSobrevivencia,
                clientesAtivos: infrasAtivas.length,
              )
            else if (_subTab == 1)
              _buildProLaboreTab(
                settings: settings,
                personalExpenseMonth: personalExpenseMonth,
                proLaboreEfetivo: proLaboreEfetivo,
              )
            else if (_subTab == 2)
              _buildFerramentasTab(ferramentasCustoTotal)
            else if (_subTab == 3)
              _buildImpostosTab(
                settings: settings,
                impostosEfetivos: impostosEfetivos,
              )
            else if (_subTab == 4)
              _buildReservasTab(
                settings: settings,
                pisoFinanceiro: pisoFinanceiro,
              )
            else if (_subTab == 5)
              const BusinessFornecedoresScreen(),
          ],
        );
      },
    );
  }

  // Seletor de Sub-Abas do Financeiro
  Widget _buildSubTabs() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in kBizFinanceiroSubItems)
              Builder(
                builder: (context) {
                  final index = item.sub;
                  final label = item.label;
                  final icon = item.icon;
                  final cor = item.color;
                  return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() => _subTab = index);
                    try {
                      context.go('/alinhamento/business?aba=13&sub=$index');
                    } catch (_) {}
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                    decoration: BoxDecoration(
                      color: _subTab == index ? cor.withValues(alpha: 0.18) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _subTab == index ? cor.withValues(alpha: 0.6) : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 16, color: _subTab == index ? cor : kAlnTextSec),
                        const SizedBox(width: 7),
                        Text(
                          label,
                          style: alnText(
                            12.5,
                            weight: _subTab == index ? FontWeight.w800 : FontWeight.w600,
                            color: _subTab == index ? Colors.white : kAlnTextSec,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
                },
              ),
          ],
        ),
      ),
    );
  }

  // ── ABA 0: DASHBOARD & META DE SOBREVIVÊNCIA ──
  Widget _buildDashboardTab({
    required BusinessFinanceSettings settings,
    required double pisoFinanceiro,
    required double proLabore,
    required double ferramentas,
    required double impostos,
    required double reserva,
    required double ticketMedio,
    required int metaClientes,
    required int clientesAtivos,
  }) {
    const cyan = Color(0xFF00E5FF);
    final statusSobrevivencia = clientesAtivos >= metaClientes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── HERO CARD: META DE SOBREVIVÊNCIA ──
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF0F172A),
                cyan.withValues(alpha: 0.12),
                kAlnSurface,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cyan.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: cyan.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: cyan.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.security_rounded, color: cyan, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'META DE SOBREVIVÊNCIA DA OPERAÇÃO',
                          style: alnText(12, weight: FontWeight.w900, color: cyan),
                        ),
                        Text(
                          'Quanto de receita recorrente paga a sua operação por inteiro sem dar prejuízo.',
                          style: alnText(12.5, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusSobrevivencia
                          ? const Color(0xFF10B981).withValues(alpha: 0.2)
                          : const Color(0xFFF59E0B).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: statusSobrevivencia
                            ? const Color(0xFF10B981)
                            : const Color(0xFFF59E0B),
                      ),
                    ),
                    child: Text(
                      statusSobrevivencia ? 'SOBREVIVÊNCIA GARANTIDA' : 'EM CONSTRUÇÃO',
                      style: alnText(
                        10.5,
                        weight: FontWeight.w800,
                        color: statusSobrevivencia
                            ? const Color(0xFF34D399)
                            : const Color(0xFFFBBF24),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // CARD DE CÁLCULO E FÓRMULA (EXATAMENTE COMO O PEDIDO)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cyan.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Seu piso financeiro:', style: alnText(12, color: kAlnTextSec)),
                              Text(
                                '${_formatMoney(pisoFinanceiro)} / mês',
                                style: alnText(19, weight: FontWeight.w900, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text('÷', style: TextStyle(fontSize: 20, color: cyan, fontWeight: FontWeight.bold)),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Preço da mensalidade (ticket):', style: alnText(12, color: kAlnTextSec)),
                                Text(
                                  '${_formatMoney(ticketMedio)} / mês por cliente',
                                  style: alnText(19, weight: FontWeight.w900, color: cyan),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text('=', style: TextStyle(fontSize: 20, color: Colors.white, fontWeight: FontWeight.bold)),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Cálculo exato:', style: alnText(12, color: kAlnTextSec)),
                                Text(
                                  '$metaClientes ${metaClientes == 1 ? 'cliente' : 'clientes'}',
                                  style: alnText(24, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: Colors.white10, height: 1),
                    const SizedBox(height: 12),

                    // RESULTADO & AVISO DE MINDSET
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline_rounded, size: 18, color: cyan),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Resultado: Você precisa manter pelo menos $metaClientes ${metaClientes == 1 ? 'cliente ativo' : 'clientes ativos'} para cobrir sua operação do mês sem ter prejuízo.',
                                style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '⚠️ Este número é sua meta de sobrevivência, não de sucesso.',
                                style: alnText(12, weight: FontWeight.w800, color: const Color(0xFFF87171)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // TERMÔMETRO DE CLIENTES ATIVOS
              Row(
                children: [
                  Text('Progresso da Operação:', style: alnText(12, color: kAlnTextSec)),
                  const Spacer(),
                  Text(
                    '$clientesAtivos de $metaClientes clientes para sobrevivência (e meta de 10 a 15 para escala)',
                    style: alnText(11.5, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: metaClientes > 0 ? (clientesAtivos / metaClientes).clamp(0.0, 1.0) : 0,
                  minHeight: 8,
                  backgroundColor: Colors.white10,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    statusSobrevivencia ? const Color(0xFF34D399) : cyan,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // ── OS 4 PILARES DO PISO FINANCEIRO ──
        Text(
          'COMPOSIÇÃO DO PISO FINANCEIRO MENSAL (${_formatMoney(pisoFinanceiro)})',
          style: alnText(12, weight: FontWeight.w800, color: kAlnTextSec),
        ),
        const SizedBox(height: 10),

        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 740;
            final cards = [
              _buildPillarCard(
                title: 'Pró-labore (Custo de Vida)',
                value: proLabore,
                icon: Icons.person_rounded,
                cor: const Color(0xFF38BDF8),
                desc: 'Salário mínimo que você tira para pagar suas despesas pessoais.',
                tabTarget: 1,
              ),
              _buildPillarCard(
                title: 'Ferramentas & Softwares',
                value: ferramentas,
                icon: Icons.handyman_rounded,
                cor: const Color(0xFFFBBF24),
                desc: 'Custo de LLMs, APIs, WhatsApp, servidores e hospedagem.',
                tabTarget: 2,
              ),
              _buildPillarCard(
                title: 'Impostos da Operação',
                value: impostos,
                icon: Icons.account_balance_rounded,
                cor: const Color(0xFFA78BFA),
                desc: 'Provisão do Simples Nacional / tributos sobre o faturamento.',
                tabTarget: 3,
              ),
              _buildPillarCard(
                title: 'Reserva de Caixa & Giro',
                value: reserva,
                icon: Icons.shield_rounded,
                cor: const Color(0xFF10B981),
                desc: 'Aporte mensal para blindar 3 a 6 meses de contas da empresa.',
                tabTarget: 4,
              ),
            ];

            if (isWide) {
              return Row(
                children: [
                  for (final c in cards)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: c,
                      ),
                    ),
                ],
              );
            }

            return Column(
              children: [
                for (final c in cards)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: c,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildPillarCard({
    required String title,
    required double value,
    required IconData icon,
    required Color cor,
    required String desc,
    required int tabTarget,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _subTab = tabTarget),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cor.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: cor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12, weight: FontWeight.w700, color: Colors.white70),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _formatMoney(value),
              style: alnText(18, weight: FontWeight.w900, color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(
              desc,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: alnText(11, color: kAlnTextSec),
            ),
          ],
        ),
      ),
    );
  }

  // ── ABA 1: PRÓ-LABORE (CUSTO DE VIDA PESSOAL) ──
  Widget _buildProLaboreTab({
    required BusinessFinanceSettings settings,
    required double personalExpenseMonth,
    required double proLaboreEfetivo,
  }) {
    const cor = Color(0xFF38BDF8);
    final ctrl = TextEditingController(text: proLaboreEfetivo.toStringAsFixed(0));

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.person_rounded, color: cor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pró-labore · Custo de Vida Pessoal', style: alnText(16, weight: FontWeight.w900)),
                    Text('Puxado do Financeiro pessoal para garantir a sua sobrevivência sem misturar PF e PJ.', style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text('Abrir Financeiro'),
                style: TextButton.styleFrom(foregroundColor: cor),
                onPressed: () => context.push('/financeiro/saidas'),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Card Comparativo de Valores
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Compromisso Mensal no Financeiro Pessoal:', style: alnText(11.5, color: kAlnTextSec)),
                      const SizedBox(height: 4),
                      Text(
                        _formatMoney(personalExpenseMonth),
                        style: alnText(18, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                      ),
                    ],
                  ),
                ),
                if (personalExpenseMonth > 0)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.sync_rounded, size: 15),
                    label: const Text('Usar este valor'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cor,
                      side: BorderSide(color: cor.withValues(alpha: 0.5)),
                    ),
                    onPressed: () {
                      _saveSettings(settings.copyWith(proLabore: personalExpenseMonth));
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Text('Definir Pró-labore Mínimo do Negócio (R\$ / mês):', style: alnText(13, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: ctrl,
                  keyboardType: TextInputType.number,
                  style: alnText(14),
                  decoration: InputDecoration(
                    prefixText: r'R$ ',
                    prefixStyle: alnText(14, color: cor),
                    filled: true,
                    fillColor: Colors.black.withValues(alpha: 0.25),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: cor, foregroundColor: const Color(0xFF0F172A)),
                onPressed: () {
                  final v = double.tryParse(ctrl.text.replaceAll('.', '').replaceAll(',', '.')) ?? proLaboreEfetivo;
                  _saveSettings(settings.copyWith(proLabore: v));
                },
                icon: const Icon(Icons.check_rounded, size: 16),
                label: const Text('Atualizar Pró-labore', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '💡 O pró-labore entra no cálculo do piso operacional para você nunca ter que tirar dinheiro do bolso para manter a empresa aberta.',
            style: alnText(12, color: kAlnTextSec),
          ),
        ],
      ),
    );
  }

  // ── ABA 2: FERRAMENTAS & PREÇOS ──
  Widget _buildFerramentasTab(double ferramentasCustoTotal) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFBBF24).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFBBF24).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              const Icon(Icons.handyman_rounded, color: Color(0xFFFBBF24), size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Custo Total das Ferramentas da Operação: ${_formatMoney(ferramentasCustoTotal)} / mês',
                      style: alnText(14, weight: FontWeight.w800, color: const Color(0xFFFBBF24)),
                    ),
                    Text(
                      'Este valor alimenta automaticamente seu Piso Financeiro e o breakeven.',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        BizToolCatalog(data: widget.data),
      ],
    );
  }

  // ── ABA 3: IMPOSTOS ──
  Widget _buildImpostosTab({
    required BusinessFinanceSettings settings,
    required double impostosEfetivos,
  }) {
    const cor = Color(0xFFA78BFA);
    final regimes = [
      ('simples_nacional', 'Simples Nacional (Anexo III)', '6% a 15% sobre faturamento de serviços de tecnologia'),
      ('mei', 'MEI (Microempreendedor)', 'R\$ 75 fixos mensais (limite de faturamento anual de R\$ 81k)'),
      ('lucro_presumido', 'Lucro Presumido', '~13.33% a 16.33% (para empresas com sócios ou faturamento alto)'),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.account_balance_rounded, color: cor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tributação & Provisão de Impostos', style: alnText(16, weight: FontWeight.w900)),
                    Text('Provisione o imposto no momento do recebimento para nunca ser pego de surpresa.', style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
              Text(
                '${_formatMoney(impostosEfetivos)} / mês',
                style: alnText(18, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 18),

          Text('Regime Tributário do Negócio:', style: alnText(13, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final (id, nome, desc) in regimes) ...[
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                _saveSettings(settings.copyWith(
                  taxRegime: id,
                  taxRate: id == 'simples_nacional' ? 6.0 : (id == 'mei' ? 0.0 : 15.0),
                  taxFixedMonthly: id == 'mei' ? 75.0 : 0.0,
                ));
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: settings.taxRegime == id ? cor.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: settings.taxRegime == id ? cor : Colors.white12,
                    width: settings.taxRegime == id ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      settings.taxRegime == id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      size: 18,
                      color: settings.taxRegime == id ? cor : kAlnTextSec,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(nome, style: alnText(13, weight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(desc, style: alnText(11.5, color: kAlnTextSec)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),

          if (settings.taxRegime != 'mei') ...[
            Text('Alíquota Estimada de Imposto: ${settings.taxRate.toStringAsFixed(1)}%', style: alnText(13, weight: FontWeight.w700)),
            Slider(
              value: settings.taxRate.clamp(4.0, 20.0),
              min: 4.0,
              max: 20.0,
              divisions: 32,
              activeColor: cor,
              onChanged: (v) => _saveSettings(settings.copyWith(taxRate: v)),
            ),
          ],
        ],
      ),
    );
  }

  // ── ABA 4: RESERVAS DE CAIXA ──
  Widget _buildReservasTab({
    required BusinessFinanceSettings settings,
    required double pisoFinanceiro,
  }) {
    const cor = Color(0xFF10B981);
    final targetBalance = pisoFinanceiro * settings.reserveMonthsTarget;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.shield_rounded, color: cor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reservas de Caixa & Fundo de Sobrevivência', style: alnText(16, weight: FontWeight.w900)),
                    Text('Tenha de 3 a 6 meses de piso operacional guardados para negociar com calma e sem desespero.', style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cor.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Meta de Reserva (${settings.reserveMonthsTarget} meses):', style: alnText(11.5, color: kAlnTextSec)),
                      const SizedBox(height: 4),
                      Text(
                        _formatMoney(targetBalance),
                        style: alnText(20, weight: FontWeight.w900, color: cor),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Aporte Mensal Planejado:', style: alnText(11.5, color: kAlnTextSec)),
                      const SizedBox(height: 4),
                      Text(
                        '${_formatMoney(settings.reserveMonthlyContribution)} / mês',
                        style: alnText(18, weight: FontWeight.w800, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Text('Meta de Meses de Cobertura: ${settings.reserveMonthsTarget} meses', style: alnText(13, weight: FontWeight.w700)),
          Slider(
            value: settings.reserveMonthsTarget.toDouble().clamp(3.0, 12.0),
            min: 3.0,
            max: 12.0,
            divisions: 9,
            activeColor: cor,
            onChanged: (v) => _saveSettings(settings.copyWith(reserveMonthsTarget: v.round())),
          ),
          const SizedBox(height: 12),

          Text('Aporte Mensal para a Reserva (R\$):', style: alnText(13, weight: FontWeight.w700)),
          Slider(
            value: settings.reserveMonthlyContribution.clamp(500.0, 10000.0),
            min: 500.0,
            max: 10000.0,
            divisions: 19,
            activeColor: cor,
            onChanged: (v) => _saveSettings(settings.copyWith(reserveMonthlyContribution: v)),
          ),
        ],
      ),
    );
  }
}
