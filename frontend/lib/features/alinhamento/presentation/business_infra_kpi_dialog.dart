import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

/// Modal para definir o KPI Único da Infraestrutura (North Star Metric) com ciclo estrito de 30 dias.
class BizInfraKpiDialog extends ConsumerStatefulWidget {
  final BizInfra infra;

  const BizInfraKpiDialog({super.key, required this.infra});

  @override
  ConsumerState<BizInfraKpiDialog> createState() => _BizInfraKpiDialogState();
}

class _BizInfraKpiDialogState extends ConsumerState<BizInfraKpiDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _methodCtrl;
  late final TextEditingController _targetCtrl;
  late final TextEditingController _currentCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _scopeNotesCtrl;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final kpi = widget.infra.primaryKpi;
    _nameCtrl = TextEditingController(text: (kpi['name'] ?? '').toString());
    _methodCtrl = TextEditingController(text: (kpi['measurement_method'] ?? '').toString());
    _targetCtrl = TextEditingController(
      text: (kpi['target_value'] as num?) != null ? (kpi['target_value'] as num).toString() : '',
    );
    _currentCtrl = TextEditingController(
      text: (kpi['current_value'] as num?) != null ? (kpi['current_value'] as num).toString() : '',
    );
    _unitCtrl = TextEditingController(text: (kpi['unit'] ?? '').toString());
    _scopeNotesCtrl = TextEditingController(text: (kpi['scope_notes'] ?? '').toString());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _methodCtrl.dispose();
    _targetCtrl.dispose();
    _currentCtrl.dispose();
    _unitCtrl.dispose();
    _scopeNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final targetVal = double.tryParse(_targetCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final currentVal = double.tryParse(_currentCtrl.text.replaceAll(',', '.')) ?? 0.0;

    final primaryKpiPayload = {
      'name': _nameCtrl.text.trim(),
      'measurement_method': _methodCtrl.text.trim(),
      'target_value': targetVal,
      'current_value': currentVal,
      'unit': _unitCtrl.text.trim().isEmpty ? 'unidades' : _unitCtrl.text.trim(),
      'period_days': 30,
      'scope_notes': _scopeNotesCtrl.text.trim(),
      'is_measurable_in_30_days': true,
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      final repo = ref.read(businessRepositoryProvider);
      await repo.salvar('infrastructure', {
        'id': widget.infra.id,
        'name': widget.infra.name,
        'description': widget.infra.description,
        'client': widget.infra.client,
        'environment': widget.infra.environment,
        'status': widget.infra.status,
        'revenue': widget.infra.revenue,
        'primary_kpi': primaryKpiPayload,
      }, id: widget.infra.id);

      ref.invalidate(businessProvider);

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎯 KPI Único de 30 dias salvo com sucesso!'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar KPI: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF1E293B)),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 760),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFF1E293B))),
                gradient: LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.track_changes_rounded, color: Color(0xFF38BDF8), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'KPI Único da Infraestrutura',
                          style: alnText(17, weight: FontWeight.w800, color: Colors.white),
                        ),
                        Text(
                          widget.infra.name,
                          style: alnText(12.5, color: const Color(0xFF94A3B8)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Banner Regra de Ouro (MUITO DESTACADO)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF312E81), Color(0xFF1E1B4B)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.6)),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.timer_outlined, color: Color(0xFFA5B4FC), size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'REGRA DE OURO DA INFRAESTRUTURA',
                                    style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFFA5B4FC)),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Deve ser mensurável em 30 dias. Se não der para medir em trinta dias, mude o escopo até dar.',
                                    style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Toda infraestrutura precisa de um número único que define seu valor para o cliente. Evite métricas de vaidade ou ciclos longos de maturidade.',
                                    style: alnText(11.5, color: const Color(0xFFC7D2FE)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Campo: Nome do KPI Único
                      Text('Qual é o número único mais importante?', style: alnText(13, weight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _nameCtrl,
                        style: alnText(13.5),
                        decoration: alnInputDecoration(
                          label: 'Nome do KPI Único (North Star)',
                          hint: 'Ex.: Leads convertidos em agendamentos qualificados em < 5 min',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Defina o número único da infra.' : null,
                      ),
                      const SizedBox(height: 16),

                      // Campos: Meta, Realizado e Unidade
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Meta em 30 dias', style: alnText(12, weight: FontWeight.w700)),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _targetCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: alnText(13.5),
                                  decoration: alnInputDecoration(
                                    label: 'Meta (Target 30d)',
                                    hint: 'Ex.: 50',
                                  ),
                                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe a meta.' : null,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Realizado atual', style: alnText(12, weight: FontWeight.w700)),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _currentCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: alnText(13.5),
                                  decoration: alnInputDecoration(
                                    label: 'Realizado (Atual)',
                                    hint: 'Ex.: 32',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Unidade de medida', style: alnText(12, weight: FontWeight.w700)),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: _unitCtrl,
                                  style: alnText(13.5),
                                  decoration: alnInputDecoration(
                                    label: 'Unidade',
                                    hint: 'Ex.: agendamentos, %, R\$',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Campo: Como será medido
                      Text('Como ele será medido?', style: alnText(13, weight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _methodCtrl,
                        maxLines: 3,
                        style: alnText(13),
                        decoration: alnInputDecoration(
                          label: 'Método de medição & Fonte de dados',
                          hint: 'Ex.: Webhook do n8n disparado ao confirmar presença no Google Calendar cruzado com leads gerados pela IA no WhatsApp nos últimos 30 dias.',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Explique como o número será medido em 30 dias.' : null,
                      ),
                      const SizedBox(height: 16),

                      // Campo: Ajuste de escopo para caber em 30 dias
                      Text('Ajuste de escopo (se não couber em 30 dias)', style: alnText(13, weight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        'Se a métrica original demorava mais de 30 dias (ex: faturamento liquidado após 90 dias), corte o escopo para um indicador antecedente confiável mensurável no mês 1.',
                        style: alnText(11.5, color: const Color(0xFF94A3B8)),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _scopeNotesCtrl,
                        maxLines: 2,
                        style: alnText(13),
                        decoration: alnInputDecoration(
                          label: 'Recorte de escopo realizado',
                          hint: 'Ex.: Em vez de esperar o contrato anual ser pago, medimos o agendamento comparecido qualificado pelo vendedor.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFF1E293B))),
                color: Color(0xFF090D16),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _saving ? null : _salvar,
                    icon: _saving
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(_saving ? 'Salvando...' : 'Salvar KPI Único'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Diálogo com o Relatório Mensal Executivo da Infraestrutura.
/// A PRIMEIRA LINHA, ANTES DE QUALQUER OUTRA COISA, É O NÚMERO ÚNICO (KPI).
class BizInfraMonthlyReportDialog extends StatelessWidget {
  final BizInfra infra;
  final BusinessData? data;

  const BizInfraMonthlyReportDialog({super.key, required this.infra, this.data});

  String _buildReportText() {
    final buffer = StringBuffer();

    // 1. PRIMEIRA LINHA ANTES DE QUALQUER OUTRA COISA:
    if (infra.hasPrimaryKpi) {
      final prog = infra.kpiProgressPct != null ? '${infra.kpiProgressPct!.toStringAsFixed(1)}%' : 'N/D';
      final status = infra.isKpiAchieved ? 'META ATINGIDA' : 'EM ANDAMENTO';
      buffer.writeln('🎯 KPI ÚNICO (30 DIAS): ${infra.kpiName} = ${infra.kpiCurrent} / ${infra.kpiTarget} ${infra.kpiUnit} ($prog da meta · $status)');
      buffer.writeln('COMO É MEDIDO: ${infra.kpiMeasurementMethod}');
      if (infra.kpiScopeNotes.isNotEmpty) {
        buffer.writeln('RECORTE DE ESCOPO (30 DIAS): ${infra.kpiScopeNotes}');
      }
    } else {
      buffer.writeln('🎯 KPI ÚNICO (30 DIAS): Não definido ainda. (Necessário calibrar para medir em 30 dias)');
    }

    buffer.writeln();
    buffer.writeln('====================================================');
    buffer.writeln('RELATÓRIO MENSAL EXECUTIVO · INFRAESTRUTURA DE IA');
    buffer.writeln('====================================================');
    buffer.writeln('Stack: ${infra.name}');
    buffer.writeln('Cliente: ${infra.client.isEmpty ? "Não informado" : infra.client}');
    buffer.writeln('Ambiente: ${infra.environment.toUpperCase()} | Status: ${infra.status.toUpperCase()}');
    buffer.writeln('Ciclo de Auditoria: 30 dias');
    buffer.writeln('Data de Emissão: ${DateTime.now().day.toString().padLeft(2, '0')}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().year}');
    buffer.writeln();

    buffer.writeln('📊 BALANÇO FINANCEIRO DA INFRAESTRUTURA:');
    buffer.writeln('• Receita Mensal: R\$ ${infra.revenue.toStringAsFixed(2)}');
    buffer.writeln('• Custo de Operação: R\$ ${infra.monthlyCost.toStringAsFixed(2)}');
    buffer.writeln('• Margem Líquida: R\$ ${infra.margin.toStringAsFixed(2)} (${infra.marginPct != null ? infra.marginPct!.toStringAsFixed(1) : 0}%)');
    buffer.writeln('• Modelo de Cobrança: ${infra.commercial.pricingModelLabel}');
    buffer.writeln();

    buffer.writeln('🏗️ ESTADO DE PRONTIDÃO TÉCNICA:');
    buffer.writeln('• Prontidão de Conexões: ${infra.readiness.state.name.toUpperCase()} (${infra.readiness.activeCount}/${infra.readiness.totalCount} ativos)');
    if (infra.readiness.provides.isNotEmpty) {
      buffer.writeln('• Entregas Validadas: ${infra.readiness.provides.join(", ")}');
    }
    if (infra.readiness.openNeeds.isNotEmpty) {
      buffer.writeln('• Gargalos Pendentes: ${infra.readiness.openNeeds.join(", ")}');
    }
    buffer.writeln();

    buffer.writeln('📌 NOTA EXECUTIVA DE GESTÃO:');
    buffer.writeln('Este relatório prioriza a North Star Metric acordada para o ciclo de 30 dias.');
    buffer.writeln('Qualquer desvio na meta é corrigido por ajuste de escopo e automação nas camadas operacionais.');

    return buffer.toString();
  }

  void _copyToClipboard(BuildContext context) {
    final text = _buildReportText();
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('📋 Relatório copiado para a área de transferência!'),
        backgroundColor: Color(0xFF0284C7),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = _buildReportText();
    final pct = infra.kpiProgressPct;

    return Dialog(
      backgroundColor: const Color(0xFF0B0F19),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF1E293B)),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 820),
        child: Column(
          children: [
            // Header do Relatório
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFF1E293B))),
                color: Color(0xFF0F172A),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.4)),
                    ),
                    child: const Icon(Icons.assignment_outlined, color: Color(0xFF34D399), size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Relatório Mensal da Infraestrutura',
                          style: alnText(17, weight: FontWeight.w800, color: Colors.white),
                        ),
                        Text(
                          '${infra.name} · Gerado para diretoria & cliente',
                          style: alnText(12.5, color: const Color(0xFF94A3B8)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Visualização em destaque do KPI Único na primeira linha
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Box de destaque supremo: 1ª LINHA
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: infra.isKpiAchieved
                              ? [const Color(0xFF064E3B), const Color(0xFF022C22)]
                              : [const Color(0xFF1E1B4B), const Color(0xFF0F172A)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: infra.isKpiAchieved ? const Color(0xFF10B981) : const Color(0xFF6366F1),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (infra.isKpiAchieved ? const Color(0xFF10B981) : const Color(0xFF6366F1))
                                .withValues(alpha: 0.2),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: infra.isKpiAchieved ? const Color(0xFF10B981) : const Color(0xFF6366F1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '1ª LINHA DO RELATÓRIO · KPI ÚNICO',
                                  style: alnText(11, weight: FontWeight.w800, color: Colors.white),
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.timer_outlined, size: 14, color: Colors.white70),
                                    const SizedBox(width: 4),
                                    Text('Ciclo de 30 dias', style: alnText(11, color: Colors.white70)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            infra.hasPrimaryKpi ? infra.kpiName : 'Nenhum KPI único definido ainda',
                            style: alnText(18, weight: FontWeight.w800, color: Colors.white),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${infra.kpiCurrent}',
                                style: alnText(32, weight: FontWeight.w900, color: infra.isKpiAchieved ? const Color(0xFF34D399) : const Color(0xFF818CF8)),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6, left: 6),
                                child: Text(
                                  '/ ${infra.kpiTarget} ${infra.kpiUnit}',
                                  style: alnText(15, color: const Color(0xFFCBD5E1), weight: FontWeight.w600),
                                ),
                              ),
                              const Spacer(),
                              if (pct != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: (infra.isKpiAchieved ? const Color(0xFF10B981) : const Color(0xFF6366F1))
                                        .withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${pct.toStringAsFixed(1)}% alc.',
                                    style: alnText(14, weight: FontWeight.w800, color: Colors.white),
                                  ),
                                ),
                            ],
                          ),
                          if (pct != null) ...[
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (pct / 100).clamp(0.0, 1.0),
                                minHeight: 6,
                                backgroundColor: Colors.white12,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  infra.isKpiAchieved ? const Color(0xFF34D399) : const Color(0xFF818CF8),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.analytics_outlined, size: 16, color: Color(0xFF94A3B8)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Medição: ${infra.kpiMeasurementMethod.isNotEmpty ? infra.kpiMeasurementMethod : "Não configurada"}',
                                    style: alnText(12, color: const Color(0xFFE2E8F0)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Pré-visualização do texto formatado completo
                    Row(
                      children: [
                        const Icon(Icons.text_snippet_outlined, size: 16, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 8),
                        Text(
                          'Texto formatado pronto para envio:',
                          style: alnText(13, weight: FontWeight.w700, color: const Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF030712),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF1E293B)),
                      ),
                      child: SelectableText(
                        text,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          height: 1.45,
                          color: Color(0xFFE2E8F0),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFF1E293B))),
                color: Color(0xFF0F172A),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      showDialog(
                        context: context,
                        builder: (_) => BizInfraKpiDialog(infra: infra),
                      );
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Calibrar KPI'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0284C7),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                    onPressed: () => _copyToClipboard(context),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copiar Relatório Mensal'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Card de exibição do KPI Único para ser embutido dentro de BizStackCard.
class BizInfraKpiCard extends StatelessWidget {
  final BizInfra infra;

  const BizInfraKpiCard({super.key, required this.infra});

  @override
  Widget build(BuildContext context) {
    final hasKpi = infra.hasPrimaryKpi;
    final pct = infra.kpiProgressPct;

    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1424),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: hasKpi
              ? (infra.isKpiAchieved ? const Color(0xFF10B981).withValues(alpha: 0.6) : const Color(0xFF38BDF8).withValues(alpha: 0.4))
              : const Color(0xFF334155),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: (hasKpi ? const Color(0xFF0284C7) : const Color(0xFF475569)).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: (hasKpi ? const Color(0xFF38BDF8) : const Color(0xFF64748B)).withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.track_changes_rounded,
                      size: 13,
                      color: hasKpi ? const Color(0xFF38BDF8) : const Color(0xFF94A3B8),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'KPI ÚNICO (30 DIAS)',
                      style: alnText(
                        10.5,
                        weight: FontWeight.w800,
                        color: hasKpi ? const Color(0xFF38BDF8) : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: const Color(0xFF38BDF8),
                ),
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => BizInfraKpiDialog(infra: infra),
                ),
                icon: const Icon(Icons.tune_rounded, size: 14),
                label: Text(hasKpi ? 'Calibrar' : 'Definir', style: alnText(11.5, weight: FontWeight.w600)),
              ),
              const SizedBox(width: 6),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.15),
                  foregroundColor: const Color(0xFF34D399),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => BizInfraMonthlyReportDialog(infra: infra),
                ),
                icon: const Icon(Icons.assignment_outlined, size: 14),
                label: Text('Relatório Mensal', style: alnText(11.5, weight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (hasKpi) ...[
            Text(
              infra.kpiName,
              style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  '${infra.kpiCurrent}',
                  style: alnText(16, weight: FontWeight.w800, color: infra.isKpiAchieved ? const Color(0xFF34D399) : const Color(0xFF38BDF8)),
                ),
                Text(
                  ' / ${infra.kpiTarget} ${infra.kpiUnit}',
                  style: alnText(12.5, color: const Color(0xFF94A3B8)),
                ),
                const Spacer(),
                if (pct != null)
                  Text(
                    '${pct.toStringAsFixed(1)}% da meta',
                    style: alnText(12, weight: FontWeight.w700, color: infra.isKpiAchieved ? const Color(0xFF34D399) : const Color(0xFF38BDF8)),
                  ),
              ],
            ),
            if (pct != null) ...[
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: (pct / 100).clamp(0.0, 1.0),
                  minHeight: 4,
                  backgroundColor: Colors.white10,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    infra.isKpiAchieved ? const Color(0xFF34D399) : const Color(0xFF38BDF8),
                  ),
                ),
              ),
            ],
            if (infra.kpiMeasurementMethod.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Medição: ${infra.kpiMeasurementMethod}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: alnText(11, color: const Color(0xFF64748B)),
              ),
            ],
          ] else ...[
            Text(
              'Nenhum número único importante configurado para medir o sucesso desta infraestrutura em 30 dias.',
              style: alnText(12, color: const Color(0xFF94A3B8)),
            ),
          ],
        ],
      ),
    );
  }
}
