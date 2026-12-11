import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/zona_hub.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'mapa_screen.dart' show ResumoPilaresMapa;
import 'piramide_screen.dart' show brl, corScore;
import 'widgets/planner_graficos_card.dart';
import 'widgets/planner_mes_seletor_barra.dart';
import 'services/planner_financeiro_pdf_service.dart';

const _ouro = Color(0xFFFBBF24);
const _laranja = Color(0xFFE8913A);
const _kDias = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

String _ddmm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
String _api(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Widget _barra(double v, Color cor, {double altura = 6}) => ClipRRect(
  borderRadius: BorderRadius.circular(altura),
  child: LinearProgressIndicator(
    value: v.clamp(0, 1).toDouble(),
    minHeight: altura,
    backgroundColor: kAlnBorder,
    valueColor: AlwaysStoppedAnimation(cor),
  ),
);

Widget _card({required Widget child, Color? borda, EdgeInsets padding = const EdgeInsets.all(14)}) => Container(
  width: double.infinity,
  padding: padding,
  decoration: BoxDecoration(
    color: kAlnSurface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: borda ?? kAlnBorder),
  ),
  child: child,
);

/// Zona de Alinhamento: a Jornada de Direcionamento, Autoconhecimento e Alinhamento da sua Visão Infinita
/// com suas Batalhas Diárias, pelos 8 Horizontes da clareza mental.
class ZonaAlinhamentoScreen extends ConsumerWidget {
  const ZonaAlinhamentoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: 1),
      body: ref
          .watch(zonaAlinhamentoProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (z) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => ref.invalidate(zonaAlinhamentoProvider),
              child: ListView(
                padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 16, bottom: 48),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AlnLembretesCard(),
                        _Cabecalho(z: z),
                        const SizedBox(height: 12),
                        _ProximoPasso(z: z),
                        const SizedBox(height: 14),
                        AlnLinksRapidos(
                          links: [
                            ('🔱', 'Triforce', '/alinhamento/triforce'),
                            ('🏗️', 'Business · Infra de IA', '/alinhamento/business'),
                            ('🗓️', 'Calendário Vital', '/alinhamento/calendario'),
                            ('🗺', 'Mapa dos pilares', '/alinhamento/mapa'),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const _Secao('🏛', 'Pilares da vida', child: ResumoPilaresMapa()),
                        _Secao(
                          '🧵',
                          'Fio de Ouro',
                          resumo: '${z.fios.length} meta(s) conectada(s)',
                          info:
                              'Visão sistêmica: cada meta conectada da visão infinita até a batalha de hoje. '
                              'Elos quebrados mostram onde o planejamento perde força.',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (z.fios.isEmpty)
                                Text('Crie uma meta para ver o fio de ouro.', style: alnText(13, color: _laranja)),
                              for (final f in z.fios) ...[_FioCard(f: f), const SizedBox(height: 10)],
                            ],
                          ),
                        ),
                        const _Secao('🛠️', 'Ferramentas de maestria', child: _Ferramentas()),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }
}

/// Seção recolhida da Zona de Alinhamento.
class _Secao extends StatelessWidget {
  final String emoji;
  final String titulo;
  final String? resumo;
  final String? info;
  final Widget child;
  const _Secao(this.emoji, this.titulo, {this.resumo, this.info, required this.child});

  @override
  Widget build(BuildContext context) => AlnRecolhivel(
    emoji: emoji,
    titulo: titulo,
    resumo: resumo,
    info: info,
    aberto: false,
    children: [Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: child)],
  );
}

