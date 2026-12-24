import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/triforce.dart';
import '../data/vida.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show CheckinDiaCard;
import 'yinyang_screen.dart' show YinYangCard;
import 'forcas_widgets.dart' show TresForcasCard;
import 'odisseia_ano_card.dart';
import 'widgets/lei_da_atracao_card.dart';
import 'widgets/modelo_dinheiro_card.dart';
import 'widgets/decisao_financeira_card.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

const kCorTriforce = Color(0xFFF5C542);
const kCorVital3 = Color(0xFFF5B942);

Color corForca(int score) {
  if (score >= 80) return const Color(0xFF10B981);
  if (score >= 60) return const Color(0xFFF5C542);
  if (score >= 40) return const Color(0xFFE8913A);
  return const Color(0xFFF87171);
}

/// O triângulo Triforce: cada triângulo acende conforme a força (topo = Alinhamento,
/// esquerda = Foco Seletivo, direita = Motivação Autônoma).
class TriforceTriangulo extends StatelessWidget {
  final int alinhamento;
  final int foco;
  final int motivacao;
  final double tamanho;
  const TriforceTriangulo({
    super.key,
    required this.alinhamento,
    required this.foco,
    required this.motivacao,
    this.tamanho = 130,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tamanho,
    height: tamanho * 0.87,
    child: CustomPaint(painter: _TriforcePainter(alinhamento, foco, motivacao)),
  );
}

class _TriforcePainter extends CustomPainter {
  final int a;
  final int f;
  final int m;
  _TriforcePainter(this.a, this.f, this.m);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Path tri(Offset p1, Offset p2, Offset p3) => Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..close();
    void desenhar(Path p, int score) {
      final cor = corForca(score);
      canvas.drawPath(p, Paint()..color = cor.withValues(alpha: 0.12 + 0.75 * (score.clamp(0, 100) / 100)));
      canvas.drawPath(
        p,
        Paint()
          ..color = cor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    const g = 3.0; // espaço entre os triângulos
    desenhar(tri(Offset(w / 2, 0), Offset(w * 0.75 - g, h / 2 - g), Offset(w * 0.25 + g, h / 2 - g)), a);
    desenhar(tri(Offset(w * 0.25, h / 2 + g / 2), Offset(w / 2 - g, h), Offset(0, h)), f);
    desenhar(tri(Offset(w * 0.75, h / 2 + g / 2), Offset(w, h), Offset(w / 2 + g, h)), m);
  }

  @override
  bool shouldRepaint(covariant _TriforcePainter old) => old.a != a || old.f != f || old.m != m;
}

/// Card da tela Hoje: as 3 forças, a mais fraca e o check-in de energia.
class TriforceCard extends ConsumerWidget {
  const TriforceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(triforceProvider).value;
    if (p == null) return const SizedBox.shrink();
    final a = p.forca('alinhamento');
    final f = p.forca('foco');
    final m = p.forca('motivacao');
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: kCorTriforce.withValues(alpha: 0.4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.go('/alinhamento/triforce'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TriforceTriangulo(
                    alinhamento: a?.score ?? 0,
                    foco: f?.score ?? 0,
                    motivacao: m?.score ?? 0,
                    tamanho: 96,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'TRIFORCE',
                                style: alnText(11, weight: FontWeight.w900, color: kCorTriforce, spacing: 1.4),
                              ),
                            ),
                            Text(
                              '${p.triforce}%',
                              style: alnText(18, weight: FontWeight.w900, color: corForca(p.triforce)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final x in p.forcas)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Row(
                              children: [
                                Text(x.emoji, style: const TextStyle(fontSize: 12)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    x.titulo,
                                    overflow: TextOverflow.ellipsis,
                                    style: alnText(12, weight: x.chave == p.fraca ? FontWeight.w800 : FontWeight.w500),
                                  ),
                                ),
                                Text(
                                  '${x.score}%',
                                  style: alnText(12, weight: FontWeight.w800, color: corForca(x.score)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(p.conselho, style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.4)),
              const SizedBox(height: 10),
              EnergiaCheckin(atual: p.energiaHoje),
              if (p.sugestaoEnergia != null) ...[
                const SizedBox(height: 6),
                Text(p.sugestaoEnergia!.mensagem, style: alnText(12.5, weight: FontWeight.w600)),
              ],
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                children: [
                  TextButton(onPressed: () => abrirCheckinSaude(context), child: const Text('❤️ Check-in de saúde')),
                  TextButton(onPressed: () => context.push('/alinhamento/piramide'), child: const Text('🔺 Pirâmide')),
                  TextButton(
                    onPressed: () => context.push('/alinhamento/horizontes'),
                    child: const Text('🧭 8 Horizontes'),
                  ),
                  TextButton(onPressed: () => context.push('/alinhamento/ciclos'), child: const Text('🗓️ Ciclo')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Check-in de energia do dia (1–5).
class EnergiaCheckin extends ConsumerWidget {
  final int? atual;
  const EnergiaCheckin({super.key, required this.atual});

  static const _emojis = ['🪫', '😮‍💨', '🙂', '💪', '⚡'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Text('Energia hoje', style: alnText(12, color: kAlnTextSec)),
        const SizedBox(width: 8),
        for (var n = 1; n <= 5; n++)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () async {
                try {
                  await ref.read(alinhamentoRepositoryProvider).registrarEnergia(n);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
                ref.invalidate(triforceProvider);
              },
              child: Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: atual == n ? kAlnPrimary.withValues(alpha: 0.35) : kAlnSurfaceAlt,
                  border: Border.all(color: atual == n ? kAlnPrimary : kAlnBorder),
                ),
                child: Text(_emojis[n - 1], style: const TextStyle(fontSize: 15)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Tela Triforce: as 3 forças em detalhe, os 3 inimigos, energia, tarefas travadas,
/// Lista do Não e Tribo.
class TriforceScreen extends ConsumerWidget {
  const TriforceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: 4),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Sistema Triforce', style: alnText(18, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(triforceProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(triforceProvider)),
            data: (p) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => ref.invalidate(triforceProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 48),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: TriforceTriangulo(
                            alinhamento: p.forca('alinhamento')?.score ?? 0,
                            foco: p.forca('foco')?.score ?? 0,
                            motivacao: p.forca('motivacao')?.score ?? 0,
                            tamanho: 190,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: Text(
                            'Triforce ${p.triforce}%',
                            style: alnText(24, weight: FontWeight.w900, color: corForca(p.triforce)),
                          ),
                        ),
                        Center(
                          child: Text(
                            'Uma vida mais significativa, centrada no essencial e com mais autonomia.',
                            textAlign: TextAlign.center,
                            style: alnText(12.5, color: kAlnTextSec),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: kCorTriforce.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: kCorTriforce.withValues(alpha: 0.35)),
                          ),
                          child: Text(p.conselho, style: alnText(13.5, weight: FontWeight.w600)),
                        ),
                        const SizedBox(height: 12),
                        const OdisseiaAnoCard(),
                        const SizedBox(height: 12),
                        _IntervencaoEmergenciaCard(p: p),
                        _TedPainelCard(ted: p.ted, energiaHoje: p.energiaHoje),
                        const SizedBox(height: 12),
                        const LeiDaAtracaoCard(),
                        const SizedBox(height: 12),
                        const ModeloDinheiroCard(),
                        const SizedBox(height: 12),
                        const DecisaoFinanceiraCard(),
                        const SizedBox(height: 12),
                        _BotoesCiclosAcao(p: p),
                        if (p.travadas.isNotEmpty) ...[
                          _Travadas(p: p),
                          const SizedBox(height: 14),
                        ],
                        _AlnToggleCard(
                          titulo: 'As 3 Forças & Yin Yang',
                          emoji: '☯️',
                          cor: kCorTriforce,
                          badge: '${p.triforce}%',
                          inicialAberto: false,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const YinYangCard(),
                              const SizedBox(height: 14),
                              for (final f in p.forcas) ...[
                                _ForcaCard(f: f, fraca: f.chave == p.fraca),
                                const SizedBox(height: 10),
                              ],
                              const TresForcasCard(),
                            ],
                          ),
                        ),
                        _AlnToggleCard(
                          titulo: 'Os 3 Inimigos (Revisão)',
                          emoji: '🚫',
                          cor: const Color(0xFFF87171),
                          badge: p.inimigosAtual != null ? 'Auditado' : 'Pendente',
                          inicialAberto: false,
                          child: _Inimigos(p: p),
                        ),
                        _AlnToggleCard(
                          titulo: 'Energia & Tarefas Compatíveis',
                          emoji: '🔋',
                          cor: const Color(0xFF10B981),
                          badge: p.ted?.energia.rotulo ?? (p.energiaHoje != null ? 'Nível ${p.energiaHoje}' : 'Check-in'),
                          inicialAberto: false,
                          child: _EnergiaSecao(p: p),
                        ),
                        if (p.travadas.isEmpty) ...[
                          _AlnToggleCard(
                            titulo: 'Tarefas Travadas (0)',
                            emoji: '🧱',
                            cor: const Color(0xFFE8913A),
                            badge: 'Zerado 👏',
                            inicialAberto: false,
                            child: _Travadas(p: p),
                          ),
                        ],
                        const _AlnToggleCard(
                          titulo: 'Octógono da Motivação (8 Drives)',
                          emoji: '🎯',
                          cor: Color(0xFFA78BFA),
                          inicialAberto: false,
                          child: _OctogonoSecao(),
                        ),
                        _AlnToggleCard(
                          titulo: 'Bancos de Dados Originais (Sistema)',
                          emoji: '📁',
                          cor: kCorTriforce,
                          badge: '9 bancos',
                          inicialAberto: false,
                          child: LayoutBuilder(
                            builder: (context, c) {
                              final cols = c.maxWidth >= 700 ? 3 : 2;
                              final w = (c.maxWidth - 10 * (cols - 1)) / cols;
                              const atalhos = [
                                (
                                  '🔺',
                                  'Pirâmide',
                                  '5 Pilares da Vida Produtiva: base primeiro.',
                                  '/alinhamento/piramide',
                                ),
                                ('🧭', '8 Horizontes', 'Do propósito à ação de hoje.', '/alinhamento/horizontes'),
                                (
                                  '🗓️',
                                  'Ciclo de 12 semanas',
                                  'Placar semanal e revisão de ciclo.',
                                  '/alinhamento/ciclos',
                                ),
                                ('👥', 'Pessoas', 'Tempo de qualidade com quem importa.', '/alinhamento/pessoas'),
                                ('🧠', 'Segundo Cérebro', 'Notas PARA e biblioteca.', '/alinhamento/cerebro'),
                                ('🤝', 'Tribo', 'Parceiros de compromisso.', '/alinhamento/tribo'),
                                ('🚫', 'Lista do Não', 'O que você decidiu não perseguir.', '/alinhamento/lista-nao'),
                                (
                                  '📋',
                                  'Quadro & Matriz',
                                  'Kanban e matriz vital × urgente.',
                                  '/alinhamento/tarefas?visao=kanban',
                                ),
                                (
                                  '⚡',
                                  'Lei da Atração',
                                  'Afirmação vs. Declaração & Compromisso ALL IN.',
                                  '/alinhamento/lei-atracao',
                                ),
                              ];
                              return Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final (e, t, x, r) in atalhos)
                                    SizedBox(
                                      width: w,
                                      child: _Atalho(emoji: e, titulo: t, texto: x, rota: r),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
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

class _ForcaCard extends StatelessWidget {
  final Forca f;
  final bool fraca;
  const _ForcaCard({required this.f, required this.fraca});

  @override
  Widget build(BuildContext context) {
    final cor = corForca(f.score);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fraca ? cor : kAlnBorder, width: fraca ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(f.emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(f.titulo, style: alnText(15.5, weight: FontWeight.w800)),
              ),
              Text(
                '${f.score}%',
                style: alnText(17, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: f.score / 100,
              minHeight: 6,
              backgroundColor: kAlnBorder,
              valueColor: AlwaysStoppedAnimation(cor),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${f.nivel} · Combate 🚫 ${f.combate}',
            style: alnText(12, weight: FontWeight.w700, color: kAlnTextSec),
          ),
          const SizedBox(height: 6),
          for (final d in f.detalhes)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text('• $d', style: alnText(12.5, color: kAlnTextSec)),
            ),
        ],
      ),
    );
  }
}

class _Inimigos extends StatelessWidget {
  final PainelTriforce p;
  const _Inimigos({required this.p});

  @override
  Widget build(BuildContext context) {
    final atual = p.inimigosAtual;
    Widget linha(String label, String chave, double? valor) {
      final t = p.tendencia[chave];
      final seta = t == null ? '' : (t < 0 ? ' ↓ ${t.abs()}' : (t > 0 ? ' ↑ $t' : ' ='));
      final corSeta = t == null
          ? kAlnTextSec
          : (t < 0 ? const Color(0xFF10B981) : (t > 0 ? const Color(0xFFF87171) : kAlnTextSec));
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(width: 120, child: Text(label, style: alnText(13))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: valor == null ? 0 : valor / 5,
                  minHeight: 8,
                  backgroundColor: kAlnBorder,
                  valueColor: AlwaysStoppedAnimation(
                    valor == null
                        ? kAlnBorder
                        : (valor >= 4
                              ? const Color(0xFFF87171)
                              : (valor >= 3 ? const Color(0xFFE8913A) : const Color(0xFF10B981))),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 70,
              child: Text(
                valor == null ? '—' : '${valor.toStringAsFixed(1)}/5$seta',
                style: alnText(12, weight: FontWeight.w700, color: corSeta),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Os 3 inimigos', emoji: '🚫', cor: Color(0xFFF87171), fontSize: 18),
        const SizedBox(height: 6),
        Text(
          atual == null
              ? 'Responda os 3 inimigos na Revisão Semanal para medir se o sistema está funcionando.'
              : 'Medidos na revisão semanal (1 = baixo · 5 = alto). Seta = mudança desde a semana anterior.',
          style: alnText(12.5, color: kAlnTextSec),
        ),
        const SizedBox(height: 10),
        linha('😰 Ansiedade', 'ansiedade', atual?.ansiedade),
        linha('🔥 Estresse', 'estresse', atual?.estresse),
        linha('🐢 Procrastinação', 'procrastinacao', atual?.procrastinacao),
        if (p.historico.length > 1) ...[
          const SizedBox(height: 6),
          Text(
            'Últimas semanas',
            style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 70,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final s in p.historico)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (v, c) in [
                            (s.ansiedade, const Color(0xFFA78BFA)),
                            (s.estresse, const Color(0xFFF87171)),
                            (s.procrastinacao, const Color(0xFFE8913A)),
                          ])
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 1),
                                height: v == null ? 2 : 60 * (v / 5),
                                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text('🟣 ansiedade · 🔴 estresse · 🟠 procrastinação', style: alnText(11, color: kAlnTextSec)),
        ],
      ],
    );
  }
}

class _EnergiaSecao extends StatelessWidget {
  final PainelTriforce p;
  const _EnergiaSecao({required this.p});

  @override
  Widget build(BuildContext context) {
    final s = p.sugestaoEnergia;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Energia', emoji: '🔋', cor: Color(0xFF10B981), fontSize: 18),
        const SizedBox(height: 8),
        EnergiaCheckin(atual: p.energiaHoje),
        const SizedBox(height: 8),
        if (s == null)
          Text('Registre sua energia para receber a sugestão do dia.', style: alnText(12.5, color: kAlnTextSec))
        else ...[
          Text(s.mensagem, style: alnText(13, weight: FontWeight.w600)),
          for (final t in s.tarefas)
            InkWell(
              onTap: () => context.push('/alinhamento/tarefas/${t.id}'),
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('→ ${t.titulo}', style: alnText(12.5, color: const Color(0xFF93C5FD))),
              ),
            ),
          if (s.tarefas.isEmpty)
            Text(
              'Marque a energia que cada tarefa exige (⚡/🔋/🪫) para receber sugestões.',
              style: alnText(12, color: kAlnTextSec),
            ),
        ],
      ],
    );
  }
}

class _Travadas extends ConsumerWidget {
  final PainelTriforce p;
  const _Travadas({required this.p});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Tarefas travadas', emoji: '🧱', cor: Color(0xFFE8913A), fontSize: 18),
        const SizedBox(height: 6),
        if (p.travadas.isEmpty)
          Text('Nenhuma tarefa adiada 2 vezes ou mais. 👏', style: alnText(12.5, color: kAlnTextSec)),
        for (final t in p.travadas)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Material(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(t.titulo, style: alnText(14, weight: FontWeight.w700)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8913A).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Adiada ${t.adiamentos}×',
                            style: alnText(11, weight: FontWeight.w800, color: const Color(0xFFE8913A)),
                          ),
                        ),
                      ],
                    ),
                    if (t.sugestao != null) ...[
                      const SizedBox(height: 4),
                      Text('💡 ${t.sugestao}', style: alnText(12.5, color: kAlnTextSec)),
                    ],
                    if (t.trava == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Abra e responda: o que está travando?', style: alnText(12, color: kAlnTextSec)),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (t.linkCerebro != null || t.trava == 'capacidade')
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFA78BFA)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => context.push(t.linkCerebro ?? '/cerebro/biblioteca'),
                            icon: const Text('🧠', style: TextStyle(fontSize: 13)),
                            label: Text(
                              'Resolver no Cérebro (25m)',
                              style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFA78BFA)),
                            ),
                          ),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFE8913A).withValues(alpha: 0.2),
                            foregroundColor: const Color(0xFFE8913A),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () async {
                            await context.push('/alinhamento/tarefas/${t.id}');
                            ref.invalidate(triforceProvider);
                          },
                          icon: const Icon(Icons.bolt_rounded, size: 14),
                          label: Text(
                            t.primeiroPasso != null ? '1º Passo: ${t.primeiroPasso}' : 'Passo de 5 min',
                            style: alnText(11.5, weight: FontWeight.w700),
                          ),
                        ),
                      ],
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

