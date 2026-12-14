import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/pilar.dart';
import '../data/visao.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'registros_widgets.dart';
import 'sonho_detail_screen.dart';

/// Página da visão: o "porquê" (descrição vívida, inspirações, desafios, galeria) +
/// a execução compartilhada com o ID Pessoal (A Jornada, Processos, Resultados, Skills).
class VisaoDetailScreen extends ConsumerWidget {
  final String visaoId;
  const VisaoDetailScreen({super.key, required this.visaoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(visaoProvider(visaoId)).valueOrNull?.visao.tipo == TipoVisao.grandeSonho) {
      return SonhoDetailScreen(sonhoId: visaoId);
    }
    return AlnScaffold(
      navIndex: AlnBottomNav.zona,
      backgroundColor: kAlnBackground,
      body: ref
          .watch(visaoProvider(visaoId))
          .when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      e.toString(),
                      textAlign: TextAlign.center,
                      style: alnText(13, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 12),
                    TextButton(onPressed: () => context.go('/alinhamento/visoes'), child: const Text('Voltar')),
                  ],
                ),
              ),
            ),
            data: (d) => _Pagina(detalhe: d),
          ),
    );
  }
}

class _Pagina extends ConsumerWidget {
  final VisaoDetalhe detalhe;
  const _Pagina({required this.detalhe});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = detalhe.visao;
    final ex = detalhe.execucao;
    final status = statusColor(v.statusJornada);
    final escopo = EscopoRegistro(
      visionId: v.id,
      pilares: [
        for (final r in ref.watch(pilaresProvider).valueOrNull?.pilares ?? const <PilarResumo>[])
          (id: r.pilar.id, titulo: r.pilar.titulo, icone: r.pilar.icone),
      ],
      onChanged: () => ref.invalidate(visaoProvider(v.id)),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: AlnCapaHeader(
            capaUrl: v.capaUrl,
            icone: v.icone,
            fallbackIcon: tipoIcon(v.tipo),
            cor: tipoColor(v.tipo),
            rotaVoltar: '/alinhamento/visoes',
            onTrocarCapa: () => alnEscolherCapa(context, ref, (sid) async {
              await ref.read(alinhamentoRepositoryProvider).updateVisao(v.id, {'capaStorageId': sid});
              ref.invalidate(visaoProvider(v.id));
            }),
            onEdit: () async {
              await context.push('/alinhamento/visoes/${v.id}/editar');
              ref.invalidate(visaoProvider(v.id));
            },
          ),
        ),
        SliverToBoxAdapter(
          child: AlnCentro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 14),
                Text(v.titulo, style: alnText(28, weight: FontWeight.w800, spacing: -0.6)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    AlnPill(label: v.tipo.label, color: tipoColor(v.tipo), icon: tipoIcon(v.tipo)),
                    AlnPill(label: v.statusJornada.label, color: status),
                    if (v.pilarTitulo != null)
                      ActionChip(
                        label: Text('${v.pilarIcone ?? '🏛️'} ${v.pilarTitulo}'),
                        labelStyle: alnText(11, weight: FontWeight.w700, color: kAlnTextSec),
                        backgroundColor: kAlnSurface,
                        side: const BorderSide(color: kAlnBorder),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => context.push('/alinhamento/pilares/${v.pillarId}'),
                      ),
                  ],
                ),
                if ((v.descricaoVivida ?? '').isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                    decoration: const BoxDecoration(
                      border: Border(left: BorderSide(color: kAlnPrimary, width: 3)),
                    ),
                    child: Text(
                      v.descricaoVivida!,
                      style: alnText(
                        15,
                        color: const Color(0xFFD1D5DB),
                      ).copyWith(fontStyle: FontStyle.italic, height: 1.5),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  jornadaLabel(v),
                  style: alnText(13, weight: FontWeight.w600, color: status),
                ),
                if (v.progressoPct != null && !v.conquistada) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: v.progressoPct! / 100,
                      minHeight: 6,
                      backgroundColor: kAlnBorder,
                      valueColor: AlwaysStoppedAnimation(status),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  [
                    'Insight ${dataLonga(v.dataInsight)}',
                    if (v.dataAlvo != null) 'Alvo ${dataLonga(v.dataAlvo!)}',
                    if (v.dataConquista != null) 'Conquista ${dataLonga(v.dataConquista!)}',
                  ].join('  ·  '),
                  style: alnText(11.5, color: kAlnTextSec),
                ),
                const SizedBox(height: 20),
                _IdBanner(visaoId: v.id, identidade: ex.identidade),
                const SizedBox(height: 32),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth >= 960 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
                    const gap = 28.0;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    final blocos = <Widget>[
                      ConquistasSecao(
                        escopo: escopo,
                        conquistas: ex.conquistas,
                        titulo: 'A Jornada',
                        emoji: '🧭',
                        cor: kCorJornada,
                        pergunta: 'Quantos passos eu já dei rumo à minha visão?',
                      ),
                      TarefasSecao(
                        escopo: escopo,
                        tarefas: ex.tarefas,
                        filtroVital: null,
                        novaVital: true,
                        titulo: 'Processos',
                        emoji: '📋',
                        cor: kCorMetas,
                        pergunta: 'Quais as batalhas vitais que preciso vencer diariamente?',
                        hint: 'Nova batalha vital',
                      ),
                      MetasSecao(
                        escopo: escopo,
                        metas: ex.metas,
                        titulo: 'Resultados',
                        emoji: '🏆',
                        pergunta: 'Qual o próximo nível que eu quero elevar meu jogo?',
                      ),
                      _SecaoItens(
                        visaoId: v.id,
                        secao: SecaoVisao.inspiracao,
                        itens: detalhe.da(SecaoVisao.inspiracao),
                      ),
                      HabilidadesSecao(
                        escopo: escopo,
                        habilidades: ex.habilidades,
                        titulo: 'Skills',
                        pergunta: 'O que eu posso aprender para melhorar meus processos?',
                      ),
                      _SecaoItens(visaoId: v.id, secao: SecaoVisao.desafio, itens: detalhe.da(SecaoVisao.desafio)),
                    ];
                    return Wrap(
                      spacing: gap,
                      runSpacing: 36,
                      children: [
                        for (final b in blocos) SizedBox(width: w, child: b),
                        SizedBox(
                          width: c.maxWidth,
                          child: _Galeria(visaoId: v.id, itens: detalhe.da(SecaoVisao.galeria)),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 60),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Elo Visão → ID Pessoal ────────────────────────────────────────────────────

class _IdBanner extends ConsumerWidget {
  final String visaoId;
  final ({String id, String titulo, String? icone})? identidade;
  const _IdBanner({required this.visaoId, required this.identidade});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idt = identidade;
    final conectada = idt != null;
    final cor = conectada ? kAlnPrimary : kAlnGold;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Text(conectada ? (idt.icone ?? '🧬') : '🧭', style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: conectada
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Serve ao ID Pessoal', style: alnText(11, color: kAlnTextSec)),
                      Text(idt.titulo, style: alnText(14.5, weight: FontWeight.w800)),
                    ],
                  )
                : Text(
                    'Esta visão ainda não serve a nenhum ID Pessoal. Conecte para que a jornada, '
                    'os processos e os resultados contem XP na sua identidade.',
                    style: alnText(12.5, color: const Color(0xFFD1D5DB)).copyWith(height: 1.4),
                  ),
          ),
          if (conectada)
            TextButton(
              onPressed: () async {
                await context.push('/alinhamento/ids/${idt.id}');
                ref.invalidate(visaoProvider(visaoId));
              },
              child: const Text('Abrir'),
            ),
          TextButton(onPressed: () => _escolherId(context, ref), child: Text(conectada ? 'Trocar' : 'Conectar')),
        ],
      ),
    );
  }

  Future<void> _escolherId(BuildContext context, WidgetRef ref) async {
    final escolha = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Consumer(
          builder: (ctx, ref, _) {
            final ids = ref.watch(identidadesProvider);
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Qual identidade esta visão sustenta?', style: alnText(16, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  ids.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
                    ),
                    error: (e, _) => Text(e.toString(), style: alnText(13, color: kAlnTextSec)),
                    data: (lista) => Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: [
                          for (final r in lista.identidades)
                            ListTile(
                              leading: Text(r.identidade.icone ?? '🧬', style: const TextStyle(fontSize: 20)),
                              title: Text(r.identidade.titulo, style: alnText(14, weight: FontWeight.w600)),
                              subtitle: Text(
                                'Nível ${r.stats.nivel} · ${r.stats.statusAvatar}',
                                style: alnText(11.5, color: kAlnTextSec),
                              ),
                              selected: r.identidade.id == identidade?.id,
                              onTap: () => Navigator.pop(ctx, r.identidade.id),
                            ),
                          if (identidade != null)
                            ListTile(
                              leading: const Icon(Icons.link_off_rounded, color: kAlnTextSec),
                              title: Text('Desconectar do ID', style: alnText(14, color: kAlnTextSec)),
                              onTap: () => Navigator.pop(ctx, ''),
                            ),
                          ListTile(
                            leading: const Icon(Icons.add_rounded, color: kAlnPrimary),
                            title: Text('Criar novo ID Pessoal', style: alnText(14, color: kAlnPrimary)),
                            onTap: () => Navigator.pop(ctx, '__novo__'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (escolha == null || !context.mounted) return;
    if (escolha == '__novo__') {
      await abrirAssistente(context, fluxo: 'id');
      return;
    }
    try {
      await ref.read(alinhamentoRepositoryProvider).conectarVisao(visaoId, escolha.isEmpty ? null : escolha);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(visaoProvider(visaoId));
  }
}

// ── Seções próprias da visão (Inspirações, Desafios) ──────────────────────────

class _SecaoItens extends ConsumerWidget {
  final String visaoId;
  final SecaoVisao secao;
  final List<ItemVisao> itens;
  const _SecaoItens({required this.visaoId, required this.secao, required this.itens});

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    ref.invalidate(visaoProvider(visaoId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final cor = secaoColor(secao);
    final checklist = secao.estilo == EstiloSecao.checklist;
    return AlnSubSecao(
      titulo: secao.titulo,
      emoji: secao.emoji,
      cor: cor,
      pergunta: secao.pergunta,
      children: [
        for (final item in itens)
          AlnLinha(
            lead: checklist
                ? SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: item.concluido,
                      side: const BorderSide(color: kAlnTextSec, width: 1.5),
                      activeColor: cor,
                      onChanged: (v) => _run(context, ref, () => repo.updateItem(item.id, {'concluido': v ?? false})),
                    ),
                  )
                : AlnLinha.bullet,
            texto: item.texto ?? '',
            riscado: checklist && item.concluido,
            onTap: () async {
              final r = await alnEditarTexto(context, titulo: secao.titulo, texto: item.texto ?? '');
              if (r == null || !context.mounted) return;
              await _run(
                context,
                ref,
                () => r.isEmpty ? repo.removeItem(item.id) : repo.updateItem(item.id, {'texto': r}),
              );
            },
          ),
        AlnAddField(
          hint: secao.placeholder,
          onAdd: (t) => _run(context, ref, () => repo.addItem(visaoId, secao, texto: t)),
        ),
      ],
    );
  }
}

class _Galeria extends ConsumerStatefulWidget {
  final String visaoId;
  final List<ItemVisao> itens;
  const _Galeria({required this.visaoId, required this.itens});

  @override
  ConsumerState<_Galeria> createState() => _GaleriaState();
}

class _GaleriaState extends ConsumerState<_Galeria> {
  bool _ocupado = false;

  Future<void> _run(Future<void> Function() fn) async {
    setState(() => _ocupado = true);
    try {
      await fn();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    if (mounted) setState(() => _ocupado = false);
    ref.invalidate(visaoProvider(widget.visaoId));
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    const s = SecaoVisao.galeria;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AlnSecaoTitulo(titulo: s.titulo, emoji: s.emoji, cor: secaoColor(s)),
        const SizedBox(height: 18),
        AlnGaleria(
          imagens: [for (final i in widget.itens) (id: i.id, url: i.url)],
          ocupado: _ocupado,
          onRemove: (id) => _run(() => repo.removeItem(id)),
          onAdd: () async {
            final picked = await FilePicker.pickFile(type: FileType.image);
            if (picked == null || !mounted) return;
            await _run(() async {
              final bytes = await picked.readAsBytes();
              final storageId = await repo.uploadImagem(bytes, picked.name);
              await repo.addItem(widget.visaoId, s, storageId: storageId);
            });
          },
        ),
      ],
    );
  }
}
