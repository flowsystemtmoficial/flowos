import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../data/funil_vendas.dart';
import '../data/placar_dia.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'funil_vendas_screen.dart';

const kPlacarDiaRota = '/alinhamento/operacao/empresa/placar';
const _verde = Color(0xFF10B981);
const _semana = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

class PlacarDiaScreen extends ConsumerStatefulWidget {
  const PlacarDiaScreen({super.key});

  @override
  ConsumerState<PlacarDiaScreen> createState() => _PlacarDiaScreenState();
}

class _PlacarDiaScreenState extends ConsumerState<PlacarDiaScreen> {
  bool _salvando = false;

  Future<void> _marcar(int delta, int meta) async {
    if (_salvando) return;
    setState(() => _salvando = true);
    final msg = ScaffoldMessenger.of(context);
    try {
      await marcarAbordagem(ref.read(convexClientProvider),
          dia: chaveDoDia(DateTime.now()), delta: delta, meta: meta);
      ref.invalidate(placarProvider);
      await ref.read(placarProvider.future);
    } catch (e) {
      msg.showSnackBar(SnackBar(
          backgroundColor: Colors.redAccent,
          content: Text('Não salvou: ${'$e'.replaceFirst('Exception: ', '')}')));
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final placar = ref.watch(placarProvider);
    final funis = ref.watch(funisProvider);
    final dias = placar.valueOrNull;

    final Widget corpo;
    if (dias != null && !funis.isLoading) {
      corpo = _conteudo(dias, metaDoDia(funis.valueOrNull ?? const []));
    } else if (placar.hasError) {
      corpo = Center(
        child: TextButton(
            onPressed: () => ref.invalidate(placarProvider), child: const Text('Não carregou. Tentar de novo')),
      );
    } else {
      corpo = const Center(child: CircularProgressIndicator(color: kAlnPrimary));
    }
    return AlnScaffold(navIndex: AlnBottomNav.operacao, body: corpo);
  }

  Widget _conteudo(Map<String, DiaPlacar> dias, ({int meta, bool doFunil}) alvo) {
    final hoje = DateTime.now();
    final total = dias[chaveDoDia(hoje)]?.total ?? 0;
    final meta = alvo.meta;
    final bateu = total >= meta;
    final seguidos = sequencia({...dias, chaveDoDia(hoje): DiaPlacar(chaveDoDia(hoje), total, meta)}, hoje);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Placar do Dia', style: alnText(20, weight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text('Donos de negócio que receberam uma mensagem ou follow-up seu hoje.',
            style: alnText(12, color: kAlnTextSec)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            Text('$total de $meta', style: alnText(44, weight: FontWeight.w900, color: bateu ? _verde : Colors.white)),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: meta > 0 ? (total / meta).clamp(0.0, 1.0) : 0,
              minHeight: 10,
              color: bateu ? _verde : kAlnPrimary,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 8),
            Text(bateu ? 'Meta de hoje batida.' : 'Faltam ${meta - total} para a meta de hoje.',
                style: alnText(13, color: kAlnTextSec)),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              FilledButton.icon(
                onPressed: _salvando ? null : () => _marcar(1, meta),
                icon: const Icon(Icons.add_rounded),
                label: const Text('1 dono'),
              ),
              OutlinedButton(onPressed: _salvando ? null : () => _marcar(5, meta), child: const Text('+5')),
              TextButton(
                  onPressed: _salvando || total == 0 ? null : () => _marcar(-1, meta),
                  child: const Text('Desfazer 1')),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Text('Sequência: $seguidos ${seguidos == 1 ? 'dia' : 'dias'} com a meta batida',
            style: alnText(14, weight: FontWeight.w800)),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 6; i >= 0; i--)
            Expanded(child: _dia(DateTime(hoje.year, hoje.month, hoje.day - i), dias)),
        ]),
        const SizedBox(height: 20),
        Text(
          alvo.doFunil
              ? 'Meta calculada pelos funis de prospecção rodando, em $kDiasUteisMes dias úteis.'
              : 'Meta padrão (300 por mês). Coloque um funil de prospecção como "Rodando" para calcular a sua.',
          style: alnText(12, color: kAlnTextSec),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go(kFunilEmpresaRota),
            icon: const Icon(Icons.filter_alt_rounded, size: 18),
            label: const Text('Abrir Funil de Vendas'),
          ),
        ),
      ],
    );
  }

  Widget _dia(DateTime d, Map<String, DiaPlacar> dias) {
    final r = dias[chaveDoDia(d)];
    final cor = (r?.bateu ?? false) ? _verde : Colors.white;
    return Column(children: [
      Text(_semana[d.weekday - 1], style: alnText(11, color: kAlnTextSec)),
      const SizedBox(height: 4),
      Text('${r?.total ?? 0}', style: alnText(15, weight: FontWeight.w800, color: cor)),
    ]);
  }
}
