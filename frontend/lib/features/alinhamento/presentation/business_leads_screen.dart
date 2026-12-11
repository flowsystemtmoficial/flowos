import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business_leads.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'business_lead_card.dart';
import 'business_widgets.dart';
import 'lead_editor_dialog.dart';

class BusinessLeadsScreen extends ConsumerStatefulWidget {
  const BusinessLeadsScreen({super.key});

  @override
  ConsumerState<BusinessLeadsScreen> createState() => _BusinessLeadsScreenState();
}

class _BusinessLeadsScreenState extends ConsumerState<BusinessLeadsScreen> {
  String? _selectedStatus;
  String? _selectedMarketId;

  @override
  Widget build(BuildContext context) {
    final filter = (status: _selectedStatus, marketId: _selectedMarketId);
    final leadsAsync = ref.watch(businessLeadsProvider(filter));
    final marketsAsync = ref.watch(businessMarketsProvider);
    final markets = companyRows(marketsAsync.asData?.value['markets']);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1300),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
        // ── Header Superior com Ações e KPIs ──
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: kBizCyan.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.person_pin_circle_rounded, color: kBizCyan, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pipeline de Leads & Diagnóstico de Negócio',
                          style: alnText(18, weight: FontWeight.w900),
                        ),
                        Text(
                          'Mapeie dores de cada empresa, analise os 3 pilares e simule o valor exato da infraestrutura de IA',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => showLeadEditorDialog(
                      context,
                      markets: markets,
                      onSaved: () => ref.invalidate(businessLeadsProvider),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: kBizCyan,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text('Novo Lead', style: alnText(13, weight: FontWeight.w800, color: Colors.black)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 14),

              // Barra de Filtros
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Filtrar por Status: ', style: alnText(12, color: kAlnTextSec)),
                  ChoiceChip(
                    label: const Text('Todos'),
                    selected: _selectedStatus == null,
                    onSelected: (_) => setState(() => _selectedStatus = null),
                  ),
                  ChoiceChip(
                    label: const Text('01 · Novo'),
                    selected: _selectedStatus == 'novo',
                    onSelected: (_) => setState(() => _selectedStatus = 'novo'),
                  ),
                  ChoiceChip(
                    label: const Text('02 · Diagnóstico'),
                    selected: _selectedStatus == 'diagnostico',
                    onSelected: (_) => setState(() => _selectedStatus = 'diagnostico'),
                  ),
                  ChoiceChip(
                    label: const Text('03 · Proposta'),
                    selected: _selectedStatus == 'proposta',
                    onSelected: (_) => setState(() => _selectedStatus = 'proposta'),
                  ),
                  ChoiceChip(
                    label: const Text('04 · Ganho'),
                    selected: _selectedStatus == 'ganho',
                    onSelected: (_) => setState(() => _selectedStatus = 'ganho'),
                  ),
                  ChoiceChip(
                    label: const Text('05 · Perdido'),
                    selected: _selectedStatus == 'perdido',
                    onSelected: (_) => setState(() => _selectedStatus = 'perdido'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── Lista de Leads ──
        leadsAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (err, _) => Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Color(0xFFEF4444)),
                const SizedBox(width: 12),
                Expanded(child: Text('Erro ao carregar leads: $err', style: alnText(13))),
                TextButton(
                  onPressed: () => ref.invalidate(businessLeadsProvider),
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          ),
          data: (data) {
            final leads = leadRows(data['leads']);
            final summary = leadRow(data['summary']);

            if (leads.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(48),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person_search_rounded, size: 40, color: Colors.white60),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Nenhum lead encontrado',
                      style: alnText(16, weight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Cadastre as empresas que você está prospectando para diagnosticar processos e simular o valor da infraestrutura de IA.',
                      textAlign: TextAlign.center,
                      style: alnText(13, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () => showLeadEditorDialog(
                        context,
                        markets: markets,
                        onSaved: () => ref.invalidate(businessLeadsProvider),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: kBizCyan,
                        foregroundColor: Colors.black,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Cadastrar Primeiro Lead'),
                    ),
                  ],
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cards de KPIs de Leads
                Row(
                  children: [
                    Expanded(
                      child: _kpiCard(
                        'Total de Leads',
                        '${summary['total'] ?? leads.length}',
                        Icons.contacts_outlined,
                        const Color(0xFF38BDF8),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _kpiCard(
                        'Em Diagnóstico',
                        '${summary['diagnostico'] ?? 0}',
                        Icons.analytics_outlined,
                        const Color(0xFFA78BFA),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _kpiCard(
                        'Propostas / Ganhos',
                        '${(summary['proposta'] ?? 0) + (summary['ganho'] ?? 0)}',
                        Icons.verified_outlined,
                        const Color(0xFF10B981),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _kpiCard(
                        'Potencial Adicional',
                        brl(double.tryParse('${summary['total_potential_gain']}') ?? 0.0),
                        Icons.trending_up_rounded,
                        const Color(0xFFFBBF24),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Lista de cards
                for (final lead in leads)
                  BusinessLeadCard(
                    lead: lead,
                    markets: markets,
                    onRefresh: () => ref.invalidate(businessLeadsProvider),
                  ),
              ],
            );
          },
        ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpiCard(String label, String value, IconData icon, Color cor) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cor.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(icon, color: cor, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: alnText(11, color: kAlnTextSec)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: alnText(15, weight: FontWeight.w900, color: cor),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
