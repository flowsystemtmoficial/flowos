import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/pilar.dart';
import '../data/visao.dart' show TipoVisao;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'rotina_widgets.dart';
import 'coerencia_widgets.dart';
import 'id_pilares_widgets.dart' show PilaresIdSecao;
import 'assistente_bot.dart' show abrirAssistente;
import 'registros_widgets.dart';
import 'revisoes_widgets.dart';

// Paleta das seções (mesma linguagem visual do Notion).
const _cPrincipios = Color(0xFFD8A73A);
const _cTracos = Color(0xFF9B6BD6);
const _cJornada = Color(0xFFE8913A);
const _cPerformance = Color(0xFF22B8CF);
const _cDor = Color(0xFFE05A4F);
const _cMomentos = Color(0xFFE05A9A);

/// Página do ID Pessoal: avatar/XP, estatísticas e as seções da identidade.
class IdentidadeDetailScreen extends ConsumerWidget {
  final String identidadeId;
  const IdentidadeDetailScreen({super.key, required this.identidadeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      navIndex: AlnBottomNav.zona,
      backgroundColor: kAlnBackground,
      body: ref
          .watch(identidadeProvider(identidadeId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      e.toString(),
                      textAlign: TextAlign.center,
                      style: alnText(13, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 12),
                    TextButton(onPressed: () => context.go('/alinhamento/ids'), child: const Text('Voltar')),
                  ],
                ),
              ),
            ),
            data: (d) => _Pagina(d: d),
          ),
    );
  }
}

/// Executa uma ação no backend e recarrega a página (com snackbar de erro).
Future<void> _acao(BuildContext context, WidgetRef ref, String id, Future<void> Function() fn) async {
  try {
    await fn();
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
  }
  ref.invalidate(identidadeProvider(id));
  ref.invalidate(idPilaresProvider(id));
  ref.invalidate(forcaIdsProvider);
}

/// Distribui blocos em colunas responsivas (3 → 2 → 1).
Widget _grade(List<Widget> blocos, {int maxCols = 3, double runSpacing = 36}) => LayoutBuilder(
  builder: (context, c) {
    var cols = c.maxWidth >= 960 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
    if (cols > maxCols) cols = maxCols;
    const gap = 28.0;
    final w = (c.maxWidth - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: runSpacing,
      children: [for (final b in blocos) SizedBox(width: w, child: b)],
    );
  },
);

class _Pagina extends ConsumerWidget {
  final IdentidadeDetalhe d;
  const _Pagina({required this.d});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idt = d.identidade;
    final repo = ref.read(alinhamentoRepositoryProvider);
    Future<void> acao(Future<void> Function() fn) => _acao(context, ref, idt.id, fn);

    // Execução do ID: cada registro pode apontar para uma das visões conectadas.
    final escopo = EscopoRegistro(
      identityId: idt.id,
      visoes: [for (final v in d.visoesConectadas) (id: v.id, titulo: v.titulo, icone: v.icone)],
      pilares: [
        for (final r in ref.watch(pilaresProvider).valueOrNull?.pilares ?? const <PilarResumo>[])
          (id: r.pilar.id, titulo: r.pilar.titulo, icone: r.pilar.icone),
      ],
      onChanged: () => ref.invalidate(identidadeProvider(idt.id)),
    );

