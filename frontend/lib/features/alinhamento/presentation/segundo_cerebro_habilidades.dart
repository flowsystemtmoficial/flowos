import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

class SegundoCerebroHabilidades extends ConsumerWidget {
  const SegundoCerebroHabilidades({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habilidades = ref.watch(habilidadesProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnPrimary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🧠 Habilidades', style: alnText(18, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            'Transforme conhecimento em prática. Conecte livros, cursos, pesquisas e tópicos às habilidades que você quer desenvolver.',
            style: alnText(13, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          habilidades.when(
            loading: () => const LinearProgressIndicator(color: kAlnPrimary),
            error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(habilidadesProvider), compact: true),
            data: (d) {
              final ativas = d.habilidades
                  .where((h) => h.status == StatusHabilidade.ativa)
                  .toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${ativas.length} em desenvolvimento · ${d.habilidades.length} no total',
                    style: alnText(12, weight: FontWeight.w600),
                  ),
                  if (ativas.isEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Você ainda não tem habilidades em desenvolvimento.',
                      style: alnText(13, color: kAlnTextSec),
                    ),
                  ],
                  for (final h in ativas.take(4))
                    AlnLinha(
                      lead: Text(h.tipo?.emoji ?? '🧠'),
                      texto: h.nome,
                      subtitulo: h.tipo?.label ?? 'Habilidade valiosa',
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: kAlnTextSec,
                      ),
                      onTap: () =>
                          context.push('/alinhamento/habilidades/${h.id}'),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => context.push('/alinhamento/habilidades'),
            icon: const Icon(Icons.school_rounded, size: 18),
            label: const Text('Ver todas as habilidades'),
          ),
          const SizedBox(height: 4),
          Text(
            'Para criar uma habilidade, abra o TRI → Registrar algo → Nova habilidade.',
            style: alnText(12, color: kAlnTextSec),
          ),
        ],
      ),
    );
  }
}
