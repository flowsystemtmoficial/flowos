// Semanas 🗓 — estratégia da semana: regras puras sobre o que o backend já consolida por semana.

import 'semanas.dart';

/// Situação de uma semana no mapa da campanha.
enum Territorio { conquistado, disputa, perdido, nevoa }

/// Frentes do Raio-X (todas em 0–100).
enum Frente {
  tarefas('Tarefas', '✅', '/alinhamento/tarefas'),
  habitos('Hábitos', '💪', '/alinhamento/habitos'),
  sono('Sono', '💤', '/alinhamento/dias'),
  acao('Ação', '⚡', '/alinhamento/acao'),
  pilares('Pilares', '🏛', null),
  revisao('Revisão', '📋', null);

  const Frente(this.rotulo, this.emoji, this.rota);
  final String rotulo;
  final String emoji;
  final String? rota; // null → detalhe da própria semana
}

String rotaSemana(String inicio) => '/alinhamento/semanas/$inicio';

extension SemanaEstrategia on SemanaRegistro {
  int get diasRegistrados => dias.where((d) => d['registrado'] == true).length;

  int? get score => futura ? null : n('performanceDiaria')?.round();

  bool get revisada => concluida || b('revisaoSemanal');

  int get totalTarefas => (m('tarefas')['total'] as num?)?.toInt() ?? 0;

  int get checklistFeitos => (m('progressoChecklist')['feitos'] as num?)?.toInt() ?? 0;

  int get checklistTotal => (m('progressoChecklist')['total'] as num?)?.toInt() ?? 0;

  /// Semana sem nada registrado não conta como vitória nem como derrota.
  bool get temAtividade => !futura && (diasRegistrados > 0 || totalTarefas > 0 || revisada || checklistFeitos > 0);

  Territorio get territorio {
    final s = score;
    if (s == null) return Territorio.nevoa;
    if (s >= 60) return Territorio.conquistado;
    return s < 40 ? Territorio.perdido : Territorio.disputa;
  }

  String? get foco {
    final f = s('focoSemana')?.trim();
    return f == null || f.isEmpty ? null : f;
  }

  bool get semVitais => vitais.every((v) => v == null);

  int get vitaisVencidas => vitais.where((v) => v?['feita'] == true).length;

  /// Mesma régua do backend: quanto mais longe da meta de sono, menor a nota.
  int? get notaSono {
    final horas = n('horasSono');
    if (horas == null) return null;
    final meta = double.tryParse(RegExp(r'de ([\d.]+)h').firstMatch(s('statusSono') ?? '')?.group(1) ?? '') ?? 8;
    if (meta <= 0) return null;
    return (100 - ((horas - meta).abs() / meta) * 150).round().clamp(0, 100);
  }

  int? notaDa(Frente f) {
    if (!temAtividade) return null;
    return switch (f) {
      Frente.tarefas => (m('tarefas')['pct'] as num?)?.round(),
      Frente.habitos => (m('habitos')['pct'] as num?)?.round(),
      Frente.sono => notaSono,
      Frente.acao => n('scoreAcao')?.round(),
      Frente.pilares => n('mediaPilares') == null ? null : (n('mediaPilares')! * 10).round(),
      // A semana em curso ainda não foi revisada: não é uma falha.
      Frente.revisao => revisada
          ? 100
          : atual
          ? null
          : (m('progressoChecklist')['pct'] as num?)?.round() ?? 0,
    };
  }

  /// Correntes dos anti-hábitos cadastrados (ignora os padrões `mau_…` que o backend inventa sem cadastro).
  ({int intactas, int total})? get correntes {
    if (futura) return null;
    final reais = correnteMausHabitos.where((h) => !'${h['id'] ?? h['_id']}'.startsWith('mau_')).toList();
    if (reais.isEmpty) return null;
    return (intactas: reais.where((h) => h['correnteIntacta'] == true).length, total: reais.length);
  }
}

// ── Comparação com a semana anterior ──

({int? score, double? sono, int? habitos}) deltaSemana(SemanaRegistro atual, SemanaRegistro? anterior) {
  num? dif(num? a, num? b) => a == null || b == null ? null : a - b;
  if (anterior == null || atual.futura) return (score: null, sono: null, habitos: null);
  return (
    score: dif(atual.score, anterior.score)?.round(),
    sono: dif(atual.n('horasSono'), anterior.n('horasSono'))?.toDouble(),
    habitos: dif(atual.m('habitos')['pct'] as num?, anterior.m('habitos')['pct'] as num?)?.round(),
  );
}

String diaIso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String somarDias(String iso, int dias) {
  final d = DateTime.parse(iso);
  return diaIso(DateTime(d.year, d.month, d.day + dias));
}

SemanaRegistro? semanaEm(Iterable<SemanaRegistro> semanas, String inicio) {
  for (final s in semanas) {
    if (s.inicio == inicio) return s;
  }
  return null;
}

