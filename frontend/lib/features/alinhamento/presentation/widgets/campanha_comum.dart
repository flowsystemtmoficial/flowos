import 'package:flutter/material.dart';

import '../../data/semanas_estrategia.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show corScore;

// Peças das "salas de guerra" de Semanas 🗓 e Meses 📅.

const kCampTeal = Color(0xFF14B8A6);
const kCampVerde = Color(0xFF10B981);
const kCampAmbar = Color(0xFFF5C542);
const kCampVermelho = Color(0xFFF87171);

String numCurto(num v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(1);

BoxDecoration caixaCampanha({Color? borda}) => BoxDecoration(
  color: kAlnSurface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: borda ?? kAlnBorder),
);

/// Moldura do herói, tingida pela cor do score.
BoxDecoration heroiCampanha(Color cor) => BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [cor.withValues(alpha: 0.20), const Color(0xFF131A22), kAlnSurface],
  ),
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: cor.withValues(alpha: 0.55), width: 1.2),
  boxShadow: [BoxShadow(color: cor.withValues(alpha: 0.14), blurRadius: 28, spreadRadius: 1)],
);

Widget tituloCampanha(String t, {Color cor = kAlnTextSec}) =>
    Text(t, style: alnText(12.5, weight: FontWeight.w800, color: cor, spacing: 0.6));

Widget chipCampanha(String t, Color cor) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  decoration: BoxDecoration(
    color: cor.withValues(alpha: 0.12),
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: cor.withValues(alpha: 0.4)),
  ),
  child: Text(t, style: alnText(11.5, weight: FontWeight.w800)),
);

/// ▲▼ contra o período anterior.
Widget deltaCampanha(String rotulo, num? v, {String suf = ''}) {
  if (v == null) return const SizedBox.shrink();
  final igual = v.abs() < 0.05;
  final cor = igual ? kAlnTextSec : (v > 0 ? kCampVerde : kCampVermelho);
  final seta = igual ? '=' : (v > 0 ? '▲' : '▼');
  return Text(
    '$rotulo $seta ${igual ? '' : '${numCurto(v.abs())}$suf'}'.trim(),
    style: alnText(11.5, weight: FontWeight.w800, color: cor),
  );
}

/// Barra de uma frente no herói (nota 0–100).
Widget barraCampanha(String rotulo, int? nota, String valor) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Column(
    children: [
      Row(
        children: [
          Expanded(child: Text(rotulo, style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600))),
          Text(valor, style: alnText(11.5, weight: FontWeight.w800)),
        ],
      ),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: (nota ?? 0) / 100,
          minHeight: 6,
          backgroundColor: Colors.white.withValues(alpha: 0.07),
          valueColor: AlwaysStoppedAnimation(corScore(nota)),
        ),
      ),
    ],
  ),
);

Color corTerritorio(Territorio t) => switch (t) {
  Territorio.conquistado => kCampVerde,
  Territorio.disputa => kCampAmbar,
  Territorio.perdido => kCampVermelho,
  Territorio.nevoa => const Color(0xFF3A3A48),
};

/// Um território do mapa (semana ou mês); o atual brilha.
class TerritorioCelula extends StatelessWidget {
  final String rotulo;
  final String dica;
  final Territorio territorio;
  final bool atual;
  final VoidCallback? onTap;
  const TerritorioCelula({
    super.key,
    required this.rotulo,
    required this.dica,
    required this.territorio,
    this.atual = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cor = corTerritorio(territorio);
    final nevoa = territorio == Territorio.nevoa;
    return Tooltip(
      message: dica,
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: Container(
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cor.withValues(alpha: nevoa ? 0.25 : 0.3),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: atual ? Colors.white : cor, width: atual ? 2 : 1),
            boxShadow: atual ? [BoxShadow(color: kCampTeal.withValues(alpha: 0.6), blurRadius: 10)] : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              rotulo,
              style: alnText(11, weight: FontWeight.w900, color: nevoa ? kAlnTextSec : Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

/// Célula do Raio-X (semáforo).
Widget celulaRaioX(int? nota, String dica) => Tooltip(
  message: dica,
  child: Container(
    height: 14,
    decoration: BoxDecoration(
      color: nota == null ? Colors.white.withValues(alpha: 0.05) : corScore(nota).withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(4),
    ),
  ),
);

/// Linha rótulo + células de largura igual (território e Raio-X).
Widget linhaCampanha(String rotulo, List<Widget> celulas, {double largura = 92}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 1.5),
  child: Row(
    children: [
      SizedBox(
        width: largura,
        child: Text(rotulo, style: alnText(11, color: kAlnTextSec), maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      for (final c in celulas) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5), child: c)),
    ],
  ),
);

/// Próximos movimentos, o primeiro em destaque.
class OrdensCard extends StatelessWidget {
  final String titulo;
  final List<Ordem> ordens;
  final void Function(String rota) onRota;
  const OrdensCard({super.key, required this.titulo, required this.ordens, required this.onRota});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(14),
    decoration: caixaCampanha(borda: kAlnGold.withValues(alpha: 0.4)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tituloCampanha(titulo, cor: kAlnGold),
        const SizedBox(height: 6),
        if (ordens.isEmpty) Text('✅ Frente segura. Nada pendente: execute.', style: alnText(13.5)),
        for (final (i, o) in ordens.indexed)
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => onRota(o.rota),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: kAlnGold.withValues(alpha: i == 0 ? 0.9 : 0.14),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: alnText(12.5, weight: FontWeight.w900, color: i == 0 ? Colors.black : kAlnGold),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${o.emoji} ${o.titulo}', style: alnText(13.5, weight: FontWeight.w800)),
                        Text(o.detalhe, style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: kAlnTextSec, size: 20),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
