import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'alinhamento_repository.dart';
import 'meses.dart' show AnoRegistro;

/// Escopo do Plano Odisseia de uma BU: a BU inteira (`produto` vazio) ou um produto dela.
class OdisseiaEscopo {
  final String key; // chave da BU (infra), ex.: 'imobgrowth'
  final String produto; // '' = BU inteira
  final String titulo; // ex.: 'ImobGrowth · App'
  const OdisseiaEscopo({required this.key, this.produto = '', required this.titulo});

  /// Nível mais alto: a Odisseia da Empresa (acima das infras).
  static const empresa = OdisseiaEscopo(key: kOdisseiaEmpresaKey, titulo: 'Empresa');
}

/// Chave da Empresa no servidor (`EMPRESA_KEY` em `servidor/src/business/bu-odisseia.js`).
const kOdisseiaEmpresaKey = 'empresa';

/// A Odisseia das BUs começa em 2027 e dura 5 anos (2027–2031).
const kOdisseiaBuAnoInicio = 2027;
const kOdisseiaBuAnos = 5;

/// Alvos de um trimestre (chave no servidor, rótulo). Guardados em `temasTrimestres['<chave>_q<t>']`.
const kOdisseiaAlvos = <(String, String)>[('objetivos', 'Objetivos'), ('metas', 'Metas'), ('projetos', 'Projetos Alvo')];

List<String> odisseiaAlvos(Map<dynamic, dynamic> temas, String tipo, int trimestre) {
  final v = temas['${tipo}_q$trimestre'];
  return v is List ? [for (final e in v) '$e'] : const [];
}

/// Chave do ano no provider: `bu` vazio = Odisseia pessoal.
typedef OdisseiaChave = ({int ano, String bu, String produto});

OdisseiaChave odisseiaChave(int ano, OdisseiaEscopo? e) => (ano: ano, bu: e?.key ?? '', produto: e?.produto ?? '');

/// Um ano da Odisseia: pessoal (`alinhamento:getAno`) ou de BU/produto (`alinhamento:getBuOdisseia`).
final anoOdisseiaProvider = FutureProvider.autoDispose.family<AnoRegistro, OdisseiaChave>((ref, c) async {
  if (c.bu.isEmpty) return ref.watch(alinhamentoRepositoryProvider).getAno(c.ano);
  final r = await ref.watch(convexClientProvider).query('alinhamento:getBuOdisseia', {'key': c.bu, 'produto': c.produto, 'ano': c.ano});
  return AnoRegistro(Map<String, dynamic>.from(r as Map));
});

/// Grava uma edição da Odisseia (mesmos nomes de ação e argumentos nos dois modos).
Future<void> salvarOdisseia(WidgetRef ref, OdisseiaEscopo? e, String acao, Map<String, dynamic> data) {
  if (e == null) return ref.read(alinhamentoRepositoryProvider).acaoDia(acao, data);
  return ref.read(convexClientProvider).mutation('alinhamento:saveBuOdisseia', {
    ...data,
    'key': e.key,
    'produto': e.produto,
    'acao': acao,
  });
}
