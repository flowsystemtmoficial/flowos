// Meses 📅 — estratégia do mês e do ano: regras puras sobre o que o backend já consolida por mês.

import 'meses.dart';
import 'semanas_estrategia.dart';

/// Frentes do Raio-X do ano (todas em 0–100).
enum FrenteMes {
  performance('Performance', '⚡', '/alinhamento/dias'),
  efetividade('Efetividade', '✅', '/alinhamento/tarefas'),
  pilares('Pilares', '🏛', '/alinhamento/semanas'),
  semanas('Semanas', '🏰', '/alinhamento/semanas'),
  revisao('Revisão', '📋', null);

  const FrenteMes(this.rotulo, this.emoji, this.rota);
  final String rotulo;
  final String emoji;
  final String? rota; // null → detalhe do próprio mês
}

String rotaMes(String mes) => '/alinhamento/resultados/mes?mes=$mes';

/// 'YYYY-MM-01' do mês deslocado em [delta] meses.
String somarMeses(String mes, int delta) {
  final d = DateTime.parse(mes);
  return diaIso(DateTime(d.year, d.month + delta, 1));
}

extension MesEstrategia on MesRegistro {
  int? get score => n('performanceSemanal')?.round();

  Territorio get territorio {
    final s = score;
    if (s == null) return Territorio.nevoa;
    if (s >= 60) return Territorio.conquistado;
    return s < 40 ? Territorio.perdido : Territorio.disputa;
  }

  String get nomeCurto => titulo.split(' ').first;

  String? get foco {
    final f = s('foco')?.trim();
    return f == null || f.isEmpty ? null : f;
  }

  List<Map<String, dynamic>> get semanasDoMes => l('semanas');

  int get checklistFeitos => (m('progressoChecklist')['feitos'] as num?)?.toInt() ?? 0;

  int get checklistTotal => (m('progressoChecklist')['total'] as num?)?.toInt() ?? 0;

  /// Algum número de finanças, YouTube, produtos ou Instagram foi lançado.
  bool get temNumeros => n('balanco') != null || kpis.entries.any((e) => e.key != 'mes' && e.value != null);

  /// Status dos canais que têm dado (esconde os "⚪ Sem dados").
  Map<String, String> get canaisComDado => {
    for (final e in status.entries)
      if (e.value is String && !(e.value as String).endsWith('Sem dados')) e.key: e.value as String,
  };

  bool get temAtividade =>
      score != null || n('efetividadeMensal') != null || revisado || foco != null || checklistFeitos > 0 || temNumeros;

  int? notaDa(FrenteMes f) {
    if (!temAtividade) return null;
    switch (f) {
      case FrenteMes.performance:
        return score;
      case FrenteMes.efetividade:
        return n('efetividadeMensal')?.round();
      case FrenteMes.pilares:
        final p = n('mediaPilares');
        return p == null ? null : (p * 10).round();
      case FrenteMes.semanas:
        final comDado = semanasDoMes.where((s) => s['performance'] != null).toList();
        if (comDado.isEmpty) return null;
        return (comDado.where((s) => (s['performance'] as num) >= 60).length / comDado.length * 100).round();
      case FrenteMes.revisao:
        if (revisado) return 100;
        // O mês em curso ainda não foi revisado: não é uma falha.
        if (atual || checklistTotal == 0) return null;
        return (checklistFeitos / checklistTotal * 100).round();
    }
  }
}

({int? score, int? efetividade}) deltaMes(MesRegistro atual, MesRegistro? anterior) {
  int? dif(num? a, num? b) => a == null || b == null ? null : (a - b).round();
  return (
    score: dif(atual.score, anterior?.score),
    efetividade: dif(atual.n('efetividadeMensal'), anterior?.n('efetividadeMensal')),
  );
}

MesRegistro? mesEm(Iterable<MesRegistro> meses, String mes) {
  for (final m in meses) {
    if (m.mes == mes) return m;
  }
  return null;
}

