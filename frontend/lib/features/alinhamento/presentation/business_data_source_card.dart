import 'package:flutter/material.dart';
import '../data/business_data_source.dart';
import 'alinhamento_theme.dart';

class BusinessDataSourceCard extends StatelessWidget {
  final BusinessDataSource source;
  final VoidCallback onOpen;
  const BusinessDataSourceCard({
    super.key,
    required this.source,
    required this.onOpen,
  });
  @override
  Widget build(BuildContext context) {
    final date = source.lastSyncAt?.toLocal();
    final formatted = date == null
        ? 'Primeira importação ainda não concluída'
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} às ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Conector FitFlow · ${source.organization}',
            style: alnText(13, weight: FontWeight.w700),
          ),
          Text(
            'Módulo reconhecido automaticamente · ${source.label}',
            style: alnText(
              12,
              color: source.state == 'ready'
                  ? const Color(0xFF34D399)
                  : const Color(0xFFFBBF24),
            ),
          ),
          Text(
            'Última sincronização: $formatted',
            style: alnText(12, color: kAlnTextSec),
          ),
          if (!['revoked', 'unavailable'].contains(source.state))
            Text(
              '${source.records} registros · ${source.availableSources} fontes disponíveis',
              style: alnText(12, color: kAlnTextSec),
            ),
          if (source.unavailableSources > 0)
            Text(
              '${source.unavailableSources} fontes indisponíveis',
              style: alnText(12, color: Colors.orangeAccent),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.storage_outlined, size: 17),
              label: const Text('Consultar dados e sincronização'),
            ),
          ),
        ],
      ),
    );
  }
}