class _Atalho extends StatelessWidget {
  final String emoji;
  final String titulo;
  final String texto;
  final String rota;
  const _Atalho({required this.emoji, required this.titulo, required this.texto, required this.rota});

  @override
  Widget build(BuildContext context) => Material(
    color: kAlnSurface,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push(rota),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 6),
            Text(titulo, style: alnText(14, weight: FontWeight.w800)),
            Text(texto, style: alnText(12, color: kAlnTextSec)),
          ],
        ),
      ),
    ),
  );
}

/// Octógono da motivação humana: os 8 impulsos, em radar, com leitura chapéu branco × preto.
class _OctogonoSecao extends ConsumerWidget {
  const _OctogonoSecao();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(octogonoProvider).value;
    if (o == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Octógono da motivação', emoji: '🎯', cor: Color(0xFFA78BFA), fontSize: 18),
        const SizedBox(height: 6),
        Text(o.leitura, style: alnText(12.5, color: kAlnTextSec).copyWith(height: 1.4)),
        const SizedBox(height: 10),
        Center(
          child: SizedBox(
            width: 240,
            height: 240,
            child: CustomPaint(
              painter: _RadarPainter([for (final d in o.drives) d.score], [for (final d in o.drives) d.emoji]),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            'Propósito (chapéu branco) ${o.chapeuBranco}% · Urgência (chapéu preto) ${o.chapeuPreto}%'
            '${o.surpresas30d > 0 ? ' · 🎁 ${o.surpresas30d} bônus surpresa no mês' : ''}',
            textAlign: TextAlign.center,
            style: alnText(12, weight: FontWeight.w700, color: kAlnTextSec),
          ),
        ),
        const SizedBox(height: 10),
        for (final DriveMotivacao d in o.drives)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 28, child: Text(d.emoji, style: const TextStyle(fontSize: 16))),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('${d.n}. ${d.titulo}', style: alnText(13, weight: FontWeight.w700)),
                          ),
                          Text(
                            '${d.score}%',
                            style: alnText(12.5, weight: FontWeight.w800, color: corForca(d.score)),
                          ),
                        ],
                      ),
                      Text(d.dica, style: alnText(11.5, color: kAlnTextSec)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RadarPainter extends CustomPainter {
  final List<int> valores;
  final List<String> rotulos;
  _RadarPainter(this.valores, this.rotulos);

  @override
  void paint(Canvas canvas, Size size) {
    final n = valores.length;
    if (n < 3) return;
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 22;
    Offset ponto(int i, double frac) {
      final a = -math.pi / 2 + 2 * math.pi * i / n;
      return c + Offset(math.cos(a), math.sin(a)) * r * frac;
    }

    final grade = Paint()
      ..color = kAlnBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final f in [0.25, 0.5, 0.75, 1.0]) {
      final p = Path()..moveTo(ponto(0, f).dx, ponto(0, f).dy);
      for (var i = 1; i < n; i++) {
        p.lineTo(ponto(i, f).dx, ponto(i, f).dy);
      }
      canvas.drawPath(p..close(), grade);
    }
    for (var i = 0; i < n; i++) {
      canvas.drawLine(c, ponto(i, 1), grade);
    }
    final area = Path()..moveTo(ponto(0, valores[0] / 100).dx, ponto(0, valores[0] / 100).dy);
    for (var i = 1; i < n; i++) {
      area.lineTo(ponto(i, valores[i] / 100).dx, ponto(i, valores[i] / 100).dy);
    }
    area.close();
    canvas.drawPath(area, Paint()..color = const Color(0xFFA78BFA).withValues(alpha: 0.35));
    canvas.drawPath(
      area,
      Paint()
        ..color = const Color(0xFFA78BFA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var i = 0; i < n; i++) {
      final tp = TextPainter(
        text: TextSpan(text: rotulos[i], style: const TextStyle(fontSize: 15)),
        textDirection: TextDirection.ltr,
      )..layout();
      final p = ponto(i, 1.13);
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter old) => old.valores != valores;
}

/// Check-in de saúde do dia (sono, exercício, descanso, autocuidado) em um painel inferior.
Future<void> abrirCheckinSaude(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: kAlnBackground,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
  builder: (ctx) => Consumer(
    builder: (ctx, ref, _) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: CheckinDiaCard(atual: ref.watch(checkinHojeProvider).value),
      ),
    ),
  ),
);

