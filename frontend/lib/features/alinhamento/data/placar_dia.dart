import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/alinhamento/data/funil_vendas.dart';

/// Triforce › Placar do Dia: donos de negócio abordados por dia.
/// Servidor: `servidor/src/business/daily-outreach.js`.

/// Meta usada enquanto não há funil de prospecção rodando: 300 abordagens (4 clientes) por mês.
const kMetaPadraoDia = 14;
const kDiasUteisMes = 22;

class DiaPlacar {
  final String dia;
  final int total;
  final int meta;
  const DiaPlacar(this.dia, this.total, this.meta);

  bool get bateu => meta > 0 && total >= meta;
}

String chaveDoDia(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Meta do dia a partir dos funis de prospecção rodando (volume do ciclo tratado como um mês).
({int meta, bool doFunil}) metaDoDia(List<Funil> funis) {
  var mes = 0.0;
  for (final f in funis) {
    if (f.modelo || f.estrategia != 'prospeccao' || f.status != 'rodando' || f.etapas.isEmpty) continue;
    final i = f.etapas.indexWhere((e) => e.medida == 'abordados');
    mes += f.metas()[i < 0 ? 0 : i] ?? 0;
  }
  if (mes <= 0) return (meta: kMetaPadraoDia, doFunil: false);
  return (meta: (mes / kDiasUteisMes).ceil(), doFunil: true);
}

/// Dias úteis seguidos com a meta batida. Fim de semana sem meta não quebra, e hoje só conta se já bateu.
int sequencia(Map<String, DiaPlacar> dias, DateTime hoje) {
  var n = 0;
  for (var i = 0; i < 400; i++) {
    final d = DateTime(hoje.year, hoje.month, hoje.day - i);
    if (dias[chaveDoDia(d)]?.bateu ?? false) {
      n++;
    } else if (i > 0 && d.weekday < DateTime.saturday) {
      break;
    }
  }
  return n;
}

final placarProvider = FutureProvider.autoDispose<Map<String, DiaPlacar>>((ref) async {
  final r = await ref.watch(convexClientProvider).query('alinhamento:listAbordagens', {});
  return {
    for (final d in r as List)
      '${(d as Map)['dia']}': DiaPlacar('${d['dia']}', (d['total'] as num).toInt(), (d['meta'] as num).toInt()),
  };
});

Future<void> marcarAbordagem(ConvexClient client, {required String dia, required int delta, required int meta}) =>
    client.mutation('alinhamento:addAbordagem', {'dia': dia, 'delta': delta, 'meta': meta});
