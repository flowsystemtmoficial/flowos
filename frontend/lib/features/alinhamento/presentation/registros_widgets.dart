import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'identidade_dialogs.dart';

// Seções de execução (metas, conquistas, tarefas, habilidades) compartilhadas entre a
// página do ID Pessoal e a página da visão: os mesmos registros aparecem nos dois lugares.

const kCorMetas = Color(0xFF4CAF7A);
const kCorConquistas = Color(0xFFE05A9A);
const kCorBatalhas = Color(0xFFE05A4F);
const kCorTarefas = Color(0xFF4A90E2);
const kCorHabilidades = Color(0xFF9B6BD6);
const kCorJornada = Color(0xFFE8913A);

/// Onde os registros vivem/são criados: página de um ID e/ou de uma visão.
class EscopoRegistro {
  final String? identityId;
  final String? visionId;

  /// Pilar onde os registros são criados (página do pilar).
  final String? pillarId;

  /// Meta da qual as tarefas criadas são plano de ação (página da meta).
  final String? goalId;

  /// Projeto ao qual tarefas, metas e conquistas criadas pertencem (página do projeto).
  final String? projectId;

  /// Pilares que um registro pode sustentar (seletor nos diálogos). Vazio esconde o seletor.
  final List<VisaoOpcao> pilares;

  /// Visões que um registro pode servir (página do ID). Vazio esconde o seletor.
  final List<VisaoOpcao> visoes;

  /// Chamado após qualquer alteração (para recarregar a página).
  final VoidCallback onChanged;

  const EscopoRegistro({
    this.identityId,
    this.visionId,
    this.pillarId,
    this.goalId,
    this.projectId,
    this.visoes = const [],
    this.pilares = const [],
    required this.onChanged,
  });

  /// Na página do ID, mostra a qual visão o registro serve.
  String? rotuloVisao(String? visionId) {
    if (this.visionId != null || visionId == null) return null;
    for (final v in visoes) {
      if (v.id == visionId) return '${v.icone ?? '✨'} ${v.titulo}';
    }
    return null;
  }

  Future<void> executar(BuildContext context, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    onChanged();
  }

  Future<void> adicionar(WidgetRef ref, BuildContext context, String tipo, Map<String, dynamic> data) => executar(
    context,
    () => ref
        .read(alinhamentoRepositoryProvider)
        .addRegistro(
          tipo,
          {
            ...data,
            if (goalId != null && tipo == 'tarefa') 'goalId': goalId,
            if (projectId != null && tipo != 'habilidade') 'projectId': projectId,
          },
          identityId: identityId,
          visionId: visionId,
          pillarId: pillarId,
        ),
  );

  Future<void> aplicar(WidgetRef ref, BuildContext context, String tipo, String id, EdicaoRegistro? r) async {
    if (r == null || !context.mounted) return;
    final repo = ref.read(alinhamentoRepositoryProvider);
    await executar(context, () => r.excluir ? repo.removeRegistro(tipo, id) : repo.updateRegistro(tipo, id, r.dados));
  }
}

String? _juntar(List<String?> partes) {
  final p = partes.whereType<String>().where((s) => s.isNotEmpty).toList();
  return p.isEmpty ? null : p.join(' · ');
}

/// Subseção: título colorido menor, pergunta-guia e conteúdo.
class AlnSubSecao extends StatelessWidget {
  final String titulo;
  final String emoji;
  final Color cor;
  final String pergunta;
  final List<Widget> children;
  const AlnSubSecao({
    super.key,
    required this.titulo,
    required this.emoji,
    required this.cor,
    required this.pergunta,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AlnSecaoTitulo(titulo: titulo, emoji: emoji, cor: cor, fontSize: 18),
      const SizedBox(height: 10),
      Text(pergunta, style: alnText(13, color: kAlnTextSec).copyWith(height: 1.45)),
      const SizedBox(height: 10),
      const Divider(color: kAlnBorder, height: 1),
      const SizedBox(height: 6),
      ...children,
    ],
  );
}

// ── Metas ─────────────────────────────────────────────────────────────────────

class MetasSecao extends ConsumerWidget {
  final EscopoRegistro escopo;
  final List<Meta> metas;
  final String titulo;
  final String emoji;
  final String pergunta;

