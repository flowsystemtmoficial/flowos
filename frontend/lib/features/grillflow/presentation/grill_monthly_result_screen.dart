import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/core/widgets/flow_header.dart';
import 'package:flow_os/features/grillflow/presentation/grill_theme.dart';

typedef _Numbers = Map<String, dynamic>;

/// Resultado de um mês comparado ao anterior (`grill:reports:monthlyResult`). Só administrador.
class GrillMonthlyResultScreen extends ConsumerStatefulWidget {
  const GrillMonthlyResultScreen({super.key});

  @override
  ConsumerState<GrillMonthlyResultScreen> createState() => _GrillMonthlyResultScreenState();
}

class _GrillMonthlyResultScreenState extends ConsumerState<GrillMonthlyResultScreen> {
  static final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  static final _percent = NumberFormat('0.0', 'pt_BR');

  /// Meses atrás em relação ao atual.
  int _back = 0;
  late Future<Map<String, dynamic>> _result = _load();

  static DateTime _monthAt(int back) {
    // Horário de Brasília, como o servidor.
    final now = DateTime.now().toUtc().subtract(const Duration(hours: 3));
    return DateTime(now.year, now.month - back);
  }

  Future<Map<String, dynamic>> _load() async {
    final result = await ref.read(convexClientProvider).query('grill:reports:monthlyResult', <String, dynamic>{
      'month': DateFormat('yyyy-MM').format(_monthAt(_back)),
    });
    return Map<String, dynamic>.from(result as Map);
  }

  static String _money(dynamic v) => v is num ? _currency.format(v) : 'sem dados';
  static String _pct(dynamic v) => v is num ? '${_percent.format(v)}%' : 'sem dados';

  static final List<(String, String Function(_Numbers))> _rows = [
    ('Faturamento', (n) => _money(n['revenue'])),
    ('Pedidos', (n) => '${n['orders'] ?? 0}'),
    ('Ticket médio', (n) => _money(n['ticket'])),
    ('Cancelamentos', (n) => '${n['cancelledCount'] ?? 0} · ${_money(n['cancelledTotal'])}'),
    ('CMV (itens com ficha técnica)', (n) => _pct(n['cmvPct'])),
    ('Cobertura do CMV', (n) => _pct(n['cmvCoveragePct'])),
    ('Lucro líquido (DRE, mês inteiro)', (n) => _money(n['netProfit'])),
  ];

  @override
  Widget build(BuildContext context) {
    final primary = grillPrimary(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const FlowHeader(title: 'Resultado do mês', icon: Icons.insights_rounded),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButton<int>(
            value: _back,
            dropdownColor: const Color(0xFF161B22),
            style: const TextStyle(color: Colors.white),
            items: [
              for (var back = 0; back < 6; back++)
                DropdownMenuItem(value: back, child: Text(DateFormat('MM/yyyy').format(_monthAt(back)))),
            ],
            onChanged: (back) => setState(() {
              _back = back ?? 0;
              _result = _load();
            }),
          ),
          const SizedBox(height: 16),
          FutureBuilder<Map<String, dynamic>>(
            future: _result,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return Center(child: CircularProgressIndicator(color: primary));
              }
              if (snapshot.hasError) {
                return Text('Erro ao carregar: ${snapshot.error}', style: const TextStyle(color: Colors.white));
              }
              final data = snapshot.data!;
              final current = Map<String, dynamic>.from(data['current'] as Map);
              final previous = Map<String, dynamic>.from(data['previous'] as Map);
              final previousLabel = data['partial'] == true ? 'Mês anterior, mesmo período' : 'Mês anterior';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (label, format) in _rows)
                    Card(
                      color: const Color(0xFF161B22),
                      child: ListTile(
                        title: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                        subtitle: Text(
                          format(current),
                          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(previousLabel, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                            Text(format(previous), style: const TextStyle(color: Colors.white70)),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 120),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