/// Até 3 próximos movimentos do mês.
List<Ordem> ordensDoMes(MesRegistro atual, MesRegistro? anterior) {
  final aqui = rotaMes(atual.mes);
  final ordens = <Ordem>[
    if (anterior != null && anterior.temAtividade && !anterior.revisado)
      Ordem('📋', 'Feche ${anterior.nomeCurto}', 'Sem revisão você repete o mesmo erro.', rotaMes(anterior.mes)),
    if (atual.foco == null) Ordem('🎯', 'Defina o foco do mês', 'Uma frase que decide o que fica de fora.', aqui),
  ];

  FrenteMes? fraca;
  var pior = 60;
  for (final f in const [FrenteMes.performance, FrenteMes.efetividade, FrenteMes.pilares, FrenteMes.semanas]) {
    final nota = atual.notaDa(f);
    if (nota != null && nota < pior) {
      fraca = f;
      pior = nota;
    }
  }
  if (fraca != null) {
    ordens.add(Ordem(fraca.emoji, '${fraca.rotulo} em $pior%: ataque aqui', 'É a sua frente mais fraca do mês.', fraca.rota ?? aqui));
  }
  if (!atual.temNumeros) {
    ordens.add(Ordem('💰', 'Lance os números', 'Finanças, YouTube, produtos e Instagram estão vazios.', aqui));
  }
  if (atual.n('mediaPilares') == null) {
    ordens.add(const Ordem('🏛', 'Avalie os pilares', 'As notas são dadas em cada semana.', '/alinhamento/semanas'));
  }
  if (!atual.revisado && atual.checklistFeitos < atual.checklistTotal) {
    ordens.add(Ordem('🧭', 'Complete a revisão', '${atual.checklistFeitos}/${atual.checklistTotal} itens da estrutura.', aqui));
  }
  return ordens.take(3).toList();
}

// ── Ano ──

class SlotMes {
  final String mes;
  final MesRegistro? registro; // null → ainda na névoa
  const SlotMes(this.mes, this.registro);
}

List<SlotMes> slotsDoAno(int ano, List<MesRegistro> meses) => [
  for (var i = 1; i <= 12; i++)
    SlotMes(diaIso(DateTime(ano, i, 1)), mesEm(meses, diaIso(DateTime(ano, i, 1)))),
];

/// Média do score de um trimestre (0 a 3), ignorando meses sem dado.
int? mediaTrimestre(List<SlotMes> slots, int tri) {
  final notas = [for (final s in slots.skip(tri * 3).take(3)) ?s.registro?.score];
  return notas.isEmpty ? null : (notas.reduce((a, b) => a + b) / notas.length).round();
}

({int conquistados, int revisadosSeguidos, int semanasConquistadas, double? balanco}) placarDoAno(List<SlotMes> slots) {
  final vividos = [
    for (final s in slots)
      if (s.registro != null && s.registro!.temAtividade) s.registro!,
  ];
  var seguidos = 0;
  for (final m in vividos.reversed) {
    if (m.revisado) {
      seguidos++;
    } else if (!m.atual) {
      break;
    }
  }
  // Uma semana que cruza dois meses aparece nos dois: conta uma vez só.
  final semanas = {
    for (final m in vividos)
      for (final s in m.semanasDoMes)
        if ((s['performance'] as num? ?? 0) >= 60) '${s['inicio']}',
  };
  final balancos = [for (final m in vividos) ?m.n('balanco')];
  return (
    conquistados: vividos.where((m) => m.territorio == Territorio.conquistado).length,
    revisadosSeguidos: seguidos,
    semanasConquistadas: semanas.length,
    balanco: balancos.isEmpty ? null : balancos.fold<double>(0, (a, b) => a + b),
  );
}

({FrenteMes frente, int media})? gargaloDoAno(List<SlotMes> slots) {
  ({FrenteMes frente, int media})? pior;
  for (final f in FrenteMes.values) {
    final notas = [for (final s in slots) ?s.registro?.notaDa(f)];
    if (notas.isEmpty) continue;
    final media = (notas.reduce((a, b) => a + b) / notas.length).round();
    if (pior == null || media < pior.media) pior = (frente: f, media: media);
  }
  return pior;
}
