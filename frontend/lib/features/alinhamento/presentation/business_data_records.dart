import 'package:flutter/material.dart';
import 'business_data_labels.dart';

class InfrastructureDataRecords extends StatelessWidget {
  final List<dynamic> rows;
  final VoidCallback? next;
  const InfrastructureDataRecords({super.key, required this.rows, this.next});
  String value(String key, Object? input) {
    if (input == null) return 'Não informado';
    if (input is bool) return input ? 'Sim' : 'Não';
    if (input is List) return input.join(', ');
    if (key.endsWith('_cents') ||
        [
          'expected_amount',
          'paid_amount',
          'monthly_amount',
          'final_amount',
          'amount',
        ].contains(key)) {
      final cents = num.tryParse('$input');
      if (cents != null) {
        return 'R\$ ${(cents / 100).toStringAsFixed(2).replaceAll('.', ',')}';
      }
    }
    return const {
          'in': 'Recebida',
          'out': 'Enviada',
          'active': 'Ativo',
          'inactive': 'Inativo',
          'paid': 'Pago',
          'pending': 'Pendente',
          'late': 'Atrasado',
          'cancelled': 'Cancelado',
        }['$input'] ??
        '$input';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (rows.isEmpty) const Text('Nenhum registro disponível nesta fonte.'),
      for (final row in rows)
        Builder(
          builder: (context) {
            final data = Map<String, dynamic>.from(row['data'] as Map);
            final title =
            '${data['name'] ?? data['title'] ?? data['member_name'] ?? data['contact_name'] ?? data['reference_month'] ?? data['display_body'] ?? data['body'] ?? 'Registro'}';
            return ExpansionTile(
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              children: [
                for (final item in data.entries.where(
                  (e) =>
                      e.key != 'id' &&
                      !e.key.endsWith('_id') &&
                      infrastructureFieldLabels.containsKey(e.key),
                ))
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 12,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: SelectableText(
                        '${infrastructureFieldLabels[item.key]}: ${value(item.key, item.value)}',
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      if (next != null)
        TextButton(onPressed: next, child: const Text('Próxima página')),
    ],
  );
}
