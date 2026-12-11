import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/vida.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;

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
            error: (e, _) => Center(
              child: Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
            ),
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
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: (kCoresNivel[p.nivelAtual] ?? kAlnPrimary).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: (kCoresNivel[p.nivelAtual] ?? kAlnPrimary).withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(p.mensagem, style: alnText(13.5, weight: FontWeight.w700)),
                        ),
                        for (final a in p.alertas)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              a,
                              style: alnText(12.5, weight: FontWeight.w600, color: const Color(0xFFE8913A)),
                            ),
                          ),
                        const SizedBox(height: 18),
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

/// A pirâmide: 5 faixas (base = 1), cada uma colorida pela nota do nível.
class _Triangulo extends StatelessWidget {
  final Piramide p;
  const _Triangulo({required this.p});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth.clamp(0, 520).toDouble();
        return Center(
          child: SizedBox(
            width: w,
            child: Column(
              children: [
                for (final n in p.niveis.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Container(
                      width: w * (0.36 + 0.16 * (n.nivel - 1)),
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: (kCoresNivel[n.nivel] ?? kAlnPrimary).withValues(
                          alpha: n.score == null ? 0.18 : 0.25 + 0.65 * (n.score! / 100),
                        ),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: n.nivel == p.nivelAtual ? Colors.white : (kCoresNivel[n.nivel] ?? kAlnPrimary),
                          width: n.nivel == p.nivelAtual ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        '${n.emoji} ${n.nivel}. ${n.titulo} · ${n.score == null ? '—' : '${n.score}%'}',
                        overflow: TextOverflow.ellipsis,
                        style: alnText(12.5, weight: FontWeight.w800),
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

class _NivelCard extends StatelessWidget {
  final NivelPiramide n;
  final bool atual;
  const _NivelCard({required this.n, required this.atual});

  @override
  Widget build(BuildContext context) {
    final cor = kCoresNivel[n.nivel] ?? kAlnPrimary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: atual ? cor : kAlnBorder, width: atual ? 1.6 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(6)),
                child: Text('${n.nivel}', style: alnText(12, weight: FontWeight.w900)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${n.emoji} ${n.titulo}', style: alnText(15, weight: FontWeight.w800)),
              ),
              if (atual) const AlnPill(label: 'Foco agora', color: Colors.white),
              const SizedBox(width: 6),
              Text(
                n.score == null ? '—' : '${n.score}%',
                style: alnText(16, weight: FontWeight.w900, color: corScore(n.score)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('${n.foco} · ${n.status}', style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 6),
          for (final d in n.detalhes)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(d, style: alnText(12.5)),
            ),
          if (n.pilares.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final pl in n.pilares)
                  ActionChip(
                    label: Text('${pl.icone ?? '🏛️'} ${pl.titulo} · ${pl.equilibrio}%${pl.definido ? '' : ' (auto)'}'),
                    labelStyle: alnText(11.5, weight: FontWeight.w600),
                    backgroundColor: kAlnSurfaceAlt,
                    onPressed: () => context.push('/alinhamento/pilares/${pl.id}'),
                  ),
              ],
            ),
          ],
        ],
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
