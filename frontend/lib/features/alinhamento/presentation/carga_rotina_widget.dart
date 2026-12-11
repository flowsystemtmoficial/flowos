import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

const _vermelho = Color(0xFFF87171);
const _verde = Color(0xFF10B981);

/// Carga da rotina: tempo ideal planejado por dia da semana x capacidade disponível.
class CargaRotinaPainel extends ConsumerWidget {
  final CargaRotina carga;
  const CargaRotinaPainel({super.key, required this.carga});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = carga;
    final capDia = c.capacidadeDiaMin;
    final flexDia = c.flexSemanalMin / 7;
    final maior = [...c.porDia.map((d) => d.total + flexDia), (capDia ?? 0).toDouble()].reduce((a, b) => a > b ? a : b);
    final hoje = (DateTime.now().weekday + 6) % 7;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Carga da rotina', style: alnText(15, weight: FontWeight.w800)),
                    Text(
                      [
                        'Planejado ${duracaoMin(c.totalSemanalMin)}/semana',
                        if (c.flexSemanalMin > 0) 'inclui ${duracaoMin(c.flexSemanalMin)} flexíveis',
                        if (capDia != null) 'disponível ${duracaoMin(capDia * 7)}',
                      ].join(' · '),
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              if (c.usoPct != null)
                Text(
                  '${c.usoPct}%',
                  style: alnText(20, weight: FontWeight.w900, color: c.usoPct! > 100 ? _vermelho : _verde),
                ),
              IconButton(
                tooltip: 'Tempo disponível por bloco',
                icon: const Icon(Icons.tune_rounded, color: kAlnTextSec),
                onPressed: () => _editarCapacidade(context, ref),
              ),
            ],
          ),
          if (capDia == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InkWell(
                onTap: () => _editarCapacidade(context, ref),
                child: Text(
                  '→ Defina quanto tempo você tem por dia em cada bloco (manhã, tarde, noite) para o app avisar '
                  'quando a rotina passar do limite.',
                  style: alnText(12, color: kAlnGold),
                ),
              ),
            ),
          const SizedBox(height: 14),
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final d in c.porDia)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _Barra(
                        dia: kDiasSemanaLetra[d.dow],
                        hoje: d.dow == hoje,
                        carga: d.total + flexDia,
                        capacidade: capDia?.toDouble(),
                        maior: maior <= 0 ? 1 : maior,
                        tooltip:
                            '${kDiasSemanaCurto[d.dow]}: ${duracaoMin((d.total + flexDia).round())} planejados'
                            '${d.totalMini < d.total ? ' · ${duracaoMin((d.totalMini + flexDia).round())} só com versões mini' : ''}'
                            '${capDia != null ? ' · disponível ${duracaoMin(capDia)}' : ''}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (c.capacidade != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (final b in const [BlocoTempo.manha, BlocoTempo.tarde, BlocoTempo.noite])
                  Text(
                    '${b.emoji} ${b.label}: ${duracaoMin(c.capacidade![b.api] ?? 0)}/dia',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
              ],
            ),
          ],
          if (c.alertas.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final a in c.alertas)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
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
        ],
      ),
    );
  }

  Future<void> _editarCapacidade(BuildContext context, WidgetRef ref) async {
    final cap = carga.capacidade ?? const {};
    final ctrls = {
      for (final b in const [BlocoTempo.manha, BlocoTempo.tarde, BlocoTempo.noite])
        b: TextEditingController(text: (cap[b.api] ?? 0) == 0 ? '' : '${cap[b.api]}'),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Tempo disponível por dia', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quantos minutos você realmente tem para hábitos em cada bloco do dia?',
                style: alnText(12.5, color: kAlnTextSec),
              ),
              const SizedBox(height: 14),
              for (final e in ctrls.entries) ...[
                TextField(
                  controller: e.value,
                  keyboardType: TextInputType.number,
                  style: alnText(14),
                  decoration: alnInputDecoration(label: '${e.key.emoji} ${e.key.label} (min)', hint: '60'),
                ),
                const SizedBox(height: 10),
              ],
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
    int v(BlocoTempo b) => int.tryParse(ctrls[b]!.text.trim()) ?? 0;
    try {
      await ref
          .read(alinhamentoRepositoryProvider)
          .salvarCapacidade(manha: v(BlocoTempo.manha), tarde: v(BlocoTempo.tarde), noite: v(BlocoTempo.noite));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(habitosProvider);
  }
}

class _Barra extends StatelessWidget {
  final String dia;
  final bool hoje;
  final double carga;
  final double? capacidade;
  final double maior;
  final String tooltip;
  const _Barra({
    required this.dia,
    required this.hoje,
    required this.carga,
    required this.capacidade,
    required this.maior,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    const alturaMax = 84.0;
    final excesso = capacidade != null && carga > capacidade!;
    final cor = excesso ? _vermelho : kAlnPrimary;
    return Tooltip(
      message: tooltip,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            duracaoMin(carga.round()),
            style: alnText(9, weight: FontWeight.w700, color: excesso ? _vermelho : kAlnTextSec),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: alturaMax,
            child: Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: alturaMax * (carga / maior).clamp(0.02, 1.0),
                  decoration: BoxDecoration(color: cor.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(6)),
                ),
                if (capacidade != null)
                  Positioned(
                    bottom: alturaMax * (capacidade! / maior).clamp(0.0, 1.0) - 1,
                    left: -2,
                    right: -2,
                    child: Container(height: 2, color: _verde),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            dia,
            style: alnText(11, weight: FontWeight.w800, color: hoje ? kAlnGold : kAlnTextSec),
          ),
        ],
      ),
    );
  }
}