  const MetasSecao({
    super.key,
    required this.escopo,
    required this.metas,
    this.titulo = 'Metas',
    this.emoji = '🎯',
    this.pergunta = 'Quais metas mensuráveis provam que você está se tornando essa pessoa?',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnSubSecao(
      titulo: titulo,
      emoji: emoji,
      cor: kCorMetas,
      pergunta: pergunta,
      children: [
        for (final m in metas)
          InkWell(
            borderRadius: BorderRadius.circular(6),
            // Meta completa (ciclos, alvo, prazo, planos de ação) abre na página dela.
            onTap: () async {
              await context.push('/alinhamento/metas/${m.id}');
              escopo.onChanged();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(m.atingida ? '✅' : '🎯', style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(m.titulo, style: alnText(14.5, color: m.atingida ? kAlnTextSec : Colors.white)),
                      ),
                      Text(
                        '${m.atingida ? 100 : m.progresso}%',
                        style: alnText(12.5, weight: FontWeight.w800, color: kCorMetas),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: (m.atingida ? 100 : m.progresso) / 100,
                      minHeight: 5,
                      backgroundColor: kAlnBorder,
                      valueColor: const AlwaysStoppedAnimation(kCorMetas),
                    ),
                  ),
                  if (_juntar([
                        m.atingidaEm != null
                            ? 'Atingida em ${dataLonga(m.atingidaEm!)}'
                            : (m.dataAlvo != null ? 'Alvo ${dataLonga(m.dataAlvo!)}' : null),
                        escopo.rotuloVisao(m.visionId),
                      ])
                      case final sub?)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(sub, style: alnText(11, color: kAlnTextSec)),
                    ),
                ],
              ),
            ),
          ),
        AlnAddField(hint: 'Nova meta', onAdd: (t) => escopo.adicionar(ref, context, 'meta', {'titulo': t})),
      ],
    );
  }
}

// ── Conquistas / Marcos ───────────────────────────────────────────────────────

class ConquistasSecao extends ConsumerWidget {
  final EscopoRegistro escopo;
  final List<Conquista> conquistas;
  final String titulo;
  final String emoji;
  final Color cor;
  final String pergunta;

  const ConquistasSecao({
    super.key,
    required this.escopo,
    required this.conquistas,
    this.titulo = 'Conquistas',
    this.emoji = '🏆',
    this.cor = kCorConquistas,
    this.pergunta = 'Quantos passos você já deu rumo a essa identidade? Marque os grandes marcos.',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnSubSecao(
      titulo: titulo,
      emoji: emoji,
      cor: cor,
      pergunta: pergunta,
      children: [
        for (final c in conquistas)
          AlnLinha(
            lead: Text(c.marco ? '🚩' : '🏆', style: const TextStyle(fontSize: 15)),
            texto: c.titulo,
            subtitulo: _juntar([
              if (c.marco) 'Marco',
              if (c.data != null) dataLonga(c.data!),
              escopo.rotuloVisao(c.visionId),
            ]),
            // Conquista completa (o que funcionou, dificuldade, link…) abre no formulário dela.
            onTap: () async {
              await context.push('/alinhamento/conquistas/${c.id}');
              escopo.onChanged();
            },
          ),
        AlnAddField(hint: 'Nova conquista', onAdd: (t) => escopo.adicionar(ref, context, 'conquista', {'titulo': t})),
      ],
    );
  }
}

// ── Tarefas / Batalhas vitais ─────────────────────────────────────────────────

class TarefasSecao extends ConsumerWidget {
  final EscopoRegistro escopo;
  final List<Tarefa> tarefas;

  /// true = só vitais · false = só não vitais · null = todas (vitais marcadas com ⚔️).
  final bool? filtroVital;

  /// Se as tarefas criadas por esta seção nascem como vitais.
  final bool novaVital;

  /// Só hábitos (tarefas diárias) — e as novas nascem diárias.
  final bool apenasDiarias;
  final String titulo;
  final String emoji;
  final Color cor;
  final String pergunta;
  final String hint;

