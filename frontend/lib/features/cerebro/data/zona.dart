// Zona de Maestria 🧠 — tela central do Segundo Cérebro (aprendizado contínuo).

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});

int _int(dynamic v) => (v as num?)?.toInt() ?? 0;

class ModuloZona {
  final String chave;
  final String titulo;
  final String emoji;
  final String rota;
  final int total;
  final String detalhe;
  final ({String id, String titulo, int? progresso})? atual;

  const ModuloZona(this.chave, this.titulo, this.emoji, this.rota, this.total, this.detalhe, this.atual);

  factory ModuloZona.fromJson(Map<String, dynamic> j) {
    final a = j['atual'] is Map ? _map(j['atual']) : null;
    return ModuloZona(
      (j['chave'] as String?) ?? '',
      (j['titulo'] as String?) ?? '',
      (j['emoji'] as String?) ?? '•',
      (j['rota'] as String?) ?? '/cerebro/mais',
      _int(j['total']),
      (j['detalhe'] as String?) ?? '',
      a == null
          ? null
          : (
              id: a['id'] as String,
              titulo: (a['titulo'] as String?) ?? '',
              progresso: (a['progresso'] as num?)?.toInt(),
            ),
    );
  }
}

class AlvoZona {
  final String tipo;
  final String id;
  final String nome;
  final String nivel;
  final int cumpridos;
  final String? proximo;
  const AlvoZona(this.tipo, this.id, this.nome, this.nivel, this.cumpridos, this.proximo);

  factory AlvoZona.fromJson(Map<String, dynamic> j) => AlvoZona(
    (j['tipo'] as String?) ?? '',
    '${j['id'] ?? ''}',
    (j['nome'] as String?) ?? '',
    (j['nivel'] as String?) ?? 'vazio',
    _int(j['cumpridos']),
    j['proximo'] as String?,
  );
}

class ZonaNivel {
  final int total;
  final Map<String, int> niveis;
  final int pontuacao;
  final List<AlvoZona> destaques;
  const ZonaNivel(this.total, this.niveis, this.pontuacao, this.destaques);

  factory ZonaNivel.fromJson(Map<String, dynamic> j) => ZonaNivel(
    _int(j['total']),
    {for (final e in _map(j['niveis']).entries) e.key: _int(e.value)},
    _int(j['pontuacao']),
    _maps(j['destaques']).map(AlvoZona.fromJson).toList(),
  );
}

class CamadaZona {
  final int n;
  final String titulo;
  final String sub;
  final int total;
  final String detalhe;
  const CamadaZona(this.n, this.titulo, this.sub, this.total, this.detalhe);

  factory CamadaZona.fromJson(Map<String, dynamic> j) => CamadaZona(
    _int(j['n']),
    (j['titulo'] as String?) ?? '',
    (j['sub'] as String?) ?? '',
    _int(j['total']),
    (j['detalhe'] as String?) ?? '',
  );
}

class ZonaMaestria {
  final List<ModuloZona> modulos;
  final ({String texto, String? autor})? fraseDoDia;
  final ZonaNivel habilidades;
  final ZonaNivel sabedoria;
  final List<CamadaZona> camadas;
  final Map<String, dynamic> neuro;
  final List<({String nome, int origens, int refs})> conexoes;
  final Map<String, dynamic> ativo;
  final int revisoesHoje;
  final List<String> proximos;

  const ZonaMaestria({
    required this.modulos,
    required this.fraseDoDia,
    required this.habilidades,
    required this.sabedoria,
    required this.camadas,
    required this.neuro,
    required this.conexoes,
    required this.ativo,
    required this.revisoesHoje,
    required this.proximos,
  });

  factory ZonaMaestria.fromJson(Map<String, dynamic> j) {
    final m = _map(j['maestria']);
    final f = j['fraseDoDia'] is Map ? _map(j['fraseDoDia']) : null;
    final neuro = _map(j['neuroplasticidade']);
    return ZonaMaestria(
      modulos: _maps(j['modulos']).map(ModuloZona.fromJson).toList(),
      fraseDoDia: f == null ? null : (texto: (f['texto'] as String?) ?? '', autor: f['autor'] as String?),
      habilidades: ZonaNivel.fromJson(_map(m['habilidades'])),
      sabedoria: ZonaNivel.fromJson(_map(m['sabedoria'])),
      camadas: _maps(j['camadas']).map(CamadaZona.fromJson).toList(),
      neuro: neuro,
      conexoes: [
        for (final c in _maps(neuro['conexoes']))
          (nome: (c['nome'] as String?) ?? '', origens: _int(c['origens']), refs: _int(c['refs'])),
      ],
      ativo: _map(j['pensamentoAtivo']),
      revisoesHoje: _int(j['revisoesHoje']),
      proximos: ((j['proximos'] as List?) ?? const []).map((e) => e.toString()).toList(),
    );
  }

  int n(Map<String, dynamic> m, String k) => _int(m[k]);
}
