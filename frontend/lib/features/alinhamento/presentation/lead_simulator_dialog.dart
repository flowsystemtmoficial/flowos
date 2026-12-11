import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business_leads.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';

Future<void> showLeadSimulatorDialog(
  BuildContext context, {
  required LeadRow lead,
  VoidCallback? onSaved,
}) =>
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => LeadSimulatorDialog(lead: lead, onSaved: onSaved),
    );

class LeadSimulatorDialog extends ConsumerStatefulWidget {
  final LeadRow lead;
  final VoidCallback? onSaved;
  const LeadSimulatorDialog({super.key, required this.lead, this.onSaved});

  @override
  ConsumerState<LeadSimulatorDialog> createState() => _LeadSimulatorDialogState();
}

class _LeadSimulatorDialogState extends ConsumerState<LeadSimulatorDialog> {
  late double _contacts;
  late double _conversionRate;
  late double _ticket;

  late double _contactsBoostPct;
  late double _simulatedConversionRate;
  late double _infraSharePct;

  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final l = widget.lead;
    final sim = leadRow(l['simulation']);

    _contacts = (double.tryParse('${l['monthly_contacts']}') ?? 100.0).clamp(1.0, 100000.0);
    _conversionRate = (double.tryParse('${l['conversion_rate']}') ?? 10.0).clamp(0.1, 100.0);
    _ticket = (double.tryParse('${l['average_ticket']}') ?? 150.0).clamp(1.0, 1000000.0);

