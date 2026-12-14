import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import '../data/pilar.dart';
import '../data/visao.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'coerencia_widgets.dart';
import 'meta_processos_widgets.dart' show corRitmo;
import 'registros_widgets.dart';
import 'widgets/triade_estrategica_card.dart';

const _rosa = Color(0xFFF472B6);

/// Página do Grande Sonho: imagem da conquista, objetivo essencial, batalhas vitais,
/// metas, planos de ação, habilidades valiosas e o vision board que serve ao sonho.
class SonhoDetailScreen extends ConsumerWidget {
  final String sonhoId;
  const SonhoDetailScreen({super.key, required this.sonhoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      navIndex: AlnBottomNav.zona,
      backgroundColor: kAlnBackground,
      body: ref
          .watch(visaoProvider(sonhoId))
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
            data: (d) => _Pagina(d: d),
          ),
    );
  }
}

class _Pagina extends ConsumerWidget {
  final VisaoDetalhe d;
  const _Pagina({required this.d});

  void _recarregar(WidgetRef ref) {
    ref.invalidate(visaoProvider(d.visao.id));
    ref.invalidate(visionBoardProvider);
  }

  Future<void> _atualizar(BuildContext context, WidgetRef ref, Map<String, dynamic> dados) async {
    try {
      await ref.read(alinhamentoRepositoryProvider).updateVisao(d.visao.id, dados);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    _recarregar(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = d.visao;
    final s = v.sonho;
    final escopo = EscopoRegistro(
      visionId: v.id,
      pilares: [
        for (final r in ref.watch(pilaresProvider).valueOrNull?.pilares ?? const <PilarResumo>[])
          (id: r.pilar.id, titulo: r.pilar.titulo, icone: r.pilar.icone),
      ],
      onChanged: () => _recarregar(ref),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: AlnCapaHeader(
            capaUrl: v.capaUrl,
            icone: v.icone,
            fallbackIcon: Icons.rocket_launch_rounded,
            cor: _rosa,
            rotaVoltar: '/alinhamento/visoes',
            onTrocarCapa: () =>
                alnEscolherCapa(context, ref, (sid) => _atualizar(context, ref, {'capaStorageId': sid})),
            onEdit: () async {
              await context.push('/alinhamento/visoes/${v.id}/editar');
              _recarregar(ref);
            },
          ),
        ),
        SliverToBoxAdapter(
          child: AlnCentro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 14),
                Text(
                  'GRANDE SONHO',
                  style: alnText(10.5, weight: FontWeight.w800, color: _rosa, spacing: 1.4),
                ),
                const SizedBox(height: 4),
                Text(v.titulo, style: alnText(28, weight: FontWeight.w800, spacing: -0.6)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (s != null) AlnPill(label: s.status, color: _rosa),
                    if (v.prioridade != null)
                      AlnPill(label: '${v.prioridade!.emoji} Prioridade ${v.prioridade!.label}', color: kAlnTextSec),
                    if ((v.categoria ?? '').isNotEmpty) AlnPill(label: v.categoria!, color: kAlnTextSec),
                  ],
                ),
                const SizedBox(height: 18),
                _Progresso(
                  v: v,
                  onAtivo: (a) => _atualizar(context, ref, {'ativa': a}),
                  onAtingido: (a) {
                    _atualizar(context, ref, {'dataConquista': a ? toApiDate(DateTime.now()) : null});
                  },
                ),
                const SizedBox(height: 14),
                _Conexoes(v: v, onChanged: () => _recarregar(ref)),
                const SizedBox(height: 32),
                TriadeEstrategicaCard(sonho: v, onChanged: () => _recarregar(ref)),
                const SizedBox(height: 32),
                _Callout(
                  titulo: 'QUAL A IMAGEM QUE VEM À SUA CABEÇA AO CONQUISTAR ESSE OBJETIVO?',
                  texto: v.descricaoVivida,
                  vazio: 'Descreva a cena da conquista: onde você está, com quem, o que sente…',
                  onEditar: () async {
                    final t = await _editarTexto(context, 'A imagem da conquista', v.descricaoVivida);
                    if (t != null && context.mounted) await _atualizar(context, ref, {'descricaoVivida': t});
                  },
                ),
                const SizedBox(height: 12),
                _Galeria(visaoId: v.id, itens: d.da(SecaoVisao.galeria)),
                const SizedBox(height: 24),
                _Callout(
                  titulo: 'O OBJETIVO ESSENCIAL',
                  subtitulo:
                      'É ao mesmo tempo concreto e inspirador, mensurável e significativo. Depois de tomada uma grande '
                      'decisão, todas as subsequentes ficam mais nítidas.',
                  texto: v.objetivoEssencial,
                  vazio: 'Escreva o objetivo essencial deste sonho…',
                  onEditar: () async {
                    final t = await _editarTexto(context, 'Objetivo essencial', v.objetivoEssencial);
                    if (t != null && context.mounted) await _atualizar(context, ref, {'objetivoEssencial': t});
                  },
                ),
                const SizedBox(height: 36),
                _MapaDoSonho(sonho: v, onChanged: () => _recarregar(ref)),
                const SizedBox(height: 36),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth >= 960 ? 3 : (c.maxWidth >= 620 ? 2 : 1);
                    const gap = 28.0;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    final vitais = d.execucao.tarefas.where((t) => t.vital).length;
                    final blocos = <Widget>[
                      TarefasSecao(
                        escopo: escopo,
                        tarefas: d.execucao.tarefas,
                        filtroVital: true,
                        novaVital: true,
                        titulo: 'Batalhas Vitais',
                        emoji: '⚔️',
                        cor: kCorBatalhas,
                        pergunta: 'As 3 batalhas que, vencidas, tornam este sonho inevitável.',
                        hint: vitais < 3 ? 'Batalha vital ${vitais + 1}' : 'Nova batalha vital',
                      ),
                      TarefasSecao(
                        escopo: escopo,
                        tarefas: d.execucao.tarefas,
                        filtroVital: false,
                        novaVital: false,
                        titulo: 'Planos de Ação',
                        emoji: '🗺️',
                        cor: kCorTarefas,
                        pergunta: 'Os próximos passos concretos para tirar o sonho do papel.',
                        hint: 'Novo passo do plano',
                      ),
                      HabilidadesSecao(
                        escopo: escopo,
                        habilidades: d.execucao.habilidades,
                        titulo: 'Habilidades Valiosas',
                        pergunta: 'Que habilidades você precisa dominar para realizar este sonho?',
                      ),
                      _VisionBoard(sonho: v, onChanged: () => _recarregar(ref)),
                    ];
                    return Wrap(
                      spacing: gap,
                      runSpacing: 36,
                      children: [for (final b in blocos) SizedBox(width: w, child: b)],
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

Future<String?> _editarTexto(BuildContext context, String titulo, String? atual) {
  final ctrl = TextEditingController(text: atual);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: Text(titulo, style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 520,
        child: TextField(
          controller: ctrl,
          autofocus: true,
          minLines: 5,
          maxLines: 12,
          textCapitalization: TextCapitalization.sentences,
          style: alnText(14),
          decoration: alnInputDecoration(hint: 'Coloque sua resposta aqui...'),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

// ── Progresso, status e atingido ──────────────────────────────────────────────

class _Progresso extends StatelessWidget {
  final Visao v;
  final ValueChanged<bool> onAtivo;
  final ValueChanged<bool> onAtingido;
  const _Progresso({required this.v, required this.onAtivo, required this.onAtingido});

  @override
  Widget build(BuildContext context) {
    final s = v.sonho;
    final progresso = s?.progresso ?? 0;
    final cor = v.conquistada ? const Color(0xFF10B981) : coerenciaColor(progresso);
    final kpis = [
      ('Total de metas', '${s?.totalMetas ?? 0}'),
      ('Média das metas', s?.mediaMetas == null ? '—' : '${s!.mediaMetas}%'),
      ('Metas atingidas', '${s?.metasAtingidas ?? 0}'),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cor.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Progresso', style: alnText(14, weight: FontWeight.w800)),
              const Spacer(),
              Text(
                '$progresso%',
                style: alnText(22, weight: FontWeight.w900, color: cor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progresso / 100,
              minHeight: 12,
              backgroundColor: kAlnBorder,
              valueColor: AlwaysStoppedAnimation(cor),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final (label, valor) in kpis)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(valor, style: alnText(18, weight: FontWeight.w900)),
                      Text(label, style: alnText(11, color: kAlnTextSec)),
                    ],
                  ),
                ),
            ],
          ),
          const Divider(color: kAlnBorder, height: 24),
          Row(
            children: [
              Expanded(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeThumbColor: kAlnPrimary,
                  value: v.ativa,
                  title: Text('Ativo', style: alnText(13.5, weight: FontWeight.w700)),
                  onChanged: v.conquistada ? null : onAtivo,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  activeColor: const Color(0xFF10B981),
                  value: v.conquistada,
                  title: Text('Atingido?', style: alnText(13.5, weight: FontWeight.w700)),
                  subtitle: v.dataConquista == null
                      ? null
                      : Text(dataLonga(v.dataConquista!), style: alnText(11, color: kAlnTextSec)),
                  onChanged: (a) => onAtingido(a ?? false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Conexões: pilar e ID pessoal ──────────────────────────────────────────────

class _Conexoes extends ConsumerWidget {
  final Visao v;
  final VoidCallback onChanged;
  const _Conexoes({required this.v, required this.onChanged});

  Future<void> _escolher(
    BuildContext context,
    WidgetRef ref, {
    required String titulo,
    required List<OpcaoRef> opcoes,
    required String? atual,
    required Future<void> Function(String? id) salvar,
  }) async {
    final escolha = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kAlnSurfaceAlt,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: alnText(16, weight: FontWeight.w800)),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final o in opcoes)
                      ListTile(
                        leading: Text(o.icone ?? '•', style: const TextStyle(fontSize: 20)),
                        title: Text(o.titulo, style: alnText(14, weight: FontWeight.w600)),
                        selected: o.id == atual,
                        onTap: () => Navigator.pop(ctx, o.id),
                      ),
                    if (atual != null)
                      ListTile(
                        leading: const Icon(Icons.link_off_rounded, color: kAlnTextSec),
                        title: Text('Desconectar', style: alnText(14, color: kAlnTextSec)),
                        onTap: () => Navigator.pop(ctx, ''),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (escolha == null || !context.mounted) return;
    try {
      await salvar(escolha.isEmpty ? null : escolha);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(alinhamentoRepositoryProvider);
    final pilares = ref.watch(pilaresProvider).valueOrNull?.pilares ?? const <PilarResumo>[];
    final ids = ref.watch(identidadesProvider).valueOrNull?.identidades ?? const <IdentidadeResumo>[];

    Widget conexao(String rotulo, String? icone, String? valor, VoidCallback onTap, VoidCallback? abrir) => Expanded(
      child: Material(
        color: kAlnSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: kAlnBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              children: [
                Text(icone ?? '➕', style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rotulo, style: alnText(10.5, color: kAlnTextSec)),
                      Text(
                        valor ?? 'Conectar',
                        overflow: TextOverflow.ellipsis,
                        style: alnText(13, weight: FontWeight.w700, color: valor == null ? kAlnTextSec : Colors.white),
                      ),
                    ],
                  ),
                ),
                if (abrir != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.open_in_new_rounded, size: 16, color: kAlnTextSec),
                    onPressed: abrir,
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    return Row(
      children: [
        conexao(
          'Pilar da vida',
          v.pilarIcone,
          v.pilarTitulo,
          () => _escolher(
            context,
            ref,
            titulo: 'Qual pilar este sonho fortalece?',
            opcoes: [for (final p in pilares) (id: p.pilar.id, titulo: p.pilar.titulo, icone: p.pilar.icone)],
            atual: v.pillarId,
            salvar: (id) => repo.conectarPilar(v.id, id),
          ),
          v.pillarId == null ? null : () => context.push('/alinhamento/pilares/${v.pillarId}'),
        ),
        const SizedBox(width: 10),
        conexao(
          'ID Pessoal',
          v.identidadeIcone,
          v.identidadeTitulo,
          () => _escolher(
            context,
            ref,
            titulo: 'Qual identidade vai realizar este sonho?',
            opcoes: [
              for (final i in ids) (id: i.identidade.id, titulo: i.identidade.titulo, icone: i.identidade.icone),
            ],
            atual: v.identityId,
            salvar: (id) => repo.conectarVisao(v.id, id),
          ),
          v.identityId == null ? null : () => context.push('/alinhamento/ids/${v.identityId}'),
        ),
      ],
    );
  }
}

// ── Blocos de texto e galeria ─────────────────────────────────────────────────

class _Callout extends StatelessWidget {
  final String titulo;
  final String? subtitulo;
  final String? texto;
  final String vazio;
  final VoidCallback onEditar;
  const _Callout({
    required this.titulo,
    this.subtitulo,
    required this.texto,
    required this.vazio,
    required this.onEditar,
  });

  @override
  Widget build(BuildContext context) {
    final semTexto = (texto ?? '').trim().isEmpty;
    return Material(
      color: _rosa.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: _rosa.withValues(alpha: 0.3)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onEditar,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('🎯', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      titulo,
                      style: alnText(13.5, weight: FontWeight.w900, color: _rosa),
                    ),
                  ),
                  const Icon(Icons.edit_rounded, size: 15, color: kAlnTextSec),
                ],
              ),
              if (subtitulo != null) ...[
                const SizedBox(height: 6),
                Text(subtitulo!, style: alnText(12, color: kAlnTextSec).copyWith(height: 1.4)),
              ],
              const SizedBox(height: 10),
              Text(
                semTexto ? vazio : texto!,
                style: alnText(
                  15,
                  color: semTexto ? const Color(0xFF6B7280) : Colors.white,
                ).copyWith(height: 1.55, fontStyle: semTexto ? FontStyle.italic : null),
              ),
            ],
          ),
        ),
      ),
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
    return AlnGaleria(
      imagens: [for (final i in widget.itens) (id: i.id, url: i.url)],
      ocupado: _ocupado,
      addLabel: 'Adicionar a imagem da conquista',
      onRemove: (id) => _run(() => repo.removeItem(id)),
      onAdd: () async {
        final picked = await FilePicker.pickFile(type: FileType.image);
        if (picked == null || !mounted) return;
        await _run(() async {
          final bytes = await picked.readAsBytes();
          final storageId = await repo.uploadImagem(bytes, picked.name);
          await repo.addItem(widget.visaoId, SecaoVisao.galeria, storageId: storageId);
        });
      },
    );
  }
}

// ── Vision Board do sonho ─────────────────────────────────────────────────────

class _VisionBoard extends ConsumerWidget {
  final Visao sonho;
  final VoidCallback onChanged;
  const _VisionBoard({required this.sonho, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todas = ref.watch(visionBoardProvider).valueOrNull?.visoes ?? const <Visao>[];
    final conectadas = todas.where((x) => x.dreamId == sonho.id).toList();
    final repo = ref.read(alinhamentoRepositoryProvider);

    Future<void> conectar(String visaoId, String? dreamId) async {
      try {
        await repo.updateVisao(visaoId, {'dreamId': dreamId});
      } catch (e) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
      onChanged();
    }

    return AlnSubSecao(
      titulo: 'Vision Board',
      emoji: '🌌',
      cor: kAlnPrimary,
      pergunta: 'As visões de quem você precisa ser para viver este sonho.',
      children: [
        for (final x in conectadas)
          AlnLinha(
            lead: Text(x.icone ?? '✨', style: const TextStyle(fontSize: 15)),
            texto: x.titulo,
            subtitulo: x.tipo.label,
            onTap: () async {
              await context.push('/alinhamento/visoes/${x.id}');
              onChanged();
            },
            trailing: IconButton(
              tooltip: 'Desconectar do sonho',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
              onPressed: () => conectar(x.id, null),
            ),
          ),
        Wrap(
          spacing: 4,
          children: [
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: EdgeInsets.zero),
              icon: const Icon(Icons.add_link_rounded, size: 18),
              label: Text('Conectar visão', style: alnText(13.5, color: kAlnTextSec)),
              onPressed: () async {
                final candidatas = todas
                    .where((x) => x.tipo != TipoVisao.grandeSonho && x.dreamId != sonho.id)
                    .toList();
                final escolhida = await showModalBottomSheet<Visao>(
                  context: context,
                  backgroundColor: kAlnSurfaceAlt,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                  builder: (ctx) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Conectar visão ao sonho', style: alnText(16, weight: FontWeight.w800)),
                          const SizedBox(height: 8),
                          if (candidatas.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Text(
                                'Nenhuma visão disponível. Use "Criar" para adicionar uma nova.',
                                style: alnText(13, color: kAlnTextSec),
                              ),
                            )
                          else
                            Flexible(
                              child: ListView(
                                shrinkWrap: true,
                                children: [
                                  for (final x in candidatas)
                                    ListTile(
                                      leading: Text(x.icone ?? '✨', style: const TextStyle(fontSize: 20)),
                                      title: Text(x.titulo, style: alnText(14, weight: FontWeight.w600)),
                                      subtitle: Text(
                                        x.sonhoTitulo != null
                                            ? '${x.tipo.label} · serve a "${x.sonhoTitulo}" (será movida)'
                                            : x.tipo.label,
                                        style: alnText(11.5, color: kAlnTextSec),
                                      ),
                                      onTap: () => Navigator.pop(ctx, x),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
                if (escolhida != null) await conectar(escolhida.id, sonho.id);
              },
            ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: const EdgeInsets.only(left: 8)),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text('Criar', style: alnText(13.5, color: kAlnTextSec)),
              onPressed: () async {
                await context.push(
                  '/alinhamento/visoes/nova?tipo=${TipoVisao.idPessoal.api}&sonho=${sonho.id}'
                  '${sonho.pillarId != null ? '&pilar=${sonho.pillarId}' : ''}',
                );
                onChanged();
              },
            ),
          ],
        ),
      ],
    );
  }
}

// ── Mapa do Sonho: metas → processos → ritmo → próximo passo ─────────────────

class _MapaDoSonho extends ConsumerWidget {
  final Visao sonho;
  final VoidCallback onChanged;
  const _MapaDoSonho({required this.sonho, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metas = ref.watch(metasProvider).valueOrNull?.metas ?? const <Meta>[];
    // Metas do sonho + todos os ciclos menores delas (mesmo sem o sonho marcado).
    final ids = <String>{
      for (final m in metas)
        if (m.visionId == sonho.id) m.id,
    };
    var mudou = true;
    while (mudou) {
      mudou = false;
      for (final m in metas) {
        if (m.parentId != null && ids.contains(m.parentId) && ids.add(m.id)) mudou = true;
      }
    }
    final doSonho = metas.where((m) => ids.contains(m.id)).toList();
    final raizes = doSonho.where((m) => m.parentId == null || !ids.contains(m.parentId)).toList();
    final filhos = <String, List<Meta>>{};
    for (final m in doSonho.where((m) => m.parentId != null && ids.contains(m.parentId))) {
      filhos.putIfAbsent(m.parentId!, () => []).add(m);
    }

    List<Widget> arvore(Meta m, int nivel) => [
      Padding(
        padding: EdgeInsets.only(left: nivel * 18.0),
        child: _NoMapa(m: m, onChanged: onChanged),
      ),
      for (final f in filhos[m.id] ?? const <Meta>[]) ...arvore(f, nivel + 1),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AlnSecaoTitulo(titulo: 'Mapa do Sonho', emoji: '🗺️', cor: _rosa),
        const SizedBox(height: 8),
        Text(
          'Resultados vitais (metas) e os processos vitais que os produzem — com ritmo e próximo passo.',
          style: alnText(13, color: kAlnTextSec),
        ),
        const SizedBox(height: 14),
        if (raizes.isEmpty)
          Text(
            'Nenhuma meta ainda. Comece pela meta anual que torna este sonho mensurável.',
            style: alnText(13, color: kAlnGold),
          ),
        for (final r in raizes) ...arvore(r, 0),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: kAlnTextSec, padding: EdgeInsets.zero),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text('Nova meta para este sonho', style: alnText(13.5, color: kAlnTextSec)),
          onPressed: () async {
            await abrirAssistente(context, fluxo: 'meta', preset: {'visao': sonho.id});
            ref.invalidate(metasProvider);
            onChanged();
          },
        ),
      ],
    );
  }
}

class _NoMapa extends ConsumerWidget {
  final Meta m;
  final VoidCallback onChanged;
  const _NoMapa({required this.m, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = m.calc!;
    final cor = m.atingida ? const Color(0xFF10B981) : coerenciaColor(c.progresso);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: kAlnSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: kAlnBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            await context.push('/alinhamento/metas/${m.id}');
            ref.invalidate(metasProvider);
            onChanged();
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (m.foco) const Text('⭐ '),
                    Text(m.atingida ? '✅' : '🎯'),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${m.ciclo != null ? '[${m.ciclo!.label}] ' : ''}${m.titulo}',
                        style: alnText(14, weight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '${c.progresso}%',
                      style: alnText(12.5, weight: FontWeight.w900, color: cor),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: c.progresso / 100,
                    minHeight: 5,
                    backgroundColor: kAlnBorder,
                    valueColor: AlwaysStoppedAnimation(cor),
                  ),
                ),
                if (!m.atingida) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (c.statusRitmo != null) AlnPill(label: c.statusRitmo!, color: corRitmo(c.statusRitmo)),
                      if (c.dataPrevista != null)
                        AlnPill(label: 'Previsão ${dataLonga(c.dataPrevista!)}', color: kAlnTextSec),
                      for (final p in c.processos)
                        AlnPill(
                          label:
                              '${p.habito ? (p.vital ? '⚔️' : '🔁') : '🧠'} ${p.titulo}'
                              '${p.pct != null ? ' · ${p.pct}%' : (p.consumo != null ? ' · ${p.consumo}%' : '')}',
                          color: p.pct == null ? kAlnTextSec : coerenciaColor(p.pct!),
                        ),
                      if (c.processos.isEmpty) const AlnPill(label: '⚙️ Sem processos', color: kAlnGold),
                    ],
                  ),
                  if (c.proximoPasso != null) ...[
                    const SizedBox(height: 6),
                    Text('→ Próximo passo: ${c.proximoPasso}', style: alnText(12, color: kAlnTextSec)),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
