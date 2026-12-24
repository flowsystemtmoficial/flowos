import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/vida.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const kCoresNivel = {
  1: Color(0xFF2F80ED),
  2: Color(0xFF14B8A6),
  3: Color(0xFFF2994A),
  4: Color(0xFF7C3AED),
  5: Color(0xFFC026D3),
};

Color corScore(int? s) {
  if (s == null) return kAlnTextSec;
  if (s >= 80) return const Color(0xFF10B981);
  if (s >= 60) return const Color(0xFFF5C542);
  if (s >= 40) return const Color(0xFFE8913A);
  return const Color(0xFFF87171);
}

String brl(double v) {
  final partes = v.toStringAsFixed(2).split('.');
  final inteiro = partes[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => '.');
  return 'R\$ $inteiro,${partes[1]}';
}

void invalidarVida(WidgetRef ref) {
  ref.invalidate(piramideProvider);
  ref.invalidate(checkinHojeProvider);
  ref.invalidate(horizontesProvider);
  ref.invalidate(octogonoProvider);
  ref.invalidate(triforceProvider);
  ref.invalidate(plannerFinanceiroProvider);
}

/// Os 5 Pilares da Vida Produtiva: base primeiro (Sobrevivência → Alta Performance).
class PiramideScreen extends ConsumerWidget {
  const PiramideScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Pirâmide da Vida Produtiva', style: alnText(17, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(piramideProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(piramideProvider)),
            data: (p) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => invalidarVida(ref),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 48),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Execute de 2 a 10x mais sem estresse ou ansiedade — firmando a base antes do topo.',
                          style: alnText(13, color: kAlnTextSec),
                        ),
                        const SizedBox(height: 16),
                        _Triangulo(p: p),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                (kCoresNivel[p.nivelAtual] ?? kAlnPrimary).withValues(alpha: 0.22),
                                (kCoresNivel[p.nivelAtual] ?? kAlnPrimary).withValues(alpha: 0.06),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: (kCoresNivel[p.nivelAtual] ?? kAlnPrimary).withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('🎯', style: TextStyle(fontSize: 20)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  p.mensagem,
                                  style: alnText(13.5, weight: FontWeight.w700).copyWith(height: 1.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final a in p.alertas)
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8913A).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE8913A).withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFFE8913A)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    a,
                                    style: alnText(12.5, weight: FontWeight.w600, color: const Color(0xFFE8913A)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 18),
                        Text('DETALHES POR NÍVEL', style: alnText(11, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1)),
                        const SizedBox(height: 10),
                        for (final n in p.niveis.reversed) ...[
                          _NivelCard(n: n, atual: n.nivel == p.nivelAtual),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 14),
                        const AlnSecaoTitulo(titulo: 'Segurança', emoji: '🏠', cor: Color(0xFF14B8A6), fontSize: 18),
                        const SizedBox(height: 10),
                        FinancasCard(f: p.financas),
                        const SizedBox(height: 12),
                        CheckinDiaCard(atual: p.checkinHoje, saude: p.saude),
                        const SizedBox(height: 18),
                        const AlnSecaoTitulo(
                          titulo: 'Tempo de Qualidade',
                          emoji: '⏰',
                          cor: Color(0xFFF2994A),
                          fontSize: 18,
                        ),
                        const SizedBox(height: 8),
                        Material(
                          color: kAlnSurface,
                          borderRadius: BorderRadius.circular(14),
                          child: ListTile(
                            onTap: () async {
                              await context.push('/alinhamento/pessoas');
                              invalidarVida(ref);
                            },
                            leading: const Text('👥', style: TextStyle(fontSize: 22)),
                            title: Text('Pessoas importantes', style: alnText(14.5, weight: FontWeight.w700)),
                            subtitle: Text(
                              p.pessoasTotal == 0
                                  ? 'Cadastre quem importa e a frequência de contato desejada.'
                                  : '${p.pessoasEmDia}/${p.pessoasTotal} em dia · ${p.minutosPessoasSemana} min juntos nesta semana',
                              style: alnText(12, color: kAlnTextSec),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded, color: kAlnTextSec),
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

/// A pirâmide: tronco de 5 faixas (base = nível 1). A intensidade da cor
/// reflete a nota do nível; o nível atual ganha brilho e contorno.
class _Triangulo extends StatelessWidget {
  final Piramide p;
  const _Triangulo({required this.p});

  static const double _altura = 52;
  static const double _gap = 5;

  @override
  Widget build(BuildContext context) {
    final niveis = p.niveis.reversed.toList(); // topo (5) → base (1)
    return LayoutBuilder(
      builder: (context, c) {
        final total = c.maxWidth.clamp(0, 600).toDouble();
        final legenda = (total * 0.36).clamp(120.0, 190.0);
        final largura = total - legenda - 12;
        return Center(
          child: SizedBox(
            width: total,
            child: Column(
              children: [
                for (var i = 0; i < niveis.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: _gap),
                    child: SizedBox(
                      height: _altura,
                      child: Row(
                        children: [
                          SizedBox(
                            width: largura,
                            child: _Faixa(
                              n: niveis[i],
                              atual: niveis[i].nivel == p.nivelAtual,
                              topo: 0.12 + 0.88 * i / niveis.length,
                              base: 0.12 + 0.88 * (i + 1) / niveis.length,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: _Legenda(n: niveis[i], atual: niveis[i].nivel == p.nivelAtual)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Faixa extends StatelessWidget {
  final NivelPiramide n;
  final bool atual;
  final double topo, base;
  const _Faixa({required this.n, required this.atual, required this.topo, required this.base});

  @override
  Widget build(BuildContext context) {
    final cor = kCoresNivel[n.nivel] ?? kAlnPrimary;
    return CustomPaint(
      painter: _FaixaPainter(cor: cor, score: n.score, atual: atual, topo: topo, base: base),
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 6 + 40 * (1 - base)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(n.emoji, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 5),
                Text(
                  n.score == null ? '—' : '${n.score}%',
                  style: alnText(15, weight: FontWeight.w900),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FaixaPainter extends CustomPainter {
  final Color cor;
  final int? score;
  final bool atual;
  final double topo, base;
  const _FaixaPainter({
    required this.cor,
    required this.score,
    required this.atual,
    required this.topo,
    required this.base,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final ht = size.width * topo / 2;
    final hb = size.width * base / 2;
    final path = Path()
      ..moveTo(cx - ht, 0)
      ..lineTo(cx + ht, 0)
      ..lineTo(cx + hb, size.height)
      ..lineTo(cx - hb, size.height)
      ..close();
    final forca = score == null ? 0.0 : (score!.clamp(0, 100) / 100);
    final rect = Offset.zero & size;

    if (atual) {
      canvas.drawPath(
        path,
        Paint()
          ..color = cor.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(cor, Colors.white, 0.12)!.withValues(alpha: 0.30 + 0.55 * forca),
            cor.withValues(alpha: 0.22 + 0.6 * forca),
          ],
        ).createShader(rect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = atual ? 2 : 1
        ..strokeJoin = StrokeJoin.round
        ..color = atual ? Colors.white : cor.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_FaixaPainter o) =>
      o.cor != cor || o.score != score || o.atual != atual || o.topo != topo || o.base != base;
}

class _Legenda extends StatelessWidget {
  final NivelPiramide n;
  final bool atual;
  const _Legenda({required this.n, required this.atual});

  @override
  Widget build(BuildContext context) {
    final cor = kCoresNivel[n.nivel] ?? kAlnPrimary;
    return Row(
      children: [
        Container(width: 14, height: 1.5, color: cor.withValues(alpha: 0.7)),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NÍVEL ${n.nivel}',
                style: alnText(9.5, weight: FontWeight.w800, color: cor, spacing: 0.8),
              ),
              Text(
                n.titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: alnText(13, weight: atual ? FontWeight.w900 : FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NivelCard extends StatelessWidget {
  final NivelPiramide n;
  final bool atual;
  const _NivelCard({required this.n, required this.atual});

  @override
  Widget build(BuildContext context) {
    final cor = kCoresNivel[n.nivel] ?? kAlnPrimary;
    final cs = corScore(n.score);
    return Container(
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: atual ? cor : kAlnBorder, width: atual ? 1.6 : 1),
        boxShadow: atual ? [BoxShadow(color: cor.withValues(alpha: 0.25), blurRadius: 18)] : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: cor),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: cor.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(n.emoji, style: const TextStyle(fontSize: 18)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'NÍVEL ${n.nivel}',
                                style: alnText(9.5, weight: FontWeight.w800, color: cor, spacing: 0.8),
                              ),
                              Text(n.titulo, style: alnText(15.5, weight: FontWeight.w800)),
                            ],
                          ),
                        ),
                        if (atual) ...[
                          const AlnPill(label: 'Foco agora', color: Colors.white),
                          const SizedBox(width: 10),
                        ],
                        Text(
                          n.score == null ? '—' : '${n.score}%',
                          style: alnText(22, weight: FontWeight.w900, color: cs),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (n.score ?? 0).clamp(0, 100) / 100,
                        minHeight: 6,
                        backgroundColor: kAlnSurfaceAlt,
                        valueColor: AlwaysStoppedAnimation(cs),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('${n.foco} · ${n.status}', style: alnText(12, color: kAlnTextSec)),
                    if (n.detalhes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      for (final d in n.detalhes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(d, style: alnText(12.5)),
                        ),
                    ],
                    if (n.pilares.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final pl in n.pilares)
                            ActionChip(
                              label: Text(
                                '${pl.icone ?? '🏛️'} ${pl.titulo} · ${pl.equilibrio}%${pl.definido ? '' : ' (auto)'}',
                              ),
                              labelStyle: alnText(11.5, weight: FontWeight.w600),
                              backgroundColor: kAlnSurfaceAlt,
                              side: BorderSide(color: cor.withValues(alpha: 0.5)),
                              onPressed: () => context.push('/alinhamento/pilares/${pl.id}'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Segurança financeira: dados do app Financeiro + renda e reserva informadas aqui.
class FinancasCard extends ConsumerWidget {
  final Financas f;
  const FinancasCard({super.key, required this.f});

  Future<void> _editar(BuildContext context, WidgetRef ref) async {
    String fmt(double? v) => v == null ? '' : v.toStringAsFixed(2).replaceAll('.', ',');
    double? ler(String s) => double.tryParse(s.trim().replaceAll('.', '').replaceAll(',', '.'));
    final renda = TextEditingController(text: fmt(f.rendaMensal));
    final reserva = TextEditingController(text: fmt(f.reservaAtual));
    final meses = TextEditingController(text: '${f.reservaMetaMeses}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('💰 Segurança financeira', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: renda,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Renda mensal (R\$)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reserva,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Reserva de emergência atual (R\$)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: meses,
                keyboardType: TextInputType.number,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Meta da reserva (meses de custo)'),
              ),
              const SizedBox(height: 8),
              Text(
                'Os gastos mensais vêm do app Financeiro (suas saídas cadastradas).',
                style: alnText(12, color: kAlnTextSec),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(alinhamentoRepositoryProvider)
          .salvarFinancas(
            rendaMensal: ler(renda.text),
            reservaAtual: ler(reserva.text),
            reservaMetaMeses: int.tryParse(meses.text.trim()),
          );
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    invalidarVida(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kpis = [
      ('Renda mensal', f.rendaMensal == null ? '—' : brl(f.rendaMensal!)),
      ('Gastos mensais', f.compromissoMensal == null ? '—' : brl(f.compromissoMensal!)),
      ('Comprometimento', f.comprometimentoPct == null ? '—' : '${f.comprometimentoPct}%'),
      ('Reserva', f.reservaAtual == null ? '—' : brl(f.reservaAtual!)),
      ('Cobre', f.mesesReserva == null ? '—' : '${f.mesesReserva} de ${f.reservaMetaMeses} meses'),
      ('Atrasadas', '${f.atrasadas}'),
    ];
    return Material(
      color: kAlnSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _editar(context, ref),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('💰 Finanças', style: alnText(14.5, weight: FontWeight.w800)),
                  ),
                  Text(
                    f.score == null ? 'sem dados' : '${f.score}%',
                    style: alnText(14, weight: FontWeight.w900, color: corScore(f.score)),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_rounded, size: 14, color: kAlnTextSec),
                ],
              ),
              Text(
                f.integrado ? 'Integrado ao app Financeiro' : 'App Financeiro sem dados ainda',
                style: alnText(11.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 18,
                runSpacing: 10,
                children: [
                  for (final (l, v) in kpis)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v, style: alnText(14, weight: FontWeight.w800)),
                        Text(l, style: alnText(11, color: kAlnTextSec)),
                      ],
                    ),
                ],
              ),
              for (final a in f.alertas)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(a, style: alnText(12, color: const Color(0xFFE8913A))),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Check-in do dia: sono, exercício, descanso e autocuidado (saúde + tempo de qualidade).
class CheckinDiaCard extends ConsumerWidget {
  final CheckinDia? atual;
  final Saude? saude;
  const CheckinDiaCard({super.key, required this.atual, this.saude});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('❤️ Check-in de hoje', style: alnText(14.5, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Sono: ${atual?.sonoHoras ?? '—'}h · Exercício: ${atual?.exercicioMin ?? '—'} min',
          style: alnText(12.5, color: kAlnTextSec)),
        if (saude?.score != null)
          Text('Saúde: ${saude!.score}%', style: alnText(12.5, color: corScore(saude!.score))),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () => abrirAssistente(context, fluxo: 'checkin_dia'),
          icon: const Icon(Icons.smart_toy_rounded, size: 18),
          label: const Text('Fazer check-in com o TRI'),
        ),
      ],
    ),
  );
}