/// Acordeon / Toggle para compactar seções secundárias e otimizar para smartphones (Design Estratégico).
class _AlnToggleCard extends StatefulWidget {
  final String titulo;
  final String emoji;
  final Color cor;
  final Widget child;
  final bool inicialAberto;
  final String? badge;

  const _AlnToggleCard({
    required this.titulo,
    required this.emoji,
    required this.cor,
    required this.child,
    this.inicialAberto = false,
    this.badge,
  });

  @override
  State<_AlnToggleCard> createState() => _AlnToggleCardState();
}

class _AlnToggleCardState extends State<_AlnToggleCard> {
  late bool _aberto = widget.inicialAberto;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _aberto ? widget.cor.withValues(alpha: 0.4) : kAlnBorder,
          width: _aberto ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _aberto = !_aberto),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Text(widget.emoji, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.titulo,
                      style: alnText(14.5, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                  if (widget.badge != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: widget.cor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: widget.cor.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        widget.badge!,
                        style: alnText(11, weight: FontWeight.w700, color: widget.cor),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Icon(
                    _aberto ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    color: kAlnTextSec,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (_aberto) ...[
            const Divider(height: 1, color: kAlnBorder),
            Padding(
              padding: const EdgeInsets.all(14),
              child: widget.child,
            ),
          ],
        ],
      ),
    );
  }
}

