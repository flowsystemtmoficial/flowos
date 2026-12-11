import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import '../data/business_growth.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'business_forms.dart';
import 'business_growth_actions.dart';
import 'business_growth_project.dart';

class BizGrowthWorkspace extends ConsumerStatefulWidget {
  final BusinessData data;
  const BizGrowthWorkspace({super.key, required this.data});
  @override
  ConsumerState<BizGrowthWorkspace> createState() => _BizGrowthWorkspaceState();
}

class _BizGrowthWorkspaceState extends ConsumerState<BizGrowthWorkspace> {
  String search = '', period = DateTime.now().toIso8601String().substring(0, 7);
  Future<void> newInfrastructure(Map<String, dynamic>? client) async {
    final id = await showDialog<String>(
      context: context,
      builder: (_) => BizInfraDialog(modules: widget.data.modules),
    );
    if (id == null) return;
    try {
      await ref
          .read(businessRepositoryProvider)
          .growthAction('saveBusinessJourney', {
            'infrastructure_id': id,
            'client_id': client?['id'],
            'stage': 'diagnostico',
            'execution_mode': 'planejamento',
          });
      ref.invalidate(businessProvider);
    } catch (error) {
      if (mounted) avisoBiz(context, error);
    }
  }

  Widget projects(Iterable<BizInfra> infras) => Column(
    children: [
      for (final infra in infras)
        BizGrowthProject(
          key: ValueKey(infra.id),
          data: widget.data,
          infra: infra,
          period: period,
        ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final clients = growthRows(data.growth, 'clients')
        .where(
          (row) => row['name'].toString().toLowerCase().contains(
            search.toLowerCase(),
          ),
        )
        .toList();
    final months = {
      DateTime.now().toIso8601String().substring(0, 7),
      period,
      for (final row in growthRows(data.growth, 'finance'))
        row['occurred_on'].toString().substring(0, 7),
      for (final row in growthRows(data.growth, 'results'))
        row['period'].toString().substring(0, 7),
    }.toList()..sort((a, b) => b.compareTo(a));
    final cash = growthCash(
      growthRows(
        data.growth,
        'finance',
      ).where((row) => row['occurred_on'].toString().startsWith(period)),
    );
    final unlinked = data.infrastructures.where(
      (infra) => growthJourney(data.growth, infra.id)?['client_id'] == null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Clientes · jornada de crescimento',
          style: alnText(21, weight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Diagnóstico → proposta → contratação → implantação → operação → resultado → expansão',
          style: alnText(13, color: kAlnTextSec),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () => editGrowthClient(context),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Novo cliente'),
            ),
            OutlinedButton.icon(
              onPressed: () => newInfrastructure(null),
              icon: const Icon(Icons.add),
              label: const Text('Nova infraestrutura'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        BizCard(
          color: kBizGreen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: period,
                decoration: const InputDecoration(
                  labelText: 'Período do financeiro e resultados',
                ),
                items: [
                  for (final month in months)
                    DropdownMenuItem(value: month, child: Text(month)),
                ],
                onChanged: (value) => setState(() => period = value ?? period),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  Text('Recebido: ${brl(cash['income']!)}', style: alnText(15)),
                  Text(
                    'Custos realizados: ${brl(cash['expenses']!)}',
                    style: alnText(15),
                  ),
                  Text(
                    'Saldo registrado: ${brl(cash['balance']!)}',
                    style: alnText(15, weight: FontWeight.w700),
                  ),
                ],
              ),
              Text(
                'Previsto: ${brl(cash['planned_income']!)} de entradas · ${brl(cash['planned_expenses']!)} de saídas. Propostas, receita manual e custos estimados das conexões não entram automaticamente no caixa.',
                style: alnText(12, color: kAlnTextSec),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            labelText: 'Buscar cliente',
          ),
          onChanged: (value) => setState(() => search = value),
        ),
        const SizedBox(height: 14),
        if (clients.isEmpty)
          Text(
            'Cadastre um cliente para reunir diagnóstico, propostas, entrega e resultados.',
            style: alnText(14, color: kAlnTextSec),
          ),
        for (final client in clients)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: BizCard(
              color: kBizCyan,
              child: ExpansionTile(
                key: PageStorageKey('business-client-${client['id']}'),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  client['name'].toString(),
                  style: alnText(17, weight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${client['status']} · ${data.infrastructures.where((infra) => growthJourney(data.growth, infra.id)?['client_id'] == client['id']).length} infraestruturas',
                  style: alnText(12, color: kAlnTextSec),
                ),
                children: [
                  if ((client['contact'] ?? '').toString().isNotEmpty)
                    Text(client['contact'].toString(), style: alnText(13)),
                  if ((client['notes'] ?? '').toString().isNotEmpty)
                    Text(
                      client['notes'].toString(),
                      style: alnText(13, color: kAlnTextSec),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => editGrowthClient(context, client),
                        child: const Text('Editar cliente'),
                      ),
                      TextButton(
                        onPressed: () => newInfrastructure(client),
                        child: const Text('Nova infraestrutura deste cliente'),
                      ),
                    ],
                  ),
                  projects(
                    data.infrastructures.where(
                      (infra) =>
                          growthJourney(data.growth, infra.id)?['client_id'] ==
                          client['id'],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (unlinked.isNotEmpty) ...[
          Text(
            'Infraestruturas para vincular a um cliente',
            style: alnText(16, weight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          projects(unlinked),
        ],
        if (growthRows(data.growth, 'audit').isNotEmpty)
          ExpansionTile(
            title: const Text('Histórico de alterações'),
            subtitle: const Text('Últimos 50 registros desta conta'),
            children: [
              for (final event in growthRows(data.growth, 'audit'))
                ListTile(
                  dense: true,
                  title: Text(
                    growthAuditLabel(event),
                    style: alnText(12),
                  ),
                  subtitle: Text(
                    '${event['created_at']}',
                    style: alnText(11, color: kAlnTextSec),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
