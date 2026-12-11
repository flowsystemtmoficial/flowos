import 'package:flutter/material.dart';

import '../data/identidade.dart';
import 'alinhamento_theme.dart';

const _verde = Color(0xFF10B981);
const _vermelho = Color(0xFFF87171);

Color coerenciaColor(int indice) {
  if (indice >= 80) return _verde;
  if (indice >= 50) return kAlnGold;
  return _vermelho;
}

/// Selo compacto para cards: "82% coerência".
class CoerenciaPill extends StatelessWidget {
  final Coerencia coerencia;
  const CoerenciaPill({super.key, required this.coerencia});

  @override
  Widget build(BuildContext context) => AlnPill(
    label: '${coerencia.indice}% coerência',
    color: coerenciaColor(coerencia.indice),
    icon: Icons.track_changes,
  );
}

/// Painel do Índice de Coerência: anel com o índice, componentes e alertas de desalinhamento.
class CoerenciaPainel extends StatelessWidget {
  final Coerencia coerencia;
  const CoerenciaPainel({super.key, required this.coerencia});

  @override
  Widget build(BuildContext context) {
    final c = coerencia;
    final cor = coerenciaColor(c.indice);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final largo = box.maxWidth >= 760;
          final resumo = _Resumo(coerencia: c, cor: cor);
          final alertas = _Alertas(alertas: c.alertas);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'ÍNDICE DE COERÊNCIA',
                    style: alnText(10.5, weight: FontWeight.w800, color: cor, spacing: 1.2),
                  ),
                  const SizedBox(width: 6),
                  const Tooltip(
                    message:
                        'Direção (20): visões ativas conectadas.\n'
                        'Visões com execução (25): cada visão ativa com meta e batalha vital.\n'
                        'Ritmo semanal (30): 5 batalhas vitais vencidas em 7 dias.\n'
                        'Em dia (15): pendências sem atraso.\n'
                        'Identidade definida (10): traços de caráter e princípios escritos.',
                    child: Icon(Icons.info_outline_rounded, size: 14, color: kAlnTextSec),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (largo)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: resumo),
                    const SizedBox(width: 24),
                    Expanded(flex: 4, child: alertas),
                  ],
                )
              else ...[
                resumo,
                const SizedBox(height: 18),
                alertas,
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Resumo extends StatelessWidget {
  final Coerencia coerencia;
  final Color cor;
  const _Resumo({required this.coerencia, required this.cor});

  @override
  Widget build(BuildContext context) {
    final c = coerencia;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          height: 92,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: c.indice / 100,
                  strokeWidth: 8,
                  backgroundColor: kAlnBorder,
                  valueColor: AlwaysStoppedAnimation(cor),
                  strokeCap: StrokeCap.round,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${c.indice}%',
                    style: alnText(22, weight: FontWeight.w900, color: cor),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.nivel, style: alnText(17, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final comp in c.componentes) _ComponenteBarra(componente: comp),
            ],
          ),
        ),
      ],
    );
  }
}

class _ComponenteBarra extends StatelessWidget {
  final ComponenteCoerencia componente;
  const _ComponenteBarra({required this.componente});

  @override
  Widget build(BuildContext context) {
    final k = componente;
    final frac = k.max == 0 ? 0.0 : k.pontos / k.max;
    final cor = coerenciaColor((frac * 100).round());
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(k.label, style: alnText(12, weight: FontWeight.w600)),
              ),
              Text(
                '${k.pontos}/${k.max}',
                style: alnText(11.5, weight: FontWeight.w800, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 4,
              backgroundColor: kAlnBorder,
              valueColor: AlwaysStoppedAnimation(cor),
            ),
          ),
          const SizedBox(height: 2),
          Text(k.detalhe, style: alnText(10.5, color: kAlnTextSec)),
        ],
      ),
    );
  }
}

class _Alertas extends StatelessWidget {
  final List<AlertaCoerencia> alertas;
  const _Alertas({required this.alertas});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('O que está desalinhado', style: alnText(13, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (alertas.isEmpty)
          Text('✨ Tudo alinhado. Continue vencendo suas batalhas vitais.', style: alnText(12.5, color: _verde))
        else
          for (final a in alertas)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      switch (a.severidade) {
                        SeveridadeAlerta.alta => Icons.error_rounded,
                        SeveridadeAlerta.media => Icons.warning_amber_rounded,
                        SeveridadeAlerta.baixa => Icons.lightbulb_outline_rounded,
                      },
                      size: 15,
                      color: switch (a.severidade) {
                        SeveridadeAlerta.alta => _vermelho,
                        SeveridadeAlerta.media => kAlnGold,
                        SeveridadeAlerta.baixa => kAlnTextSec,
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      a.mensagem,
                      style: alnText(12.5, color: const Color(0xFFD1D5DB)).copyWith(height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
