import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business_leads.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'company_map_dialog.dart';
import 'lead_diagnosis_dialog.dart';
import 'lead_editor_dialog.dart';
import 'lead_simulator_dialog.dart';

class BusinessLeadCard extends ConsumerWidget {
  final LeadRow lead;
  final List<CompanyRow> markets;
  final VoidCallback onRefresh;
  const BusinessLeadCard({
    super.key,
    required this.lead,
    this.markets = const [],
    required this.onRefresh,
  });

  Color _statusColor(String status) {
    switch (status) {
      case 'ganho':
        return const Color(0xFF10B981);
      case 'proposta':
        return const Color(0xFFFBBF24);
      case 'diagnostico':
        return const Color(0xFFA78BFA);
      case 'perdido':
        return const Color(0xFFEF4444);
      default:
        return const Color(0xFF38BDF8);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'ganho':
        return '04 · Contrato Ganho';
      case 'proposta':
        return '03 · Proposta Enviada';
      case 'diagnostico':
        return '02 · Em Diagnóstico';
      case 'perdido':
        return '05 · Perdido / Frio';
      default:
        return '01 · Novo Contato';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = '${lead['status'] ?? 'novo'}';
    final cor = _statusColor(status);

    final contacts = (int.tryParse('${lead['monthly_contacts']}') ?? 0);
    final conv = (double.tryParse('${lead['conversion_rate']}') ?? 0.0);
    final ticket = (double.tryParse('${lead['average_ticket']}') ?? 0.0);
    final currentRevenue = (contacts * (conv / 100.0) * ticket);

    final diag = leadRow(lead['diagnosis']);
    final sim = leadRow(lead['simulation']);
    final grossGain = double.tryParse('${sim['gross_gain']}') ?? 0.0;
    final suggestedMonthly = double.tryParse('${sim['suggested_monthly_infra']}') ?? 0.0;
    final roiMultiple = double.tryParse('${sim['roi_multiple']}') ?? 0.0;

    final disabledSections = (diag['disabled_sections'] as List? ?? []).map((e) => '$e').toSet();
    final activeSecoes = LeadDiagnosis.secoes.where((sec) => !disabledSections.contains(sec.id) && diag[sec.id]?['disabled'] != true).toList();
    final dimensionsFilled = activeSecoes.where((sec) {
      final s = leadRow(diag[sec.id]);
      return s.entries.any((e) => e.key != 'disabled' && '${e.value}'.trim().isNotEmpty);
    }).length;

    final isReceitaDisabled = disabledSections.contains('receita') || diag['receita']?['disabled'] == true;
    final isDiagnosisComplete = activeSecoes.isNotEmpty && dimensionsFilled >= activeSecoes.length;

    final effectiveColor = (status == 'diagnostico' && isDiagnosisComplete) ? const Color(0xFF10B981) : cor;
    final effectiveLabel = (status == 'diagnostico' && isDiagnosisComplete) ? '02 · Diagnóstico Concluído ✓' : _statusLabel(status);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: BizCard(
        color: effectiveColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Topo do Card
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${lead['name']}',
                              style: alnText(17, weight: FontWeight.w900),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if ('${lead['market_name'] ?? ''}'.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF6366F1).withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.4)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.public, size: 11, color: Color(0xFF818CF8)),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${lead['market_name']}',
                                    style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFF818CF8)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if ('${lead['contact_name'] ?? ''}'.isNotEmpty) ...[
                            Icon(Icons.person_outline, size: 13, color: kAlnTextSec),
                            const SizedBox(width: 4),
                            Text('${lead['contact_name']}', style: alnText(12, color: Colors.white70)),
                            const SizedBox(width: 12),
                          ],
                          if ('${lead['contact_phone'] ?? ''}'.isNotEmpty) ...[
                            Icon(Icons.phone_outlined, size: 13, color: kAlnTextSec),
                            const SizedBox(width: 4),
                            Text('${lead['contact_phone']}', style: alnText(12, color: kBizCyan)),
                          ],
                        ],
                      ),
                      if ('${lead['niche'] ?? ''}'.isNotEmpty ||
                          '${lead['infrastructure_name'] ?? ''}'.isNotEmpty ||
                          '${lead['offer_name'] ?? ''}'.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if ('${lead['niche'] ?? ''}'.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF818CF8).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.35)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.track_changes_rounded, size: 11, color: Color(0xFF818CF8)),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Nicho: ${lead['niche']}',
                                      style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFFC7D2FE)),
                                    ),
                                  ],
                                ),
                              ),
                            if ('${lead['infrastructure_name'] ?? ''}'.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: kBizCyan.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: kBizCyan.withValues(alpha: 0.35)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.dns_rounded, size: 11, color: kBizCyan),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Infra: ${lead['infrastructure_name']}',
                                      style: alnText(10.5, weight: FontWeight.w700, color: kBizCyan),
                                    ),
                                  ],
                                ),
                              ),
                            if ('${lead['offer_name'] ?? ''}'.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFFBBF24).withValues(alpha: 0.35)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.local_offer_outlined, size: 11, color: Color(0xFFFBBF24)),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${lead['offer_name']}${'${lead['indicated_plan'] ?? ''}'.isNotEmpty ? ' (${lead['indicated_plan']})' : ''}',
                                      style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFFFDE68A)),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: effectiveColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: effectiveColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isDiagnosisComplete) ...[
                        const Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF10B981)),
                        const SizedBox(width: 5),
                      ],
                      Text(
                        effectiveLabel,
                        style: alnText(11, weight: FontWeight.w800, color: effectiveColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // ── Seção Central: Se receita desativada, exibe painel criativo de Maturidade das 4 Áreas ──
            if (isReceitaDisabled)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF0F1117),
                      isDiagnosisComplete
                          ? const Color(0xFF10B981).withValues(alpha: 0.08)
                          : const Color(0xFF6366F1).withValues(alpha: 0.06),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDiagnosisComplete
                        ? const Color(0xFF10B981).withValues(alpha: 0.35)
                        : Colors.white12,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.money_off_rounded, size: 12, color: Color(0xFFFCA5A5)),
                              const SizedBox(width: 4),
                              Text('Receita Desativada', style: alnText(10, weight: FontWeight.w700, color: const Color(0xFFFCA5A5))),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Mapeamento focado nas áreas de Operação, Pessoas, Comercial e Dados',
                            style: alnText(11.5, color: kAlnTextSec),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isDiagnosisComplete)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFF10B981)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF10B981)),
                                const SizedBox(width: 4),
                                Text(
                                  'DIAGNÓSTICO CONCLUÍDO (4/4)',
                                  style: alnText(10, weight: FontWeight.w900, color: const Color(0xFF10B981)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Mini cards criativos das 4 dimensões
                    Row(
                      children: [
                        _buildAreaStatusMiniCard(
                          secId: 'comercial',
                          numero: '02',
                          titulo: 'Comercial',
                          icon: Icons.campaign_rounded,
                          color: const Color(0xFF38BDF8),
                          diag: diag,
                        ),
                        const SizedBox(width: 8),
                        _buildAreaStatusMiniCard(
                          secId: 'operacao',
                          numero: '03',
                          titulo: 'Operação',
                          icon: Icons.precision_manufacturing_rounded,
                          color: const Color(0xFFA78BFA),
                          diag: diag,
                        ),
                        const SizedBox(width: 8),
                        _buildAreaStatusMiniCard(
                          secId: 'pessoas',
                          numero: '04',
                          titulo: 'Pessoas',
                          icon: Icons.groups_rounded,
                          color: const Color(0xFFFBBF24),
                          diag: diag,
                        ),
                        const SizedBox(width: 8),
                        _buildAreaStatusMiniCard(
                          secId: 'dados',
                          numero: '05',
                          titulo: 'Dados',
                          icon: Icons.insights_rounded,
                          color: const Color(0xFF34D399),
                          diag: diag,
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              // ── Grid dos 4 Pilares de Receita Ativa ──
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1117),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _pillarMetric(
                        '1. Volume Contatos',
                        '$contacts / mês',
                        Icons.contact_mail_outlined,
                        const Color(0xFF38BDF8),
                      ),
                    ),
                    Container(width: 1, height: 36, color: Colors.white10),
                    Expanded(
                      child: _pillarMetric(
                        '2. Conversão',
                        '${conv.toStringAsFixed(1)}%',
                        Icons.percent,
                        const Color(0xFFA78BFA),
                      ),
                    ),
                    Container(width: 1, height: 36, color: Colors.white10),
                    Expanded(
                      child: _pillarMetric(
                        '3. Ticket Médio',
                        brl(ticket),
                        Icons.payments_outlined,
                        const Color(0xFFFBBF24),
                      ),
                    ),
                    Container(width: 1, height: 36, color: Colors.white10),
                    Expanded(
                      child: _pillarMetric(
                        'Receita Atual',
                        brl(currentRevenue),
                        Icons.trending_up,
                        const Color(0xFF10B981),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),

            // ── Diagnóstico: 5 Dimensões Status com VERDE para preenchidas ──
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                Text(
                  'Diagnóstico: ',
                  style: alnText(11.5, color: kAlnTextSec),
                ),
                for (final sec in LeadDiagnosis.secoes) ...[
                  Builder(
                    builder: (context) {
                      final isSecDisabled = disabledSections.contains(sec.id) || diag[sec.id]?['disabled'] == true;
                      final sMap = leadRow(diag[sec.id]);
                      final hasData = !isSecDisabled && sMap.entries.any((e) => e.key != 'disabled' && '${e.value}'.trim().isNotEmpty);

                      final Color bgColor;
                      final Color borderColor;
                      final Color textColor;
                      final String label;

                      if (isSecDisabled) {
                        bgColor = Colors.white.withValues(alpha: 0.02);
                        borderColor = Colors.white10;
                        textColor = Colors.white24;
                        label = '${sec.numero} ${sec.titulo} (OFF)';
                      } else if (hasData) {
                        bgColor = const Color(0xFF10B981).withValues(alpha: 0.18);
                        borderColor = const Color(0xFF10B981).withValues(alpha: 0.5);
                        textColor = const Color(0xFF34D399);
                        label = '✓ ${sec.numero} ${sec.titulo}';
                      } else {
                        bgColor = Colors.white.withValues(alpha: 0.04);
                        borderColor = Colors.white10;
                        textColor = Colors.white38;
                        label = '${sec.numero} ${sec.titulo}';
                      }

                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: borderColor),
                        ),
                        child: Text(
                          label,
                          style: alnText(
                            10,
                            weight: FontWeight.w700,
                            color: textColor,
                          ).copyWith(
                            decoration: isSecDisabled ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      );
                    },
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    isDiagnosisComplete
                        ? '✓ $dimensionsFilled/${activeSecoes.length} concluído'
                        : '$dimensionsFilled/${activeSecoes.length} preenchidos',
                    style: alnText(
                      11,
                      weight: FontWeight.w800,
                      color: isDiagnosisComplete
                          ? const Color(0xFF10B981)
                          : (dimensionsFilled > 0 ? const Color(0xFFA78BFA) : Colors.white38),
                    ),
                  ),
                ),
              ],
            ),

            // ── Bloco da Simulação (se houver ganho calculado) ──
            if (grossGain > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.stars_rounded, color: Color(0xFF10B981), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Simulação de Infraestrutura Ativa', style: alnText(10.5, color: kAlnTextSec)),
                          Text(
                            'Ganho de Caixa: + ${brl(grossGain)} / mês · Infra: ${brl(suggestedMonthly)} / mês',
                            style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF10B981)),
                          ),
                        ],
                      ),
                    ),
                    if (roiMultiple > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'ROI ${roiMultiple.toStringAsFixed(1)}x',
                          style: alnText(11, weight: FontWeight.w800, color: const Color(0xFF10B981)),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            // ── Próximo Passo & Data ──
            Builder(
              builder: (context) {
                final nextStep = '${lead['next_step'] ?? ''}'.trim();
                final rawDate = '${lead['next_step_date'] ?? ''}'.trim();
                DateTime? nextDate;
                if (rawDate.isNotEmpty) {
                  nextDate = DateTime.tryParse(rawDate.split('T').first);
                }
                if (nextStep.isEmpty && nextDate == null) {
                  return const SizedBox.shrink();
                }

                final now = DateTime.now();
                final today = DateTime(now.year, now.month, now.day);
                final isToday = nextDate != null &&
                    nextDate.year == today.year &&
                    nextDate.month == today.month &&
                    nextDate.day == today.day;
                final isPast = nextDate != null && nextDate.isBefore(today);

                final String dateLabel;
                final Color dateBgColor;
                final Color dateBorderColor;
                final Color dateTextColor;

                if (nextDate == null) {
                  dateLabel = '';
                  dateBgColor = Colors.transparent;
                  dateBorderColor = Colors.transparent;
                  dateTextColor = Colors.white70;
                } else {
                  final formatted = '${nextDate.day.toString().padLeft(2, '0')}/${nextDate.month.toString().padLeft(2, '0')}/${nextDate.year}';
                  if (isToday) {
                    dateLabel = 'HOJE · $formatted';
                    dateBgColor = const Color(0xFFFBBF24).withValues(alpha: 0.2);
                    dateBorderColor = const Color(0xFFFBBF24);
                    dateTextColor = const Color(0xFFFDE68A);
                  } else if (isPast) {
                    dateLabel = 'ATRASADO · $formatted';
                    dateBgColor = const Color(0xFFEF4444).withValues(alpha: 0.2);
                    dateBorderColor = const Color(0xFFEF4444);
                    dateTextColor = const Color(0xFFFCA5A5);
                  } else {
                    dateLabel = formatted;
                    dateBgColor = const Color(0xFF38BDF8).withValues(alpha: 0.15);
                    dateBorderColor = const Color(0xFF38BDF8).withValues(alpha: 0.4);
                    dateTextColor = const Color(0xFFBAE6FD);
                  }
                }

                return Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isPast
                            ? const Color(0xFFEF4444).withValues(alpha: 0.5)
                            : (isToday ? const Color(0xFFFBBF24).withValues(alpha: 0.5) : const Color(0xFF38BDF8).withValues(alpha: 0.3)),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFF38BDF8).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.next_plan_rounded, color: Color(0xFF38BDF8), size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'PRÓXIMO PASSO',
                                    style: alnText(10.5, weight: FontWeight.w800, color: const Color(0xFF38BDF8)),
                                  ),
                                  if (nextDate != null) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: dateBgColor,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: dateBorderColor),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.calendar_today_rounded, size: 10, color: dateTextColor),
                                          const SizedBox(width: 4),
                                          Text(
                                            dateLabel,
                                            style: alnText(10, weight: FontWeight.w800, color: dateTextColor),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (nextStep.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  nextStep,
                                  style: alnText(12.5, weight: FontWeight.w600, color: Colors.white),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 14),
            const Divider(color: Colors.white10, height: 1),
            const SizedBox(height: 10),

            // ── Botões de Ação na Base ──
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => showLeadDiagnosisDialog(
                    context,
                    lead: lead,
                    onSaved: onRefresh,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                    foregroundColor: const Color(0xFFA78BFA),
                    side: const BorderSide(color: Color(0xFF8B5CF6), width: 1),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.analytics_outlined, size: 15),
                  label: const Text('Diagnóstico (5 Áreas)'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => openCompanyMap(
                    context,
                    '${lead['id']}',
                    '${lead['name']}',
                    categoryLabel: '${lead['market_name'] ?? 'Lead'}',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF00E5FF).withValues(alpha: 0.15),
                    foregroundColor: kBizCyan,
                    side: const BorderSide(color: Color(0xFF00E5FF), width: 1),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.account_tree_outlined, size: 15),
                  label: const Text('Mapa da Empresa'),
                ),
                OutlinedButton.icon(
                  onPressed: () => showLeadSimulatorDialog(
                    context,
                    lead: lead,
                    onSaved: onRefresh,
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF10B981), width: 1),
                    foregroundColor: const Color(0xFF10B981),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.calculate_outlined, size: 15),
                  label: const Text('Simulador de Infraestrutura'),
                ),
                TextButton.icon(
                  onPressed: () => showLeadEditorDialog(
                    context,
                    lead: lead,
                    markets: markets,
                    onSaved: onRefresh,
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Editar'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: const Color(0xFF13151D),
                        title: const Text('Excluir Lead?'),
                        content: Text('Deseja excluir "${lead['name']}"? O histórico e o diagnóstico serão apagados.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                            child: const Text('Excluir'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await ref.read(businessLeadRepositoryProvider).remove('${lead['id']}');
                      onRefresh();
                    }
                  },
                  icon: const Icon(Icons.delete_outline, size: 15),
                  label: const Text('Excluir'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _pillarMetric(String label, String value, IconData icon, Color cor) => Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: cor),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: alnText(10, color: kAlnTextSec),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: alnText(13, weight: FontWeight.w800, color: cor),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );

  Widget _buildAreaStatusMiniCard({
    required String secId,
    required String numero,
    required String titulo,
    required IconData icon,
    required Color color,
    required Map<String, dynamic> diag,
  }) {
    final sMap = leadRow(diag[secId]);
    final hasData = sMap.entries.any((e) => e.key != 'disabled' && '${e.value}'.trim().isNotEmpty);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: hasData ? color.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: hasData ? color.withValues(alpha: 0.45) : Colors.white10,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: hasData ? color : Colors.white38),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$numero · $titulo',
                    style: alnText(11, weight: FontWeight.w700, color: hasData ? Colors.white : Colors.white38),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  hasData ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                  size: 11,
                  color: hasData ? const Color(0xFF10B981) : Colors.white24,
                ),
                const SizedBox(width: 4),
                Text(
                  hasData ? 'Mapeado' : 'Pendente',
                  style: alnText(10, weight: FontWeight.w700, color: hasData ? const Color(0xFF10B981) : Colors.white24),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