/// "👉 Seu próximo passo": o primeiro horizonte vazio de cima para baixo; senão o mais fraco (abaixo de 70%).
/// Com tudo forte, manda para a Zona de Ação.
class _ProximoPasso extends ConsumerWidget {
  final ZonaAlinhamento z;
  const _ProximoPasso({required this.z});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = z.horizontes.lista;
    final vazio = lista.where((x) => x.total == 0).firstOrNull;
    final fracos = lista.where((x) => x.total > 0 && x.saude < 70).toList()..sort((a, b) => a.saude.compareTo(b.saude));
    final alvo = vazio ?? fracos.firstOrNull;
    final titulo = alvo == null ? '✅ Seus 8 horizontes estão fortes' : 'H${alvo.n} ${alvo.emoji} ${alvo.titulo}';
    final porque = alvo == null
        ? 'Agora é executar: vá para a Zona de Ação e vença as batalhas de hoje.'
        : (alvo.total == 0
              ? 'Ainda está vazio. ${alvo.pergunta}'
              : 'Está em ${alvo.saude}%: é o elo mais fraco da sua escada. ${alvo.pergunta}');
    final rota = alvo?.rota ?? '/alinhamento/acao';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnPrimary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '👉 SEU PRÓXIMO PASSO',
            style: alnText(11.5, weight: FontWeight.w800, color: kAlnGold, spacing: 0.8),
          ),
          const SizedBox(height: 4),
          Text(titulo, style: alnText(16, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            porque,
            style: alnText(12.5, color: kAlnTextSec),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
              onPressed: () async {
                await context.push(rota);
                ref.invalidate(zonaAlinhamentoProvider);
              },
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: Text(alvo == null ? 'Ir para a Zona de Ação' : 'Abrir ${alvo.titulo}'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cabecalho extends StatelessWidget {
  final ZonaAlinhamento z;
  const _Cabecalho({required this.z});

  @override
  Widget build(BuildContext context) {
    final h = z.horizontes;
    final g = z.gamificacao;
    return _card(
      borda: kAlnPrimary.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('🧭 Zona de Alinhamento', style: alnText(17, weight: FontWeight.w800)),
              const AlnInfo(
                titulo: 'Zona de Alinhamento',
                texto:
                    'Para que serve: conferir se o que você faz HOJE está ligado ao que você quer para a VIDA.\n\n'
                    'Como usar (5 min por semana):\n'
                    '1. Olhe o % de Alinhamento vertical: é a média dos 8 horizontes.\n'
                    '2. Siga o "👉 Seu próximo passo": ele aponta o horizonte vazio ou mais fraco.\n'
                    '3. Na escada dos 8 horizontes, toque em qualquer um para abrir e preencher.\n\n'
                    'No dia a dia você usa a ⚔️ Zona de Ação; esta tela é para revisar a direção.',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Alinhamento vertical', style: alnText(12, color: kAlnTextSec)),
                    Text(
                      '${h.alinhamentoVertical}%',
                      style: alnText(30, weight: FontWeight.w900, color: corScore(h.alinhamentoVertical)),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => context.push('/alinhamento/gamificacao'),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        g.statusAvatar,
                        style: alnText(13, weight: FontWeight.w800, color: _ouro),
                      ),
                      Text('Nível ${g.nivel} · ${g.xpTotal} XP', style: alnText(12, color: kAlnTextSec)),
                      const SizedBox(height: 4),
                      SizedBox(width: 120, child: _barra(g.xpNoNivel / g.xpProximoNivel, _ouro)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(h.mensagem, style: alnText(12.5, color: kAlnTextSec)),
        ],
      ),
    );
  }
}

/// Uma meta conectada da visão infinita à batalha de hoje.
class _FioCard extends StatelessWidget {
  final FioDeOuro f;
  const _FioCard({required this.f});

  @override
  Widget build(BuildContext context) {
    final cor = corScore(f.integridade);
    return _card(
      borda: cor.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  f.foco ? '⭐ Meta em foco' : '🎯 Meta',
                  style: alnText(12, weight: FontWeight.w800, color: kAlnTextSec),
                ),
              ),
              Text(
                'Integridade ${f.integridade}%',
                style: alnText(12, weight: FontWeight.w800, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < f.elos.length; i++)
            InkWell(
              onTap: () => context.push(f.elos[i].rota),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 18,
                      child: Text(
                        f.elos[i].valor == null ? '○' : '●',
                        style: alnText(12, color: f.elos[i].valor == null ? _laranja : _ouro),
                      ),
                    ),
                    SizedBox(
                      width: 118,
                      child: Text(f.elos[i].label, style: alnText(11.5, color: kAlnTextSec)),
                    ),
                    Expanded(
                      child: Text(
                        f.elos[i].valor ?? 'Elo quebrado — toque para conectar',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(12.5, color: f.elos[i].valor == null ? _laranja : Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Ferramentas extends StatelessWidget {
  const _Ferramentas();

  static const _itens = [
    ('👁️', '3 Visões Infinitas', '/alinhamento/visoes-infinitas'),
    ('☯️', 'Yin Yang', '/alinhamento/yinyang'),
    ('🔺', 'Pirâmide da Vida Produtiva', '/alinhamento/piramide'),
    ('🔱', 'Triforce', '/alinhamento/triforce'),
    ('⚡', 'Lei da Atração (ALL IN)', '/alinhamento/lei-atracao'),
    ('🥰', 'Dia, semana e vida ideal', '/alinhamento/semana-ideal'),
    ('🎬', 'Rituais de pré-performance', '/alinhamento/rituais'),
    ('📓', 'Diário de Performance', '/alinhamento/diario'),
    ('📈', 'O que eu controlo', '/alinhamento/fatores'),
    ('🗓️', 'Ciclo de 12 semanas', '/alinhamento/ciclos'),
    ('📅', 'Dias do ciclo', '/alinhamento/dias'),
    ('🍽️', 'Itens & Cardápio', '/alinhamento/cardapio'),
    ('🏃', 'Corridas', '/alinhamento/corridas'),
    ('👥', 'Tribo & Pessoas', '/alinhamento/tribo'),
    ('🏆', 'Conquistas', '/alinhamento/conquistas'),
    ('🚫', 'Lista do Não', '/alinhamento/lista-nao'),
  ];

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (emoji, titulo, rota) in _itens)
        ActionChip(avatar: Text(emoji), label: Text(titulo), onPressed: () => context.push(rota)),
    ],
  );
}

// ── Calendário Vital ─────────────────────────────────────────────────────────

/// Calendário Vital: as batalhas, eventos, hábitos, metas, estimativas e contas da semana.
class CalendarioVitalScreen extends ConsumerStatefulWidget {
  const CalendarioVitalScreen({super.key});

  @override
  ConsumerState<CalendarioVitalScreen> createState() => _CalendarioVitalScreenState();
}

class _CalendarioVitalScreenState extends ConsumerState<CalendarioVitalScreen> {
  late DateTime _segunda = _segundaDe(DateTime.now());

  static DateTime _segundaDe(DateTime d) {
    final dia = DateTime(d.year, d.month, d.day);
    return dia.subtract(Duration(days: dia.weekday - 1));
  }

  Future<void> _marcar(ItemCalendario it) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).marcarHoje(it.id, !it.feito);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(calendarioVitalProvider(_api(_segunda)));
    ref.invalidate(hojeProvider);
  }

  @override
  Widget build(BuildContext context) {
    final chave = _api(_segunda);
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🗓️ Calendário Vital', style: alnText(18, weight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Nova batalha',
            icon: const Icon(Icons.add_rounded, color: Colors.white),
            onPressed: () async {
              await abrirAssistente(context, fluxo: 'tarefa');
              ref.invalidate(calendarioVitalProvider(chave));
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                  onPressed: () => setState(() => _segunda = _segunda.subtract(const Duration(days: 7))),
                ),
                Expanded(
                  child: Text(
                    '${_ddmm(_segunda)} – ${_ddmm(_segunda.add(const Duration(days: 6)))}',
                    textAlign: TextAlign.center,
                    style: alnText(14, weight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _segunda = _segundaDe(DateTime.now())),
                  child: const Text('Hoje'),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                  onPressed: () => setState(() => _segunda = _segunda.add(const Duration(days: 7))),
                ),
              ],
            ),
          ),
          Expanded(
            child: ref
                .watch(calendarioVitalProvider(chave))
                .when(
                  loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
                  error: (e, _) => Center(
                    child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
                  ),
                  data: (cal) => RefreshIndicator(
                    color: kAlnPrimary,
                    onRefresh: () async => ref.invalidate(calendarioVitalProvider(chave)),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                      children: [
                        Text(
                          'Batalhas vitais do dia a dia: tempo, dinheiro e energia aplicados no que gera alavancagem.',
                          style: alnText(12.5, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 10),
                        for (final d in cal.dias) _DiaCard(d: d, marcar: _marcar),
                      ],
                    ),
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

class _DiaCard extends StatelessWidget {
  final DiaCalendario d;
  final Future<void> Function(ItemCalendario) marcar;
  const _DiaCard({required this.d, required this.marcar});

  @override
  Widget build(BuildContext context) {
    final podeMarcar = d.hoje;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: d.hoje ? kAlnPrimary : kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_kDias[d.dia.weekday - 1]} ${_ddmm(d.dia)}${d.hoje ? ' · Hoje' : ''}',
                  style: alnText(14, weight: FontWeight.w800, color: d.hoje ? kAlnPrimary : Colors.white),
                ),
              ),
              if (d.vitais > 0) Text('⚔️ ${d.vitais}', style: alnText(12, weight: FontWeight.w800)),
            ],
          ),
          if (d.itens.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Livre', style: alnText(12, color: kAlnTextSec)),
            ),
          for (final it in d.itens)
            InkWell(
              onTap: () => context.push(it.rota),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    if (podeMarcar && (it.tipo == 'tarefa' || it.tipo == 'habito'))
                      SizedBox(
                        width: 28,
                        height: 24,
                        child: Checkbox(
                          value: it.feito,
                          visualDensity: VisualDensity.compact,
                          onChanged: (_) => marcar(it),
                        ),
                      )
                    else
                      SizedBox(width: 28, child: Text(it.feito ? '✅' : it.emoji, style: alnText(12))),
                    if (it.horario != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(it.horario!, style: alnText(11.5, color: kAlnTextSec)),
                      ),
                    Expanded(
                      child: Text(
                        it.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(
                          13,
                          color: it.feito ? kAlnTextSec : (it.atrasado ? _laranja : Colors.white),
                        ).copyWith(decoration: it.feito ? TextDecoration.lineThrough : null),
                      ),
                    ),
                    if (it.valor != null) Text(brl(it.valor!), style: alnText(11.5, color: kAlnTextSec)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Planner Financeiro ───────────────────────────────────────────────────────

/// Planner Financeiro: segurança financeira, contas do mês e o dinheiro dos planos de ação e metas.
class PlannerFinanceiroScreen extends ConsumerWidget {
  const PlannerFinanceiroScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      navIndex: AlnBottomNav.financeiro,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF8B5CF6), size: 20),
            ),
            const SizedBox(width: 10),
            Text('Planner Financeiro', style: alnText(18, weight: FontWeight.w800)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => PlannerFinanceiroPdfService.gerarRelatorio(context, ref),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: const Text('Exportar PDF', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ),
        ],
      ),
      body: ref
          .watch(plannerFinanceiroProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (p) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => ref.invalidate(plannerFinanceiroProvider),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                children: [
                  const PlannerMesSeletorBarra(),
                  const SizedBox(height: 16),
                  PlannerGraficosCard(planner: p),
                ],
              ),
            ),
          ),
    );
  }
}

