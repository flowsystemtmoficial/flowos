import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'coerencia_widgets.dart';
import 'revisao_screen.dart' show faixaSemana, kNotasAlinhamento;

/// Seção "Revisões semanais" da página do ID: chamada para a revisão, tendência e histórico.
class RevisoesSecao extends StatefulWidget {
  final IdentidadeDetalhe d;
  final VoidCallback onVoltou;
  const RevisoesSecao({super.key, required this.d, required this.onVoltou});

  @override
  State<RevisoesSecao> createState() => _RevisoesSecaoState();
}

class _RevisoesSecaoState extends State<RevisoesSecao> {
  bool _todas = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final atual = d.revisaoAtual;
    final semana = d.semanaRevisao;
    final lista = _todas ? d.revisoes : d.revisoes.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Revisões semanais', emoji: '🗓️', cor: kAlnPrimary),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            color: (atual == null ? kAlnGold : const Color(0xFF10B981)).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: (atual == null ? kAlnGold : const Color(0xFF10B981)).withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Text(atual == null ? '🧭' : '✅', style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      atual == null ? 'Revisão da semana pendente' : 'Revisão da semana feita',
                      style: alnText(14, weight: FontWeight.w800),
                    ),
                    Text(
                      '${faixaSemana(semana, semana.add(const Duration(days: 6)))} · 10 minutos para recalibrar',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: atual == null ? kAlnPrimary : kAlnSurfaceAlt),
                onPressed: () async {
                  await context.push('/alinhamento/ids/${d.identidade.id}/revisao');
                  widget.onVoltou();
                },
                child: Text(atual == null ? 'Fazer revisão' : 'Editar'),
              ),
            ],
          ),
        ),
        if (d.revisoes.length >= 2) ...[
          const SizedBox(height: 16),
          _Tendencia(revisoes: d.revisoes.take(12).toList().reversed.toList()),
        ],
        const SizedBox(height: 12),
        if (d.revisoes.isEmpty)
          Text(
            'Nenhuma revisão ainda. Toda semana, olhe para trás e escolha a batalha vital da próxima.',
            style: alnText(12.5, color: kAlnTextSec),
          ),
        for (final r in lista) _RevisaoCard(revisao: r),
        if (d.revisoes.length > 3)
          TextButton(
            onPressed: () => setState(() => _todas = !_todas),
            child: Text(_todas ? 'Mostrar menos' : 'Ver histórico completo (${d.revisoes.length})'),
          ),
      ],
    );
  }
}

/// Barras da coerência registrada em cada revisão (mais antiga → mais recente).
class _Tendencia extends StatelessWidget {
  final List<RevisaoSemanal> revisoes;
  const _Tendencia({required this.revisoes});

  @override
  Widget build(BuildContext context) {
    final comValor = revisoes.where((r) => r.snapshot?.coerencia != null).toList();
    if (comValor.length < 2) return const SizedBox.shrink();
    final primeiro = comValor.first.snapshot!.coerencia!;
    final ultimo = comValor.last.snapshot!.coerencia!;
    final delta = ultimo - primeiro;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Coerência por semana', style: alnText(13, weight: FontWeight.w700)),
              const Spacer(),
              Text(
                delta == 0 ? 'estável' : '${delta > 0 ? '▲' : '▼'} ${delta.abs()} pts',
                style: alnText(
                  12,
                  weight: FontWeight.w800,
                  color: delta > 0 ? const Color(0xFF10B981) : (delta < 0 ? const Color(0xFFF87171) : kAlnTextSec),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 84,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final r in comValor)
                  Expanded(
                    child: Tooltip(
                      message:
                          '${faixaSemana(r.semana, r.semana.add(const Duration(days: 6)))}: '
                          '${r.snapshot!.coerencia}%',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('${r.snapshot!.coerencia}', style: alnText(9.5, color: kAlnTextSec)),
                            const SizedBox(height: 2),
                            Container(
                              height: 4 + 56 * (r.snapshot!.coerencia! / 100),
                              decoration: BoxDecoration(
                                color: coerenciaColor(r.snapshot!.coerencia!),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RevisaoCard extends StatelessWidget {
  final RevisaoSemanal revisao;
  const _RevisaoCard({required this.revisao});

  @override
  Widget build(BuildContext context) {
    final r = revisao;
    final nota = r.nota == null ? null : kNotasAlinhamento[r.nota];
    final coer = r.snapshot?.coerencia;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: kAlnSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: kAlnBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _detalhe(context),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      faixaSemana(r.semana, r.semana.add(const Duration(days: 6))),
                      style: alnText(13.5, weight: FontWeight.w800),
                    ),
                    const Spacer(),
                    if (nota != null) Text('${nota.$1} ${nota.$2}', style: alnText(12, color: kAlnTextSec)),
                    if (coer != null) ...[
                      const SizedBox(width: 8),
                      AlnPill(label: '$coer%', color: coerenciaColor(coer)),
                    ],
                  ],
                ),
                if ((r.foco ?? '').isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '⚔️ Foco: ${r.foco}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12.5, weight: FontWeight.w600),
                  ),
                ],
                if ((r.vitoria ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '🏅 ${r.vitoria}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(12, color: kAlnTextSec),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _detalhe(BuildContext context) {
    final r = revisao;
    final s = r.snapshot;
    Widget bloco(String titulo, String? texto) => (texto ?? '').isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: alnText(12, weight: FontWeight.w800, color: kAlnPrimary),
                ),
                const SizedBox(height: 4),
                Text(texto!, style: alnText(14).copyWith(height: 1.45)),
              ],
            ),
          );
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text(
          'Semana ${faixaSemana(r.semana, r.semana.add(const Duration(days: 6)))}',
          style: alnText(17, weight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (s != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      '⚔️ ${s.vitaisVencidas} vitais · 📅 ${s.diasComBatalha}/7 dias · 🎯 ${s.metasAtingidas} metas'
                      '${s.coerencia != null ? ' · coerência ${s.coerencia}%' : ''}',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ),
                bloco('Onde agi como quem quero ser', r.vitoria),
                bloco('Onde me desalinhei', r.desalinhamento),
                bloco('Batalha vital da próxima semana', r.foco),
                bloco('Ajuste de equilíbrio', r.ajuste),
                if (r.nota != null)
                  Text(
                    'Alinhamento sentido: ${kNotasAlinhamento[r.nota]!.$1} ${kNotasAlinhamento[r.nota]!.$2}',
                    style: alnText(13, weight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar'))],
      ),
    );
  }
}

/// Lembrete na tela Hoje (sexta a terça) para IDs sem a revisão da semana.
class RevisaoLembrete extends StatelessWidget {
  final List<({String id, String titulo, String? icone})> pendentes;
  final VoidCallback onVoltou;
  const RevisaoLembrete({super.key, required this.pendentes, required this.onVoltou});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: kAlnPrimary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: kAlnPrimary.withValues(alpha: 0.4)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('🗓️ Hora da revisão semanal', style: alnText(14.5, weight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(
          'Olhe para trás, escolha a batalha vital da próxima semana e recalibre sua coerência.',
          style: alnText(12, color: kAlnTextSec),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in pendentes)
              FilledButton.tonal(
                style: FilledButton.styleFrom(backgroundColor: kAlnSurfaceAlt, foregroundColor: Colors.white),
                onPressed: () async {
                  await context.push('/alinhamento/ids/${p.id}/revisao');
                  onVoltou();
                },
                child: Text('${p.icone ?? '🧬'}  Revisar ${p.titulo}', overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ],
    ),
  );
}
