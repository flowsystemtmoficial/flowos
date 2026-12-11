import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../cerebro/data/cerebro_repository.dart';
import '../../cerebro/data/curso.dart';
import '../../cerebro/data/conhecimento.dart' show kStatusPesquisa, rotulo;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

class SegundoCerebroEstudos extends ConsumerWidget {
  const SegundoCerebroEstudos({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cursos = ref.watch(cursosProvider);
    final pesquisas = ref.watch(pesquisasProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SecaoEstudos(
          titulo: '🎓 Cursos',
          descricao:
              'Acompanhe suas aulas e conecte cada curso às habilidades que você quer desenvolver.',
          rota: '/cerebro/cursos',
          aoVoltar: () => ref.invalidate(cursosProvider),
          conteudo: cursos.when(
            loading: () => const LinearProgressIndicator(color: kAlnPrimary),
            error: (_, _) => Text(
              'Não foi possível carregar os cursos.',
              style: alnText(13, color: kAlnTextSec),
            ),
            data: (d) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${d.fazendo} em andamento · ${d.concluidos} concluídos · ${d.total} no total',
                  style: alnText(12),
                ),
                if (d.cursos.isEmpty)
                  Text(
                    'Adicione seu primeiro curso para organizar seus estudos.',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                for (final c
                    in d.cursos
                        .where(
                          (c) =>
                              c.status == StatusCurso.fazendo ||
                              c.status == StatusCurso.queroFazer,
                        )
                        .take(4))
                  AlnLinha(
                    lead: Text(c.status.emoji),
                    texto: c.titulo,
                    subtitulo: '${c.status.label} · ${c.progressoPct}%',
                    onTap: () async {
                      await context.push('/cerebro/cursos/${c.id}');
                      ref.invalidate(cursosProvider);
                    },
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _SecaoEstudos(
          titulo: '🔎 Pesquisas',
          descricao:
              'Guarde artigos, vídeos e referências. Organize o que pesquisar e transforme descobertas em aplicação.',
          rota: '/cerebro/pesquisas',
          aoVoltar: () => ref.invalidate(pesquisasProvider),
          conteudo: pesquisas.when(
            loading: () => const LinearProgressIndicator(color: kAlnPrimary),
            error: (_, _) => Text(
              'Não foi possível carregar as pesquisas.',
              style: alnText(13, color: kAlnTextSec),
            ),
            data: (d) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${d.aPesquisar} a pesquisar · ${d.consumidas} consumidas · ${d.total} no total',
                  style: alnText(12),
                ),
                if (d.pesquisas.isEmpty)
                  Text(
                    'Adicione sua primeira pesquisa para guardar referências e descobertas.',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                for (final p
                    in d.pesquisas
                        .where(
                          (p) =>
                              p.status == 'a_pesquisar' ||
                              p.status == 'pesquisando',
                        )
                        .take(4))
                  AlnLinha(
                    lead: const Text('🔎'),
                    texto: p.titulo,
                    subtitulo: rotulo(kStatusPesquisa, p.status),
                    onTap: () async {
                      await context.push('/cerebro/pesquisas/${p.id}');
                      ref.invalidate(pesquisasProvider);
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SecaoEstudos extends StatelessWidget {
  final String titulo, descricao, rota;
  final Widget conteudo;
  final VoidCallback aoVoltar;
  const _SecaoEstudos({
    required this.titulo,
    required this.descricao,
    required this.rota,
    required this.conteudo,
    required this.aoVoltar,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: kAlnPrimary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: kAlnPrimary.withValues(alpha: 0.25)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: alnText(18, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(descricao, style: alnText(13, color: kAlnTextSec)),
        const SizedBox(height: 12),
        conteudo,
        const SizedBox(height: 8),
        Text(
          'Cadastre pelo TRI → Registrar algo → Novo curso ou Nova pesquisa.',
          style: alnText(12, color: kAlnTextSec),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton.icon(
              onPressed: () async {
                await context.push(rota);
                aoVoltar();
              },
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
              label: const Text('Ver todos'),
            ),
          ],
        ),
      ],
    ),
  );
}
