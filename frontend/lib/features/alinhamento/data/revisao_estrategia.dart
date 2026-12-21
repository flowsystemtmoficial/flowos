// Revisão de Ciclos 🔁 — estratégia: regras puras sobre o que `alinhamento:zonaRevisao` já devolve.

import 'semanas_estrategia.dart' show Ordem;

/// Andares da torre, do topo (Ano) à base (Dia).
const kNiveisTorre = ['ano', 'trimestre', 'mes', 'semana', 'dia'];

/// Um elo quebrado da cascata: o andar onde a corrente se rompe e onde consertar.
class Elo {
  final String nivel;
  final String emoji;
  final String texto;
  final String rota;
  const Elo(this.nivel, this.emoji, this.texto, this.rota);
}

List<Map<String, dynamic>> listaDeMapas(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic>? cicloDe(Map<String, dynamic> d, String nivel) {
  for (final c in listaDeMapas(d['ciclos'])) {
    if (c['nivel'] == nivel) return c;
  }
  return null;
}

/// Média dos três indicadores que têm valor.
int? scoreDoSistema(Map<String, dynamic> d) {
  final v = [for (final i in listaDeMapas(d['indicadores']).take(3)) if (i['valor'] is num) i['valor'] as num];
  return v.isEmpty ? null : (v.reduce((a, b) => a + b) / v.length).round();
}

int ciclosEmDia(Map<String, dynamic> d) => listaDeMapas(d['ciclos']).where((c) => c['pendente'] != true).length;

int diasAteFimDoAno(DateTime hoje) =>
    DateTime.utc(hoje.year, 12, 31).difference(DateTime.utc(hoje.year, hoje.month, hoje.day)).inDays;

// O backend manda os alertas como texto; o emoji inicial diz o andar.
const _andarDoAlerta = {
  '🧭': ('ano', '/alinhamento/metas-planner'),
  '🎯': ('trimestre', '/alinhamento/trimestre'),
  '✅': ('trimestre', '/alinhamento/trimestre'),
  '📅': ('mes', '/alinhamento/resultados/mes'),
  '🗓': ('semana', '/alinhamento/semana'),
  '🌞': ('dia', '/alinhamento/acao'),
};

/// Elos quebrados, de cima para baixo.
List<Elo> elosQuebrados(Map<String, dynamic> d) {
  final elos = <Elo>[];
  for (final a in ((d['alertas'] as List?) ?? const []).map((e) => '$e')) {
    final corte = a.indexOf(' ');
    if (corte < 0) continue;
    final emoji = a.substring(0, corte);
    final alvo = _andarDoAlerta[emoji];
    if (alvo == null) continue;
    final texto = a.substring(corte + 1);
    final rota = texto.startsWith('Sem ciclo') ? '/alinhamento/ciclos' : alvo.$2;
    elos.add(Elo(alvo.$1, emoji, texto, rota));
  }
  return elos..sort((a, b) => kNiveisTorre.indexOf(a.nivel).compareTo(kNiveisTorre.indexOf(b.nivel)));
}

const _emojiLembrete = {'ano': '🧭', 'trimestre': '🎯', 'mes': '📅', 'semana': '🗓', 'dia': '🌙'};
const _nomeCiclo = {
  'ano': 'Faça a revisão anual',
  'trimestre': 'Feche o trimestre',
  'mes': 'Faça a revisão do mês',
  'semana': 'Faça a revisão da semana',
  'dia': 'Feche o dia',
};

/// Até 3 movimentos: revisões pendentes (da mais pesada para a mais leve), depois os elos quebrados.
List<Ordem> ordensDaRevisao(Map<String, dynamic> d) {
  final lembretes = listaDeMapas(d['lembretes']);
  final ordens = <Ordem>[];
  for (final nivel in kNiveisTorre) {
    final c = cicloDe(d, nivel);
    if (c == null || c['pendente'] != true) continue;
    Map<String, dynamic>? lembrete;
    for (final l in lembretes) {
      if (l['emoji'] == _emojiLembrete[nivel]) lembrete = l;
    }
    final acoes = listaDeMapas(c['acoes']);
    final rota = lembrete?['rota'] ?? (nivel == 'dia' || acoes.isEmpty ? '/alinhamento/acao' : acoes.first['rota']);
    ordens.add(Ordem('${c['emoji']}', _nomeCiclo[nivel]!, '${lembrete?['texto'] ?? 'Revisão pendente.'}', '$rota'));
  }
  for (final e in elosQuebrados(d)) {
    ordens.add(Ordem(e.emoji, e.texto, 'Elo quebrado na cascata.', e.rota));
  }
  return ordens.take(3).toList();
}

/// Andar aberto ao entrar: o pedido na URL, senão o pendente mais baixo, senão o Dia.
String andarInicial(Map<String, dynamic> d, String? abrir) {
  if (abrir != null && kNiveisTorre.contains(abrir)) return abrir;
  for (final nivel in kNiveisTorre.reversed) {
    if (cicloDe(d, nivel)?['pendente'] == true) return nivel;
  }
  return 'dia';
}

/// O que o andar passa para o de baixo, a partir da cascata.
List<String> passaAdiante(Map<String, dynamic> d, String nivel) => [
  for (final c in listaDeMapas(d['cascata']))
    if (c['nivel'] == nivel)
      '${c['titulo']}: ${((c['itens'] as List?) ?? const []).isEmpty ? '— vazio' : (c['itens'] as List).take(2).join(' · ')}',
];

String duracaoMin(num? m) {
  if (m == null) return '—';
  final x = m.round();
  return x < 60 ? '$x min' : '${x ~/ 60}h${(x % 60).toString().padLeft(2, '0')}';
}