    Widget secaoTexto(
      SecaoId s, {
      Widget lead = AlnLinha.bullet,
      String? citacao,
      bool exclusivoTri = false,
      String? fluxoTri,
    }) => _SecaoTexto(
      secao: s,
      itens: d.da(s),
      lead: lead,
      citacao: citacao,
      onAdd: exclusivoTri
          ? null
          : (t) => acao(() => repo.addRegistro('item', {'secao': s.api, 'texto': t}, identityId: idt.id)),
      onAddViaTri: exclusivoTri && fluxoTri != null
          ? () => abrirAssistente(context, fluxo: fluxoTri, preset: {'identity': idt.id})
          : null,
      onEdit: (item) async {
        final r = await alnEditarTexto(context, titulo: s.titulo, texto: item.texto ?? '');
        if (r == null) return;
        await acao(
          () => r.isEmpty ? repo.removeRegistro('item', item.id) : repo.updateRegistro('item', item.id, {'texto': r}),
        );
      },
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: AlnCapaHeader(
            capaUrl: idt.capaUrl,
            icone: idt.icone,
            fallbackIcon: Icons.fingerprint_rounded,
            cor: kAlnPrimary,
            rotaVoltar: '/alinhamento/ids',
            onTrocarCapa: () => alnEscolherCapa(
              context,
              ref,
              (sid) => acao(() => repo.updateIdentidade(idt.id, {'capaStorageId': sid})),
            ),
            onEdit: () async {
              await context.push('/alinhamento/ids/${idt.id}/editar');
              ref.invalidate(identidadeProvider(idt.id));
            },
          ),
        ),
        SliverToBoxAdapter(
          child: AlnCentro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 14),
                Text(idt.titulo, style: alnText(28, weight: FontWeight.w800, spacing: -0.6)),
                if ((idt.descricao ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(idt.descricao!, style: alnText(15, color: const Color(0xFFD1D5DB)).copyWith(height: 1.5)),
                ],
                const SizedBox(height: 24),
                // ── Os 5 Pilares da ID Pessoal Poderosa (1 a 4; o 5º é a Execução Coerente abaixo) ──
                PilaresIdSecao(identityId: idt.id),
                const SizedBox(height: 36),
                const AlnSecaoTitulo(titulo: 'Execução Coerente', emoji: '🧭', cor: kAlnPrimary),
                const SizedBox(height: 6),
                Text(
                  'Tempo de qualidade executando tarefas vitais para o seu desejo de reconhecimento: vitórias, metas, sabedoria.',
                  style: alnText(12.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 12),
                MudarIdCard(identityId: idt.id, tarefas: d.tarefas),
                const SizedBox(height: 12),
                CoerenciaPainel(coerencia: d.coerencia),
                const SizedBox(height: 16),
                RevisoesSecao(d: d, onVoltou: () => ref.invalidate(identidadeProvider(idt.id))),
                const SizedBox(height: 24),
                _AvatarPainel(stats: d.stats),
                const SizedBox(height: 16),
                _PainelStats(stats: d.stats),
                const SizedBox(height: 40),

                // ── Princípios Guia ──
                const AlnSecaoTitulo(titulo: 'Princípios Guia', emoji: '✨', cor: _cPrincipios),
                const SizedBox(height: 20),
                _grade([
                  secaoTexto(SecaoId.motivacao, exclusivoTri: true, fluxoTri: 'id_principios'),
                  secaoTexto(SecaoId.filosofiaVida, exclusivoTri: true, fluxoTri: 'id_principios'),
                  secaoTexto(SecaoId.principio, exclusivoTri: true, fluxoTri: 'id_principios'),
                ]),
                const SizedBox(height: 40),

                // ── Traços de Caráter ──
                const AlnSecaoTitulo(titulo: 'Traços de Caráter', emoji: '🧬', cor: _cTracos),
                const SizedBox(height: 4),
                secaoTexto(
                  SecaoId.traco,
                  lead: const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Text('🔹', style: TextStyle(fontSize: 13)),
                  ),
                  citacao: SecaoId.traco.descricao,
                  exclusivoTri: true,
                  fluxoTri: 'id_traco',
                ),
                const SizedBox(height: 40),

                // ── Jornada ──
                const AlnSecaoTitulo(titulo: 'Jornada', emoji: '🧭', cor: _cJornada),
                const SizedBox(height: 20),
                _grade(maxCols: 2, [
                  _VisoesConectadas(d: d, grandesSonhos: false),
                  _VisoesConectadas(d: d, grandesSonhos: true),
                  MetasSecao(escopo: escopo, metas: d.metas),
                  ConquistasSecao(escopo: escopo, conquistas: d.conquistas),
                ]),
                const SizedBox(height: 40),

                // ── Batalhas, tarefas e habilidades ──
                _grade([
                  TarefasSecao(
                    escopo: escopo,
                    tarefas: d.tarefas,
                    filtroVital: true,
                    novaVital: true,
                    titulo: 'Batalhas/Tarefas Vitais',
                    emoji: '⚔️',
                    cor: kCorBatalhas,
                    pergunta:
                        'Coloque aqui as tarefas essenciais que mais te dão/darão resultado para tornar-se quem você quer ser.',
                    hint: 'Nova batalha vital',
                  ),
                  TarefasSecao(
                    escopo: escopo,
                    tarefas: d.tarefas,
                    filtroVital: false,
                    novaVital: false,
                    titulo: 'Tarefas',
                    emoji: '✅',
                    cor: kCorTarefas,
                    pergunta: 'Demais tarefas que movem essa identidade para frente.',
                    hint: 'Nova tarefa',
                  ),
                  HabilidadesSecao(escopo: escopo, habilidades: d.habilidades),
                ]),
                const SizedBox(height: 40),

                // ── Performance e dor ──
                _grade([
                  _Bloco(
                    titulo: const AlnSecaoTitulo(titulo: 'Rotina de Performance', emoji: '🧠', cor: _cPerformance),
                    child: secaoTexto(SecaoId.rotina, citacao: SecaoId.rotina.descricao),
                  ),
                  _Bloco(
                    titulo: const AlnSecaoTitulo(titulo: 'Filosofias de Performance', emoji: '🧠', cor: _cPerformance),
                    child: secaoTexto(SecaoId.filosofiaPerformance, citacao: SecaoId.filosofiaPerformance.descricao),
                  ),
                  _Bloco(
                    titulo: const AlnSecaoTitulo(titulo: 'Dor', emoji: '💊', cor: _cDor),
                    child: secaoTexto(SecaoId.dor, citacao: SecaoId.dor.descricao),
                  ),
                ]),
                const SizedBox(height: 40),

                // ── Momentos Inesquecíveis ──
                const AlnSecaoTitulo(titulo: 'Momentos Inesquecíveis', emoji: '💗', cor: _cMomentos),
                const SizedBox(height: 18),
                _Momentos(d: d),
                const SizedBox(height: 60),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Bloco extends StatelessWidget {
  final Widget titulo;
  final Widget child;
  const _Bloco({required this.titulo, required this.child});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [titulo, child]);
}

// ── Avatar e XP ───────────────────────────────────────────────────────────────

class _AvatarPainel extends StatelessWidget {
  final StatsIdentidade stats;
  const _AvatarPainel({required this.stats});

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final xps = [
      ('Tarefas', s.xpTarefas),
      ('Tarefas vitais', s.xpTarefasVitais),
      ('Tempo (horas)', s.xpTempo),
      ('Metas', s.xpMetas),
      ('Conquistas', s.xpConquistas),
      ('Marcos', s.xpMarcos),
      ('Conhecimento', s.xpConhecimento),
      ('Sequências 🔥', s.xpSequencia),
      ('Alinhamento ✨', s.xpAlinhamento),
    ];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [kAlnPrimary.withValues(alpha: 0.22), kAlnSurface]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kAlnGold.withValues(alpha: 0.15),
                  border: Border.all(color: kAlnGold, width: 2),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'NÍVEL',
                      style: alnText(8.5, weight: FontWeight.w800, color: kAlnGold, spacing: 1),
                    ),
                    Text(
                      '${s.nivel}',
                      style: alnText(24, weight: FontWeight.w900, color: kAlnGold),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Status do avatar', style: alnText(11, color: kAlnTextSec)),
                    Text(s.statusAvatar, style: alnText(18, weight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: s.progressoNivel,
                        minHeight: 8,
                        backgroundColor: kAlnBorder,
                        valueColor: const AlwaysStoppedAnimation(kAlnGold),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.xpNoNivel}/${s.xpProximoNivel} XP · faltam ${s.xpRestante} XP para o nível ${s.nivel + 1}',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${s.xpTotal}',
                    style: alnText(26, weight: FontWeight.w900, color: kAlnGold),
                  ),
                  Text('XP total', style: alnText(11, color: kAlnTextSec)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, xp) in xps)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: kAlnSurfaceAlt, borderRadius: BorderRadius.circular(10)),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$label  ',
                          style: alnText(11.5, color: kAlnTextSec),
                        ),
                        TextSpan(
                          text: '$xp XP',
                          style: alnText(11.5, weight: FontWeight.w800, color: kAlnGold),
                        ),
                      ],
                    ),
                  ),
                ),
              Tooltip(
                message:
                    'Batalha vital +15 · Tarefa comum +2 · Alinhamento: +50% quando serve a uma visão.\n'
                    'Sequência: +3/dia a partir do 3º dia seguido · Semana perfeita (7 dias) +50.\n'
                    'Meta atingida +100 · Conquista +30 · Marco +150 (× dificuldade: 0,7 · 1 · 1,7 · 2,7) · Hora em tarefas +2.\n'
                    'Hora de estudo +5 · Habilidade dominada +100 · Livro lido +40 · Curso +60 · Pesquisa +10 · Mídia +5.\n'
                    'Do nível N para o N+1: 100 × N XP.',
                child: const Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(Icons.info_outline_rounded, size: 16, color: kAlnTextSec),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PainelStats extends StatelessWidget {
  final StatsIdentidade stats;
  const _PainelStats({required this.stats});

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final ultima = s.ultimaTarefaTitulo == null
        ? '—'
        : '${s.ultimaTarefaTitulo}${s.ultimaTarefaData != null ? ' · ${dataLonga(s.ultimaTarefaData!)}' : ''}';
    final horas = s.tempoGastoHoras == s.tempoGastoHoras.roundToDouble()
        ? s.tempoGastoHoras.toInt().toString()
        : s.tempoGastoHoras.toStringAsFixed(1).replaceAll('.', ',');

    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 960 ? 4 : (c.maxWidth >= 560 ? 2 : 1);
        const gap = 12.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              width: w,
              child: _StatCard(
                titulo: 'Metas',
                icon: Icons.flag_rounded,
                cor: kCorMetas,
                status: s.statusMetas,
                linhas: [
                  ('Metas atingidas', '${s.metasAtingidas}/${s.totalMetas}'),
                  ('Média de progresso', s.mediaProgressoMetas == null ? '—' : '${s.mediaProgressoMetas}%'),
                  ('XP metas', '${s.xpMetas}'),
                ],
              ),
            ),
            SizedBox(
              width: w,
              child: _StatCard(
                titulo: 'Conquistas',
                icon: Icons.emoji_events_rounded,
                cor: kCorConquistas,
                status: s.statusConquistas,
                linhas: [
                  ('Total de conquistas', '${s.totalConquistas}'),
                  ('Total de marcos', '${s.totalMarcos}'),
                  ('XP conquistas · marcos', '${s.xpConquistas} · ${s.xpMarcos}'),
                ],
              ),
            ),
            SizedBox(
              width: w,
              child: _StatCard(
                titulo: 'Tarefas',
                icon: Icons.check_circle_rounded,
                cor: kCorTarefas,
                status: s.statusTarefas,
                linhas: [
                  ('Tarefas feitas', '${s.tarefasFeitas}/${s.totalTarefas}'),
                  ('Tempo gasto', '${horas}h'),
                  ('Última vencida', ultima),
                  ('XP tarefas · vitais · tempo', '${s.xpTarefas} · ${s.xpTarefasVitais} · ${s.xpTempo}'),
                ],
              ),
            ),
            SizedBox(
              width: w,
              child: _StatCard(
                titulo: 'Conhecimento',
                icon: Icons.psychology_rounded,
                cor: kCorHabilidades,
                status: s.statusConhecimento,
                linhas: [
                  ('Habilidades ativas', '${s.habilidadesAtivas}/${s.totalHabilidades}'),
                  ('Total XP conhecimento', '${s.xpConhecimento}'),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String titulo;
  final IconData icon;
  final Color cor;
  final String status;
  final List<(String, String)> linhas;
  const _StatCard({
    required this.titulo,
    required this.icon,
    required this.cor,
    required this.status,
    required this.linhas,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kAlnBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: cor, size: 18),
            const SizedBox(width: 6),
            Text(titulo, style: alnText(14, weight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          status,
          style: alnText(12, weight: FontWeight.w700, color: cor),
        ),
        const SizedBox(height: 8),
        for (final (label, valor) in linhas)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(label, style: alnText(12, color: kAlnTextSec)),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    valor,
                    textAlign: TextAlign.right,
                    style: alnText(12.5, weight: FontWeight.w700),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

// ── Seções de texto ───────────────────────────────────────────────────────────

class _SecaoTexto extends StatelessWidget {
  final SecaoId secao;
  final List<ItemId> itens;
  final Widget lead;
  final String? citacao;
  final Future<void> Function(String texto)? onAdd;
  final VoidCallback? onAddViaTri;
  final void Function(ItemId item) onEdit;

  const _SecaoTexto({
    required this.secao,
    required this.itens,
    required this.lead,
    required this.citacao,
    this.onAdd,
    this.onAddViaTri,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final subtitulo = citacao == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (subtitulo) ...[
          Text(secao.titulo, style: alnText(16, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(secao.descricao, style: alnText(12.5, color: kAlnTextSec)),
          const SizedBox(height: 8),
          const Divider(color: kAlnBorder, height: 1),
          const SizedBox(height: 6),
        ] else
          AlnCitacao(citacao!),
        for (final item in itens) AlnLinha(lead: lead, texto: item.texto ?? '', onTap: () => onEdit(item)),
        if (onAdd != null)
          AlnAddField(hint: secao.placeholder, onAdd: onAdd!)
        else if (onAddViaTri != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onAddViaTri,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B).withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.smart_toy_rounded, size: 14, color: Color(0xFF38BDF8)),
                    const SizedBox(width: 6),
                    Text(
                      'Adicionar pelo TRI',
                      style: alnText(12, color: const Color(0xFF38BDF8), weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ── Visões conectadas (Vision Board / Grandes Sonhos) ─────────────────────────

class _VisoesConectadas extends ConsumerWidget {
  final IdentidadeDetalhe d;
  final bool grandesSonhos;
  const _VisoesConectadas({required this.d, required this.grandesSonhos});

  bool _doGrupo(VisaoLink v) => (v.tipo == TipoVisao.grandeSonho) == grandesSonhos;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final idtId = d.identidade.id;
    final conectadas = d.visoesConectadas.where(_doGrupo).toList();

    return AlnSubSecao(
      titulo: grandesSonhos ? 'Grandes Sonhos' : 'Vision Board',
      emoji: grandesSonhos ? '🚀' : '🌌',
      cor: grandesSonhos ? const Color(0xFFF472B6) : kAlnPrimary,
      pergunta: grandesSonhos
          ? 'Quais grandes sonhos essa identidade vai realizar?'
          : 'Quais visões do seu vision board essa identidade sustenta?',
      children: [
        for (final v in conectadas)
          AlnLinha(
            lead: Text(v.icone ?? (v.conquistada ? '🏆' : '✨'), style: const TextStyle(fontSize: 15)),
            texto: v.titulo,
            subtitulo: v.conquistada ? 'Conquistada' : null,
            onTap: () async {
              await context.push('/alinhamento/visoes/${v.id}');
              ref.invalidate(identidadeProvider(idtId));
            },
            trailing: IconButton(
              tooltip: 'Desconectar',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
              onPressed: () => _acao(context, ref, idtId, () => repo.conectarVisao(v.id, null)),
            ),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: EdgeInsets.zero),
          icon: const Icon(Icons.add_link_rounded, size: 18),
          label: Text(
            grandesSonhos ? 'Conectar grande sonho' : 'Conectar visão',
            style: alnText(13.5, color: kAlnTextSec),
          ),
          onPressed: () => _conectar(context, ref),
        ),
      ],
    );
  }

  Future<void> _conectar(BuildContext context, WidgetRef ref) async {
    final idtId = d.identidade.id;
    final disponiveis = d.todasVisoes.where((v) => _doGrupo(v) && v.identityId != idtId).toList();
    final escolhida = await showModalBottomSheet<VisaoLink>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                grandesSonhos ? 'Conectar grande sonho' : 'Conectar visão',
                style: alnText(16, weight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (disponiveis.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    grandesSonhos
                        ? 'Nenhum grande sonho disponível. Crie um no Vision Board (tipo "Grandes Sonhos").'
                        : 'Nenhuma visão disponível. Crie uma no Vision Board.',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final v in disponiveis)
                        ListTile(
                          leading: Text(v.icone ?? '✨', style: const TextStyle(fontSize: 20)),
                          title: Text(v.titulo, style: alnText(14, weight: FontWeight.w600)),
                          subtitle: Text(
                            v.identityId != null
                                ? '${v.tipo.label} · conectada a outro ID (será movida)'
                                : v.tipo.label,
                            style: alnText(11.5, color: kAlnTextSec),
                          ),
                          onTap: () => Navigator.pop(ctx, v),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (escolhida == null || !context.mounted) return;
    await _acao(context, ref, idtId, () => ref.read(alinhamentoRepositoryProvider).conectarVisao(escolhida.id, idtId));
  }
}

// ── Momentos Inesquecíveis (galeria) ──────────────────────────────────────────

class _Momentos extends ConsumerStatefulWidget {
  final IdentidadeDetalhe d;
  const _Momentos({required this.d});

  @override
  ConsumerState<_Momentos> createState() => _MomentosState();
}

class _MomentosState extends ConsumerState<_Momentos> {
  bool _ocupado = false;

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final idtId = widget.d.identidade.id;
    return AlnGaleria(
      imagens: [for (final i in widget.d.da(SecaoId.momento)) (id: i.id, url: i.url)],
      ocupado: _ocupado,
      onRemove: (id) => _acao(context, ref, idtId, () => repo.removeRegistro('item', id)),
      onAdd: () async {
        final picked = await FilePicker.pickFile(type: FileType.image);
        if (picked == null || !context.mounted) return;
        setState(() => _ocupado = true);
        await _acao(context, ref, idtId, () async {
          final bytes = await picked.readAsBytes();
          final storageId = await repo.uploadImagem(bytes, picked.name);
          await repo.addRegistro('item', {'secao': SecaoId.momento.api, 'storageId': storageId}, identityId: idtId);
        });
        if (mounted) setState(() => _ocupado = false);
      },
    );
  }
}