// ── Ordens da semana ──

class Ordem {
  final String emoji;
  final String titulo;
  final String detalhe;
  final String rota;
  const Ordem(this.emoji, this.titulo, this.detalhe, this.rota);
}

/// Até 3 próximos movimentos, do mais urgente para o menos urgente.
List<Ordem> ordensDaSemana(SemanaRegistro atual, SemanaRegistro? anterior) {
  final aqui = rotaSemana(atual.inicio);
  final ordens = <Ordem>[
    if (anterior != null && anterior.temAtividade && !anterior.revisada)
      Ordem('📋', 'Feche a semana passada', 'Sem revisão você repete o mesmo erro.', rotaSemana(anterior.inicio)),
    if (atual.semVitais)
      Ordem('⚔', 'Escolha suas 3 batalhas', 'Sem Vital 3, tudo parece urgente.', aqui),
    if (atual.foco == null) Ordem('👁', 'Defina o foco', 'Uma frase que decide o que fica de fora.', aqui),
    if (atual.totalTarefas == 0)
      const Ordem('🗓', 'Planeje a semana', 'Nenhuma tarefa com data nesta semana.', '/alinhamento/semana'),
  ];

  Frente? fraca;
  var pior = 60;
  for (final f in const [Frente.tarefas, Frente.habitos, Frente.sono, Frente.acao]) {
    final nota = atual.notaDa(f);
    if (nota != null && nota < pior) {
      fraca = f;
      pior = nota;
    }
  }
  if (fraca != null) {
    ordens.add(Ordem(fraca.emoji, '${fraca.rotulo} em $pior%: ataque aqui', 'É a sua frente mais fraca agora.', fraca.rota ?? aqui));
  }
  if (atual.n('mediaPilares') == null) {
    ordens.add(Ordem('🏛', 'Avalie os pilares', 'Nota de 1 a 10 para cada área da vida.', aqui));
  }
  if (!atual.revisada && atual.checklistFeitos < atual.checklistTotal) {
    ordens.add(
      Ordem('🧭', 'Complete a revisão', '${atual.checklistFeitos}/${atual.checklistTotal} itens da estrutura.', aqui),
    );
  }
  return ordens.take(3).toList();
}

// ── Campanha (ciclo) ──

class SlotSemana {
  final String inicio;
  final SemanaRegistro? semana; // null → ainda na névoa
  const SlotSemana(this.inicio, this.semana);
}

/// Semanas do ciclo em ordem cronológica, completando as que o backend ainda não devolve.
List<SlotSemana> slotsDaCampanha(SemanasPayload p) {
  final ini = DateTime.tryParse('${p.ciclo?['inicio'] ?? ''}');
  final fim = DateTime.tryParse('${p.ciclo?['fim'] ?? ''}');
  if (ini == null || fim == null) {
    final ordenadas = [...p.semanas]..sort((a, b) => a.inicio.compareTo(b.inicio));
    return [for (final s in ordenadas) SlotSemana(s.inicio, s)];
  }
  var seg = diaIso(DateTime(ini.year, ini.month, ini.day - (ini.weekday - 1)));
  final ultimo = diaIso(fim);
  final slots = <SlotSemana>[];
  while (seg.compareTo(ultimo) <= 0 && slots.length < 14) {
    slots.add(SlotSemana(seg, semanaEm(p.semanas, seg)));
    seg = somarDias(seg, 7);
  }
  return slots;
}

({int conquistadas, int revisadasSeguidas, int batalhas, int tempoProdutivoMin}) placarDaCampanha(List<SlotSemana> slots) {
  final vividas = [
    for (final s in slots)
      if (s.semana != null && !s.semana!.futura) s.semana!,
  ];
  var seguidas = 0;
  for (final s in vividas.reversed) {
    if (s.revisada) {
      seguidas++;
    } else if (!s.atual) {
      break;
    }
  }
  return (
    conquistadas: vividas.where((s) => s.territorio == Territorio.conquistado).length,
    revisadasSeguidas: seguidas,
    batalhas: vividas.fold(0, (a, s) => a + s.vitaisVencidas),
    tempoProdutivoMin: vividas.fold(0, (a, s) => a + (s.n('tempoProdutivo')?.round() ?? 0)),
  );
}

/// Frente com a menor média no ciclo.
({Frente frente, int media})? gargaloDaCampanha(List<SlotSemana> slots) {
  ({Frente frente, int media})? pior;
  for (final f in Frente.values) {
    final notas = [for (final s in slots) ?s.semana?.notaDa(f)];
    if (notas.isEmpty) continue;
    final media = (notas.reduce((a, b) => a + b) / notas.length).round();
    if (pior == null || media < pior.media) pior = (frente: f, media: media);
  }
  return pior;
}