// ── Gamificação ──────────────────────────────────────────────────────────────

/// Gamificação: XP, nível, avatares por ID, missões da semana, sequências e conquistas.
class GamificacaoScreen extends ConsumerWidget {
  const GamificacaoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('🏆 Gamificação', style: alnText(18, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(gamificacaoProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
            data: (gm) {
              final g = gm.global;
              return RefreshIndicator(
                color: kAlnPrimary,
                onRefresh: () async => ref.invalidate(gamificacaoProvider),
                child: AlnCentro(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                    children: [
                      _card(
                        borda: _ouro.withValues(alpha: 0.5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.statusAvatar,
                              style: alnText(22, weight: FontWeight.w900, color: _ouro),
                            ),
                            Text('Nível ${g.nivel} · ${g.xpTotal} XP no total', style: alnText(13.5)),
                            const SizedBox(height: 10),
                            _barra(g.xpNoNivel / g.xpProximoNivel, _ouro, altura: 10),
                            const SizedBox(height: 4),
                            Text(
                              '${g.xpNoNivel}/${g.xpProximoNivel} XP · faltam ${gm.xpRestante} para o nível ${g.nivel + 1}'
                              '${gm.proximoAvatar != null ? ' · próximo avatar: ${gm.proximoAvatar!.titulo} (nível ${gm.proximoAvatar!.nivel})' : ''}',
                              style: alnText(12, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text('🎯 Missões da semana', style: alnText(16, weight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      for (final m in gm.missoes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${m.completa ? '✅ ' : ''}${m.titulo}',
                                      style: alnText(13, color: m.completa ? const Color(0xFF10B981) : Colors.white),
                                    ),
                                  ),
                                  Text('${m.feito}/${m.alvo} · +${m.xp} XP', style: alnText(12, color: kAlnTextSec)),
                                ],
                              ),
                              const SizedBox(height: 4),
                              _barra(
                                m.alvo == 0 ? 0 : m.feito / m.alvo,
                                m.completa ? const Color(0xFF10B981) : kAlnPrimary,
                              ),
                            ],
                          ),
                        ),
                      Text(
                        'Missões são metas de processo, não de resultado: medem a constância da execução.',
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 18),
                      if (gm.ids.isNotEmpty) ...[
                        Text('🧬 Avatares dos seus IDs', style: alnText(16, weight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        for (final i in gm.ids)
                          InkWell(
                            onTap: () => context.push('/alinhamento/ids/${i.id}'),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${i.icone ?? '🧬'} ${i.titulo} · ${i.nivel.statusAvatar} · nível ${i.nivel.nivel}',
                                    style: alnText(13),
                                  ),
                                  const SizedBox(height: 4),
                                  _barra(i.nivel.xpNoNivel / i.nivel.xpProximoNivel, kAlnPrimary, altura: 5),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                      ],
                      if (gm.fontes.isNotEmpty) ...[
                        Text('⚡ De onde vem seu XP', style: alnText(16, weight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        for (final f in gm.fontes)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Expanded(child: Text(f.titulo, style: alnText(13))),
                                Text(
                                  '${f.xp} XP',
                                  style: alnText(12.5, weight: FontWeight.w700, color: _ouro),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 14),
                      ],
                      if (gm.sequencias.isNotEmpty) ...[
                        Text('🔥 Sequências', style: alnText(16, weight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        for (final s in gm.sequencias) Text('🔥 ${s.dias} dia(s) · ${s.titulo}', style: alnText(13)),
                        const SizedBox(height: 14),
                      ],
                      if (gm.conquistas.isNotEmpty) ...[
                        Text('🏆 Conquistas recentes', style: alnText(16, weight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        for (final c in gm.conquistas)
                          Text(
                            '${c.tipo == 'marco' ? '🏁' : '🏆'} ${c.titulo}${c.data != null ? ' · ${_ddmm(c.data!)}' : ''} · +${c.xp} XP',
                            style: alnText(13),
                          ),
                        const SizedBox(height: 14),
                      ],
                      Text('🪜 Jornada do avatar', style: alnText(16, weight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      for (final a in gm.avatares)
                        Text(
                          '${g.nivel >= a.nivel ? '●' : '○'} Nível ${a.nivel}+ · ${a.titulo}',
                          style: alnText(13, color: g.nivel >= a.nivel ? _ouro : kAlnTextSec),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }
}
