/// Segundo Cérebro · Comunidades: agrupam cursos e podem ter um e-mail de acesso.
/// Backend: `cerebro_comunidades_routes.js`.
library;

import 'curso.dart';

int _int(dynamic v) => v == null ? 0 : (v as num).toInt();
int? _intN(dynamic v) => v == null ? null : (v as num).toInt();
double? _dblN(dynamic v) => v == null ? null : (v as num).toDouble();
Map<String, dynamic> _map(dynamic v) => Map<String, dynamic>.from((v as Map?) ?? const {});
List<Map<String, dynamic>> _lista(dynamic v) => [for (final e in (v as List?) ?? const []) _map(e)];

EmailRef _email(Map<String, dynamic> e) => (
  id: (e['_id'] ?? e['id'] ?? '').toString(),
  endereco: (e['endereco'] ?? '').toString(),
  nomeRotulo: e['nomeRotulo'] as String?,
  senha: e['senha'] as String?,
  plataformas: e['plataformas'] as String?,
);

const statusComunidades = {'ativa': 'Ativa', 'pausada': 'Pausada', 'encerrada': 'Encerrada'};

class Comunidade {
  final String id;
  final String nome;
  final String? plataforma;
  final String? link;
  final String? descricao;
  final String status;
  final double? valor;
  final String? emailId;
  final EmailRef? emailConta;
  final String? notas;
  final int totalCursos;
  final int cursosConcluidos;
  final int? progressoMedio;

  const Comunidade({
    required this.id,
    required this.nome,
    this.plataforma,
    this.link,
    this.descricao,
    this.status = 'ativa',
    this.valor,
    this.emailId,
    this.emailConta,
    this.notas,
    this.totalCursos = 0,
    this.cursosConcluidos = 0,
    this.progressoMedio,
  });

  factory Comunidade.fromJson(Map<String, dynamic> j) => Comunidade(
    id: j['_id'] as String,
    nome: (j['nome'] as String?) ?? '',
    plataforma: j['plataforma'] as String?,
    link: j['link'] as String?,
    descricao: j['descricao'] as String?,
    status: (j['status'] as String?) ?? 'ativa',
    valor: _dblN(j['valor']),
    emailId: j['emailId'] as String?,
    emailConta: j['emailConta'] is Map ? _email(_map(j['emailConta'])) : null,
    notas: j['notas'] as String?,
    totalCursos: _int(j['totalCursos']),
    cursosConcluidos: _int(j['cursosConcluidos']),
    progressoMedio: _intN(j['progressoMedio']),
  );
}

class ComunidadesPayload {
  final List<Comunidade> comunidades;
  final int total;
  final int ativas;
  final int cursos;
  final double investido;
  final List<EmailRef> emails;

  const ComunidadesPayload({
    required this.comunidades,
    required this.total,
    required this.ativas,
    required this.cursos,
    required this.investido,
    required this.emails,
  });

  factory ComunidadesPayload.fromJson(Map<String, dynamic> j) {
    final r = _map(j['resumo']);
    return ComunidadesPayload(
      comunidades: _lista(j['comunidades']).map(Comunidade.fromJson).toList(),
      total: _int(r['total']),
      ativas: _int(r['ativas']),
      cursos: _int(r['cursos']),
      investido: _dblN(r['investido']) ?? 0,
      emails: _lista(j['emails']).map(_email).toList(),
    );
  }
}

class ComunidadeDetalhe {
  final Comunidade comunidade;
  final List<Curso> cursos;
  final List<EmailRef> emails;

  const ComunidadeDetalhe({required this.comunidade, required this.cursos, required this.emails});

  factory ComunidadeDetalhe.fromJson(Map<String, dynamic> j) => ComunidadeDetalhe(
    comunidade: Comunidade.fromJson(_map(j['comunidade'])),
    cursos: _lista(j['cursos']).map(Curso.fromJson).toList(),
    emails: _lista(j['emails']).map(_email).toList(),
  );
}
