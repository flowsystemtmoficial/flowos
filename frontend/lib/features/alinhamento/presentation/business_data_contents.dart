import 'package:flutter/material.dart';
import 'business_data_labels.dart';
import 'business_data_records.dart';

class BusinessDataContents extends StatelessWidget {
  final Map<String, dynamic> data;
  final List<dynamic> records;
  final String? dataset;
  final bool busy;
  final VoidCallback onSync, onDisconnect, onMemory;
  final VoidCallback? onNext;
  final ValueChanged<String?> onDataset;
  const BusinessDataContents({
    super.key,
    required this.data,
    required this.records,
    this.dataset,
    required this.busy,
    required this.onSync,
    required this.onDisconnect,
    required this.onMemory,
    this.onNext,
    required this.onDataset,
  });
  @override
  Widget build(BuildContext context) {
    final connection = data['connection'] as Map;
    final datasets = data['datasets'] as List? ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('CT: ${connection['organizationName']}'),
        Text(
          'Último ciclo concluído: ${connection['lastSyncAt'] ?? 'Primeira importação em andamento'}',
        ),
        if (connection['syncing'] == true)
          const Text('Importação em andamento, por lotes.'),
        if (connection['lastError'] != null)
          Text(
            '${connection['lastError']}',
            style: const TextStyle(color: Colors.orangeAccent),
          ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: busy ? null : onSync,
              child: const Text('Solicitar sincronização'),
            ),
            TextButton(
              onPressed: busy ? null : onDisconnect,
              child: const Text('Desconectar'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final d in datasets)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(
              '${infrastructureDatasetLabels[d['id']] ?? d['id']}: ${d['available'] == false ? 'fonte indisponível' : (data['counts'] as List? ?? []).where((c) => c['dataset'] == d['id']).firstOrNull?['count'] ?? 'aguardando importação'}',
            ),
          ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: dataset,
          decoration: const InputDecoration(labelText: 'Consultar registros'),
          items: [
            for (final d in datasets)
              DropdownMenuItem(
                value: d['id'].toString(),
                child: Text(
                  infrastructureDatasetLabels[d['id']] ?? d['id'].toString(),
                ),
              ),
          ],
          onChanged: busy ? null : onDataset,
        ),
        InfrastructureDataRecords(rows: records, next: onNext),
        const Divider(),
        const Text('Memória do negócio · informações conferidas'),
        TextButton(
          onPressed: busy ? null : onMemory,
          child: const Text('Adicionar regra ou procedimento'),
        ),
        for (final fact in data['memory'] as List? ?? [])
          ListTile(
            title: Text('${fact['title']}'),
            subtitle: Text(
              '${fact['content']}\nOrigem: ${fact['evidence']}\nConferido por: ${fact['approved_by']}',
            ),
          ),
        const Divider(),
        const Text('Histórico do processo · últimas 30 observações'),
        const Text(
          'A importação registra o que já existia. Mudanças mostram quando foram observadas; não representam datas históricas reconstruídas.',
        ),
        for (final event in data['events'] as List? ?? [])
          Text(
            '${infrastructureDatasetLabels[event['dataset']] ?? event['dataset']} · ${const {'imported': 'Importado', 'changed': 'Alteração observada', 'removed': 'Removido na origem'}[event['kind']] ?? event['kind']} · ${event['observed_at']}${event['kind'] == 'changed' ? ' · ${event['previous_status'] ?? '—'} → ${event['current_status'] ?? '—'}' : ''}',
          ),
      ],
    );
  }
}

class InfrastructureDataHeader extends StatelessWidget {
  final String name;
  const InfrastructureDataHeader({super.key, required this.name});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Dados do negócio · $name',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      const Text(
        'FitFlow → base de contexto da infraestrutura. Dados por CT, sem ativar IA ou alterar o financeiro.',
      ),
    ],
  );
}