/// Painel dos 3 Recursos Vitais: Tempo, Energia e Dinheiro (TED) no Topo da Dashboard.
class _TedPainelCard extends StatelessWidget {
  final TedResumo? ted;
  final int? energiaHoje;
  const _TedPainelCard({required this.ted, required this.energiaHoje});

  @override
  Widget build(BuildContext context) {
    final tempo = ted?.tempo;
    final energia = ted?.energia;
    final dinheiro = ted?.dinheiro;

    final corTempo = tempo?.status == 'sobrecarga' ? const Color(0xFFF87171) : const Color(0xFF60A5FA);
    final corEnergia = (energiaHoje ?? 0) <= 2 && energiaHoje != null ? const Color(0xFFF87171) : const Color(0xFF10B981);
    final corDinheiro = (dinheiro?.contasAtrasadas ?? 0) > 0 ? const Color(0xFFF87171) : const Color(0xFFF5C542);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kCorTriforce.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('RECURSOS VITAIS (TED)', style: alnText(11.5, weight: FontWeight.w900, color: kCorTriforce, spacing: 1.2)),
              const Spacer(),
              Text('Controle Absoluto 📊', style: alnText(11.5, color: kAlnTextSec)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // ⏳ TEMPO
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: kAlnSurfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: corTempo.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('⏳', style: TextStyle(fontSize: 14)),
                          const SizedBox(width: 4),
                          Text('TEMPO', style: alnText(10.5, weight: FontWeight.w800, color: corTempo)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tempo?.rotulo ?? '—',
                        style: alnText(13, weight: FontWeight.w800, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        tempo?.status == 'sobrecarga' ? '⚠️ Sobrecarga' : 'Carga de hoje',
                        style: alnText(10.5, color: corTempo),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // ⚡ ENERGIA
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: kAlnSurfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: corEnergia.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('⚡', style: TextStyle(fontSize: 14)),
                          const SizedBox(width: 4),
                          Text('ENERGIA', style: alnText(10.5, weight: FontWeight.w800, color: corEnergia)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        energia?.rotulo ?? (energiaHoje != null ? 'Nível $energiaHoje/5' : 'Pendente'),
                        style: alnText(13, weight: FontWeight.w800, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        energiaHoje != null ? 'Bateria de hoje' : 'Toque p/ marcar',
                        style: alnText(10.5, color: corEnergia),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // 💰 DINHEIRO
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: kAlnSurfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: corDinheiro.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('💰', style: TextStyle(fontSize: 14)),
                          const SizedBox(width: 4),
                          Text('DINHEIRO', style: alnText(10.5, weight: FontWeight.w800, color: corDinheiro)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        dinheiro?.score != null ? '${dinheiro!.score}%' : (dinheiro?.alerta ?? 'Em dia'),
                        style: alnText(13, weight: FontWeight.w800, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        dinheiro != null && dinheiro.contasAtrasadas > 0 ? '${dinheiro.contasAtrasadas} pendente(s)' : 'Segurança',
                        style: alnText(10.5, color: corDinheiro),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ação de Choque / Alavancagem para o Ciclo Mais Precário (Regra de Ouro).
class _IntervencaoEmergenciaCard extends StatelessWidget {
  final PainelTriforce p;
  const _IntervencaoEmergenciaCard({required this.p});

  @override
  Widget build(BuildContext context) {
    final sobrecarga = p.ted?.tempo.status == 'sobrecarga';
    final energiaBaixa = p.energiaHoje != null && p.energiaHoje! <= 2;
    final fraca = p.fraca;

    String titulo;
    String descricao;
    List<({String label, VoidCallback onTap, IconData icone})> acoes;
    Color cor;

    if (sobrecarga || fraca == 'foco') {
      cor = const Color(0xFFF87171);
      titulo = '🚨 Gargalo: Foco & Capacidade';
      descricao = sobrecarga
          ? 'Sua carga de tarefas de hoje está maior que sua capacidade diária. Aplique alavancagem para não colapsar.'
          : 'Sua força mais fraca é o Foco. Proteja seu tempo eliminando tarefas não vitais.';
      acoes = [
        (label: 'Ver Lista do Não 🚫', onTap: () => context.push('/alinhamento/lista-nao'), icone: Icons.block_rounded),
        (label: 'Focar no Vital 3 ⭐', onTap: () => context.push('/alinhamento/tarefas'), icone: Icons.star_rounded),
      ];
    } else if (energiaBaixa) {
      cor = const Color(0xFFE8913A);
      titulo = '🪫 Energia Crítica: Modo Recuperação';
      descricao = 'Bateria em nível baixo. Reduza a exigência cognitiva e priorize descanso e passos mini de 5 min.';
      acoes = [
        (label: 'Check-in de Saúde ❤️', onTap: () => abrirCheckinSaude(context), icone: Icons.favorite_rounded),
        (label: 'Yin Yang (Descanso) 🧘', onTap: () => context.push('/alinhamento/yinyang'), icone: Icons.spa_rounded),
      ];
    } else if (fraca == 'alinhamento') {
      cor = const Color(0xFFA78BFA);
      titulo = '🧭 Gargalo: Alinhamento & Coerência';
      descricao = 'Suas tarefas da semana estão distantes do seu ID Pessoal e Valores. Conecte sua visão à rotina.';
      acoes = [
        (label: 'Bússola de Decisão 🧭', onTap: () => context.push('/alinhamento/horizontes'), icone: Icons.explore_rounded),
        (label: 'Revisar ID Pessoal 👤', onTap: () => context.push('/alinhamento/identidade'), icone: Icons.person_rounded),
      ];
    } else {
      cor = const Color(0xFF10B981);
      titulo = '🎯 Gargalo: Motivação & Ação';
      descricao = 'Atrito na execução. Quebre tarefas travadas ou feche lacunas de conhecimento no Segundo Cérebro.';
      acoes = [
        (label: 'Segundo Cérebro 🧠', onTap: () => context.push('/cerebro/biblioteca'), icone: Icons.menu_book_rounded),
        (label: 'Destravar Tarefas 🧱', onTap: () => context.push('/alinhamento/tarefas'), icone: Icons.bolt_rounded),
      ];
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(titulo, style: alnText(13.5, weight: FontWeight.w800, color: cor)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(6)),
                child: Text('Alavancagem', style: alnText(10, weight: FontWeight.w900, color: Colors.black)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(descricao, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final a in acoes)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: cor.withValues(alpha: 0.15),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: a.onTap,
                  icon: Icon(a.icone, size: 14, color: cor),
                  label: Text(a.label, style: alnText(11.5, weight: FontWeight.w700)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Atalhos de Ação Rápida para os Ciclos: Fechamento do Dia (10m) & Revisão Semanal.
class _BotoesCiclosAcao extends StatelessWidget {
  final PainelTriforce p;
  const _BotoesCiclosAcao({required this.p});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: kCorTriforce,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => abrirFechamentoDiaGuiado(context, p),
              icon: Text(fechamentoLiberado() ? '🌙' : '🔒', style: const TextStyle(fontSize: 16)),
              label: Text(
                fechamentoLiberado() ? 'Fechar o Dia' : 'Fecha às ${kFechamentoHoraLiberacao}h',
                style: alnText(12.5, weight: FontWeight.w900, color: Colors.black),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: kAlnBorder),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => context.push('/alinhamento/semanas'),
              icon: const Text('🗓️', style: TextStyle(fontSize: 16)),
              label: Text(
                'Revisão Semanal',
                style: alnText(12.5, weight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> abrirFechamentoDiaGuiado(BuildContext context, PainelTriforce p) =>
    context.push('/alinhamento/fechamento');