    _contactsBoostPct = (double.tryParse('${sim['contacts_boost_pct']}') ?? 30.0).clamp(0.0, 300.0);
    _simulatedConversionRate = (double.tryParse('${sim['projected_conversion_rate']}') ?? (_conversionRate * 1.5).clamp(0.1, 100.0)).clamp(0.1, 100.0);
    _infraSharePct = (double.tryParse('${sim['infra_share_pct']}') ?? 20.0).clamp(5.0, 50.0);
  }

  Future<void> _saveSimulation() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final simCalculated = {
        'contacts_boost_pct': _contactsBoostPct,
        'projected_conversion_rate': _simulatedConversionRate,
        'infra_share_pct': _infraSharePct,
      };

      final payload = {
        'id': widget.lead['id'],
        'revision': widget.lead['revision'],
        'name': widget.lead['name'],
        'contact_name': widget.lead['contact_name'],
        'contact_phone': widget.lead['contact_phone'],
        'contact_email': widget.lead['contact_email'],
        'market_id': widget.lead['market_id'],
        'status': widget.lead['status'],
        'monthly_contacts': _contacts.toInt(),
        'conversion_rate': _conversionRate,
        'average_ticket': _ticket,
        'diagnosis': widget.lead['diagnosis'] ?? {},
        'simulation': simCalculated,
        'notes': widget.lead['notes'] ?? '',
      };

      await ref.read(businessLeadRepositoryProvider).save(payload);
      if (mounted) {
        widget.onSaved?.call();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 1. Cenário Atual
    final currentClients = _contacts * (_conversionRate / 100.0);
    final currentRevenue = currentClients * _ticket;

    // 2. Cenário Projetado com Infraestrutura
    final projectedContacts = _contacts * (1.0 + (_contactsBoostPct / 100.0));
    final projectedClients = projectedContacts * (_simulatedConversionRate / 100.0);
    final projectedRevenue = projectedClients * _ticket;

    // 3. Ganhos e Precificação de Infraestrutura
    final grossGain = (projectedRevenue - currentRevenue).clamp(0.0, double.infinity);
    final suggestedMonthlyInfra = grossGain * (_infraSharePct / 100.0);
    final suggestedSetup = (suggestedMonthlyInfra * 1.2).clamp(1500.0, double.infinity);
    final roiMultiple = suggestedMonthlyInfra > 0 ? (grossGain / suggestedMonthlyInfra) : 0.0;

    return Dialog(
      backgroundColor: const Color(0xFF13151D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.white12),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.calculate_rounded, color: Color(0xFF10B981), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Simulador de Valor da Infraestrutura',
                          style: alnText(18, weight: FontWeight.w900),
                        ),
                        Text(
                          'Lead: ${widget.lead['name']} · Calcule a receita gerada e o valor justo da tecnologia',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white60),
                    onPressed: _busy ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                  ),
                  child: Text(_error!, style: alnText(12, color: const Color(0xFFFCA5A5))),
                ),
                const SizedBox(height: 16),
              ],

              // ── Comparativo Visual dos 3 Pilares ──
              LayoutBuilder(
                builder: (context, c) {
                  final isWide = c.maxWidth >= 700;
                  return isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildCurrentScenarioCard(currentClients, currentRevenue)),
                            const SizedBox(width: 16),
                            Expanded(child: _buildProjectedScenarioCard(projectedContacts, projectedClients, projectedRevenue)),
                          ],
                        )
                      : Column(
                          children: [
                            _buildCurrentScenarioCard(currentClients, currentRevenue),
                            const SizedBox(height: 14),
                            _buildProjectedScenarioCard(projectedContacts, projectedClients, projectedRevenue),
                          ],
                        );
                },
              ),
              const SizedBox(height: 20),

              // ── Controles e Alavancas de Simulação ──
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1117),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.tune_rounded, color: Color(0xFF818CF8), size: 18),
                        const SizedBox(width: 8),
                        Text(
                          'ALAVANCAS DA INFRAESTRUTURA DE IA',
                          style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF818CF8)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Alavanca 1: Mais Contatos
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Alavanca 1: Aumento de Contatos (Outbound / Reativação)',
                          style: alnText(13, weight: FontWeight.w700),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '+${_contactsBoostPct.toInt()}% (${projectedContacts.toInt()} contatos)',
                            style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF818CF8)),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _contactsBoostPct,
                      min: 0,
                      max: 150,
                      divisions: 30,
                      activeColor: const Color(0xFF6366F1),
                      onChanged: (v) => setState(() => _contactsBoostPct = v),
                    ),
                    const SizedBox(height: 10),

                    // Alavanca 2: Maior Conversão
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Alavanca 2: Nova Taxa de Conversão (Atendimento Imediato IA)',
                          style: alnText(13, weight: FontWeight.w700),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: kBizCyan.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${_simulatedConversionRate.toStringAsFixed(1)}% (Atual: ${_conversionRate.toStringAsFixed(1)}%)',
                            style: alnText(12, weight: FontWeight.w800, color: kBizCyan),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _simulatedConversionRate,
                      min: _conversionRate > 0 ? _conversionRate : 1.0,
                      max: 45.0,
                      divisions: 44,
                      activeColor: kBizCyan,
                      onChanged: (v) => setState(() => _simulatedConversionRate = v),
                    ),
                    const SizedBox(height: 10),

                    // Alavanca 3: % do Ganho para Infraestrutura
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Alavanca 3: Participação Justa do Ganho para a Infraestrutura',
                          style: alnText(13, weight: FontWeight.w700),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${_infraSharePct.toInt()}% do caixa adicional',
                            style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF10B981)),
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: _infraSharePct,
                      min: 10,
                      max: 35,
                      divisions: 25,
                      activeColor: const Color(0xFF10B981),
                      onChanged: (v) => setState(() => _infraSharePct = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── Card de Proposta de Valor da Infraestrutura ──
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF10B981).withValues(alpha: 0.14),
                      const Color(0xFF0F1117),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4), width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.stars_rounded, color: Color(0xFF10B981), size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'RESULTADO DA SIMULAÇÃO: VALOR DA INFRAESTRUTURA',
                            style: alnText(13, weight: FontWeight.w900, color: const Color(0xFF10B981)),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'ROI: ${roiMultiple.toStringAsFixed(1)}x de retorno',
                            style: alnText(12, weight: FontWeight.w900, color: const Color(0xFF10B981)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Ganho Mensal Adicional Gerado:', style: alnText(12, color: kAlnTextSec)),
                              const SizedBox(height: 2),
                              Text(
                                '+ ${brl(grossGain)} / mês',
                                style: alnText(20, weight: FontWeight.w900, color: const Color(0xFF10B981)),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Mensalidade Sugerida da Infra:', style: alnText(12, color: kAlnTextSec)),
                              const SizedBox(height: 2),
                              Text(
                                '${brl(suggestedMonthlyInfra)} / mês',
                                style: alnText(20, weight: FontWeight.w900, color: kBizCyan),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Setup Inicial Recomendado:', style: alnText(12, color: kAlnTextSec)),
                              const SizedBox(height: 2),
                              Text(
                                brl(suggestedSetup),
                                style: alnText(18, weight: FontWeight.w800, color: const Color(0xFFA78BFA)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Ações
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    child: const Text('Fechar'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _saveSimulation,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    ),
                    icon: _busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                        : const Icon(Icons.check, size: 18),
                    label: Text(
                      'Salvar Simulação no Lead',
                      style: alnText(13, weight: FontWeight.w900, color: Colors.black),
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

  Widget _buildCurrentScenarioCard(double clients, double revenue) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0F1117),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.history_toggle_off, color: Colors.white70, size: 16),
                const SizedBox(width: 8),
                Text('CENÁRIO ATUAL DO LEAD', style: alnText(12, weight: FontWeight.w800, color: Colors.white70)),
              ],
            ),
            const SizedBox(height: 12),
            _metricRow('Volume de Contatos', '${_contacts.toInt()} contatos/mês'),
            _metricRow('Conversão Atual', '${_conversionRate.toStringAsFixed(1)}%'),
            _metricRow('Ticket Médio', brl(_ticket)),
            _metricRow('Clientes Novos Estimados', '${clients.toStringAsFixed(1)} novos/mês'),
            const Divider(color: Colors.white10, height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Faturamento Novo:', style: alnText(12, weight: FontWeight.w700)),
                Text(brl(revenue), style: alnText(14, weight: FontWeight.w800, color: Colors.white)),
              ],
            ),
          ],
        ),
      );

  Widget _buildProjectedScenarioCard(double contacts, double clients, double revenue) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0F1117),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kBizCyan.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_graph_rounded, color: kBizCyan, size: 16),
                const SizedBox(width: 8),
                Text('CENÁRIO PROJETADO (INFRA IA)', style: alnText(12, weight: FontWeight.w800, color: kBizCyan)),
              ],
            ),
            const SizedBox(height: 12),
            _metricRow('Volume Projetado', '${contacts.toInt()} contatos/mês', highlight: true),
            _metricRow('Nova Conversão', '${_simulatedConversionRate.toStringAsFixed(1)}%', highlight: true),
            _metricRow('Ticket Mantido', brl(_ticket)),
            _metricRow('Novos Clientes Projetados', '${clients.toStringAsFixed(1)} novos/mês', highlight: true),
            const Divider(color: Colors.white10, height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Novo Faturamento:', style: alnText(12, weight: FontWeight.w700)),
                Text(brl(revenue), style: alnText(14, weight: FontWeight.w900, color: kBizCyan)),
              ],
            ),
          ],
        ),
      );

  Widget _metricRow(String label, String value, {bool highlight = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: alnText(11.5, color: kAlnTextSec)),
            Text(
              value,
              style: alnText(12, weight: FontWeight.w700, color: highlight ? kBizCyan : Colors.white),
            ),
          ],
        ),
      );
}