  const TarefasSecao({
    super.key,
    required this.escopo,
    required this.tarefas,
    required this.filtroVital,
    required this.novaVital,
    this.apenasDiarias = false,
    required this.titulo,
    required this.emoji,
    required this.cor,
    required this.pergunta,
    required this.hint,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final lista =
        tarefas.where((t) => (filtroVital == null || t.vital == filtroVital) && (!apenasDiarias || t.diaria)).toList()
          ..sort((a, b) => (a.marcada ? 1 : 0) - (b.marcada ? 1 : 0));
    final hoje = DateTime.now();

    return AlnSubSecao(
      titulo: titulo,
      emoji: emoji,
      cor: cor,
      pergunta: pergunta,
      children: [
        for (final t in lista)
          AlnLinha(
            lead: SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: t.marcada,
                side: const BorderSide(color: kAlnTextSec, width: 1.5),
                activeColor: cor,
                onChanged: (v) => escopo.executar(context, () => repo.marcarHoje(t.id, v == true)),
              ),
            ),
            texto: '${filtroVital == null && t.vital ? '⚔️ ' : ''}${t.titulo}',
            riscado: t.marcada,
            subtitulo: _juntar([tarefaSubtitulo(t, hoje), escopo.rotuloVisao(t.visionId)]),
            onTap: () async {
              if (t.diaria) {
                // Hábito: formulário completo (agenda, blocos de tempo, versão mini).
                await context.push('/alinhamento/habitos/${t.id}');
                escopo.onChanged();
                return;
              }
              // Tarefa vital única: página completa (prazos, tempo, conexões, conteúdo).
              await context.push('/alinhamento/tarefas/${t.id}');
              escopo.onChanged();
            },
          ),
        // Hábitos e tarefas vitais só nascem pelo 🤖 Tri (já com o contexto desta página).
        if (apenasDiarias || novaVital)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Text('🤖'),
              label: Text(
                hint,
                style: alnText(13.5, color: cor, weight: FontWeight.w600),
              ),
              onPressed: () async {
                await abrirAssistente(
                  context,
                  fluxo: apenasDiarias ? 'habito' : 'tarefa',
                  preset: {
                    'identidade': ?escopo.identityId,
                    'meta': ?escopo.goalId,
                    'pilar': ?escopo.pillarId,
                    'visao': ?escopo.visionId,
                    if (!apenasDiarias) 'plano': ?escopo.projectId,
                  },
                );
                escopo.onChanged();
              },
            ),
          )
        else
          AlnAddField(
            hint: hint,
            onAdd: (txt) => escopo.adicionar(ref, context, 'tarefa', {'titulo': txt, 'vital': false}),
          ),
      ],
    );
  }
}

/// "🔁 Diária · 🔥 3 dias · 30min/dia" ou "⚠️ Atrasada · Prevista 02/10/2026 · 1h30".
String? tarefaSubtitulo(Tarefa t, DateTime hoje) {
  String? quando;
  if (t.diaria) {
    quando = [
      '🔁 ${t.agendaLabel}',
      if (t.horario != null) t.horario!,
      if (!t.ativo) 'pausado',
      if (t.sequencia > 0) '🔥 ${t.sequencia} ${t.sequencia == 1 ? 'dia' : 'dias'} seguidos',
    ].join(' · ');
  } else if (t.feitaEm != null) {
    quando = 'Vencida em ${dataLonga(t.feitaEm!)}';
  } else if (t.dataPrevista != null) {
    final atrasada = t.dataPrevista!.isBefore(DateTime(hoje.year, hoje.month, hoje.day));
    quando = '${atrasada ? '⚠️ Atrasada · ' : ''}Prevista ${dataLonga(t.dataPrevista!)}';
  }
  String? duracao;
  if (t.minutos > 0) {
    final h = t.minutos ~/ 60;
    final m = t.minutos % 60;
    duracao = (h > 0 ? '${h}h${m > 0 ? m.toString().padLeft(2, '0') : ''}' : '${m}min') + (t.diaria ? '/dia' : '');
  }
  return _juntar([quando, duracao]);
}

// ── Habilidades ───────────────────────────────────────────────────────────────

class HabilidadesSecao extends ConsumerWidget {
  final EscopoRegistro escopo;
  final List<Habilidade> habilidades;
  final String titulo;
  final String pergunta;

  const HabilidadesSecao({
    super.key,
    required this.escopo,
    required this.habilidades,
    this.titulo = 'Habilidades',
    this.pergunta = 'O que você precisa aprender para melhorar seus processos?',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnSubSecao(
      titulo: titulo,
      emoji: '🧠',
      cor: kCorHabilidades,
      pergunta: pergunta,
      children: [
        for (final h in habilidades)
          AlnLinha(
            lead: Text(switch (h.status) {
              StatusHabilidade.ativa => '📚',
              StatusHabilidade.pausada => '⏸️',
              StatusHabilidade.dominada => '🎓',
            }, style: const TextStyle(fontSize: 15)),
            texto: h.nome,
            subtitulo: _juntar([
              h.status.label,
              if (h.horas > 0) '${h.horas.toStringAsFixed(h.horas % 1 == 0 ? 0 : 1)}h',
              escopo.rotuloVisao(h.visionId),
            ]),
            // Habilidade completa (materiais, mentores, tópicos) abre na página dela.
            onTap: () async {
              await context.push('/alinhamento/habilidades/${h.id}');
              escopo.onChanged();
            },
          ),
      ],
    );
  }
}
