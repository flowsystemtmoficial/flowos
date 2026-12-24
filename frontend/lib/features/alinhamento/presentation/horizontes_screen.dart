import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/vida.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show corScore;
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Os 8 Horizontes: do propósito (para a vida toda) à ação de hoje.
/// Cada horizonte dá sentido ao de baixo; cada ação concretiza o de cima.
class HorizontesScreen extends ConsumerWidget {
  const HorizontesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text('Os 8 Horizontes', style: alnText(18, weight: FontWeight.w800)),
      ),
      body: ref
          .watch(horizontesProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(horizontesProvider)),
            data: (h) => RefreshIndicator(
              color: kAlnPrimary,
              onRefresh: () async => ref.invalidate(horizontesProvider),
              child: ListView(
                padding: const EdgeInsets.only(bottom: 48),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('Alinhamento vertical', style: alnText(15, weight: FontWeight.w800)),
                            ),
                            Text(
                              '${h.alinhamentoVertical}%',
                              style: alnText(22, weight: FontWeight.w900, color: corScore(h.alinhamentoVertical)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(h.mensagem, style: alnText(13, color: kAlnTextSec)),
                        const SizedBox(height: 18),
                        for (var i = 0; i < h.lista.length; i++) ...[
                          _HorizonteCard(x: h.lista[i]),
                          if (i < h.lista.length - 1)
                            const Padding(
                              padding: EdgeInsets.only(left: 26),
                              child: SizedBox(
                                height: 18,
                                child: VerticalDivider(color: kAlnBorder, thickness: 2, width: 2),
                              ),
                            ),
                        ],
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

class _HorizonteCard extends ConsumerWidget {
  final Horizonte x;
  const _HorizonteCard({required this.x});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cor = x.total == 0 ? kAlnTextSec : corScore(x.saude);
    return Material(
      color: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cor.withValues(alpha: 0.45)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          await context.push(x.rota);
          ref.invalidate(horizontesProvider);
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: cor.withValues(alpha: 0.25)),
                child: Text('${x.n}', style: alnText(13, weight: FontWeight.w900)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('${x.emoji} ${x.titulo}', style: alnText(15, weight: FontWeight.w800)),
                        ),
                        Text(
                          '${x.status} ${x.total == 0 ? '' : '${x.saude}%'}',
                          style: alnText(12.5, weight: FontWeight.w800, color: cor),
                        ),
                      ],
                    ),
                    Text('${x.prazo} · ${x.pergunta}', style: alnText(12, color: kAlnTextSec)),
                    const SizedBox(height: 6),
                    if (x.itens.isEmpty)
                      Text('Ainda vazio — toque para definir.', style: alnText(12.5, color: const Color(0xFFE8913A)))
                    else
                      for (final i in x.itens)
                        Text(i, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(12.5)),
                    const SizedBox(height: 4),
                    Text(
                      x.conexao,
                      style: alnText(11.5, weight: FontWeight.w600, color: kAlnTextSec),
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
