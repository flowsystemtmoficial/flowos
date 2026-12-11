import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../alinhamento/presentation/aln_page_widgets.dart';
import '../data/cerebro_repository.dart';
import '../data/livro.dart';
import 'cerebro_theme.dart';
import 'pclr_screen.dart' show MetaAnualSelector;
import 'resumo_perfeito_widget.dart';

class LivroDetailScreen extends ConsumerWidget {
  const LivroDetailScreen({super.key, required this.livroId});
  final String livroId;

  void _refresh(WidgetRef ref) {
    ref.invalidate(livroProvider(livroId));
    ref.invalidate(bibliotecaProvider);
  }

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
    try {
      await action();
      _refresh(ref);
    } catch (e) {
      if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  Future<void> _atualizarPaginas(BuildContext context, WidgetRef ref, Livro l) async {
    final controller = TextEditingController(text: '${l.paginasLidas}');
    final valor = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCerSurfaceAlt,
        title: const Text('Páginas lidas', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(color: Colors.white, fontSize: 20),
          decoration: InputDecoration(
            suffixText: l.totalPaginas != null ? 'de ${l.totalPaginas}' : null,
            suffixStyle: const TextStyle(color: kCerTextSec),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
            onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (valor == null || !context.mounted) return;
    await _run(context, ref, () => ref.read(cerebroRepositoryProvider).updateProgresso(l.id, valor));
  }

  Future<void> _excluir(BuildContext context, WidgetRef ref, Livro l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCerSurfaceAlt,
        title: const Text('Excluir livro?', style: TextStyle(color: Colors.white)),
        content: Text('"${l.titulo}" e todas as suas anotações serão removidos.',
            style: const TextStyle(color: kCerTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref.read(cerebroRepositoryProvider).deleteLivro(l.id);
      ref.invalidate(bibliotecaProvider);
      if (context.mounted) context.pop();
    } catch (e) {
      if (context.mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    }
  }

  Future<void> _abrirArquivo(BuildContext context, WidgetRef ref, ArquivoLivro a) async {
    try {
      final url = await ref.read(cerebroRepositoryProvider).arquivoUrl(a.storageId);
      if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) showCerSnack(context, 'Falha ao abrir arquivo: ${erroAmigavel(e)}', erro: true);
    }
  }

  Future<void> _abrirLink(BuildContext context, String link) async {
    final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) showCerSnack(context, 'Não foi possível abrir o link.', erro: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(livroProvider(livroId));

    return AlnScaffold(
      backgroundColor: kCerBg,
      navIndex: AlnBottomNav.cerebro,
      mostrarAssistente: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Voltar',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/cerebro/biblioteca');
            }
          },
        ),
        actions: async.maybeWhen(
          data: (l) => [
            IconButton(
              tooltip: 'Anatomia do Resumo Perfeito 📝',
              icon: const Text('📝', style: TextStyle(fontSize: 18)),
              onPressed: () => abrirResumoPerfeitoModal(context),
            ),
            IconButton(
              tooltip: l.favorito ? 'Remover dos favoritos' : 'Marcar como favorito',
              onPressed: () => _run(context, ref, () => ref.read(cerebroRepositoryProvider).toggleFavorito(l.id)),
              icon: Icon(
                l.favorito ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: l.favorito ? kCerFavorito : Colors.white,
              ),
            ),
            IconButton(
              tooltip: 'Editar',
              onPressed: () => context.push('/cerebro/biblioteca/${l.id}/editar'),
              icon: const Icon(Icons.edit_outlined),
            ),
            PopupMenuButton<String>(
              color: kCerSurfaceAlt,
              onSelected: (v) {
                if (v == 'excluir') _excluir(context, ref, l);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'excluir',
                  child: Row(children: [
                    Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                    SizedBox(width: 10),
                    Text('Excluir livro', style: TextStyle(color: Colors.redAccent)),
                  ]),
                ),
              ],
            ),
          ],
          orElse: () => null,
        ),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator(color: kCerPrimary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(erroAmigavel(e), textAlign: TextAlign.center, style: const TextStyle(color: kCerTextSec)),
          ),
        ),
        data: (l) => RefreshIndicator(
          color: kCerPrimary,
          onRefresh: () => ref.refresh(livroProvider(livroId).future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
            children: [
              AlnCentro(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LivroCapaWidget(
                          titulo: l.titulo,
                          autor: l.autor,
                          capaUrl: l.capaUrl,
                          camada: l.camadaAprendizado,
                          width: 104,
                          height: 152,
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.titulo,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (l.autor != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  l.autor!,
                                  style: const TextStyle(color: kCerTextSec, fontSize: 15),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  StatusChip(l.status),
                                  if (l.conta != null && l.conta!.isNotEmpty)
                                    ContaLivroBadge(conta: l.conta!),
                                  if (l.anoLeitura != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF60A5FA).withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: const Color(0xFF60A5FA).withValues(alpha: 0.42)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.calendar_today_rounded, size: 11, color: Color(0xFF60A5FA)),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Meta ${l.anoLeitura}',
                                            style: const TextStyle(
                                              color: Color(0xFF60A5FA),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (l.nota != null) NotaEstrelas(nota: l.nota, size: 18),
                                ],
                              ),
                              if (l.capaUrl == null || l.capaUrl!.trim().isEmpty) ...[
                                const SizedBox(height: 10),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF38BDF8),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  ),
                                  onPressed: () async {
                                    final url = await buscarCapaAutomaticaLivro(l.titulo, l.autor);
                                    if (!context.mounted) return;
                                    if (url != null) {
                                      await _run(
                                        context,
                                        ref,
                                        () => ref.read(cerebroRepositoryProvider).updateLivro(l.id, {'capaUrl': url}),
                                      );
                                      if (context.mounted) showCerSnack(context, '✨ Capa aplicada automaticamente!');
                                    } else {
                                      context.push('/cerebro/biblioteca/${l.id}/editar');
                                    }
                                  },
                                  icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                                  label: const Text('Buscar foto de capa automática', style: TextStyle(fontSize: 12)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
              _ProgressoCard(livro: l, onAtualizar: () => _atualizarPaginas(context, ref, l)),
              const SizedBox(height: 12),
              const ResumoPerfeitoCard(),
              const SizedBox(height: 12),
              _InfoCard(livro: l),
              MetaAnualSelector(tipo: 'livro', id: l.id),
              if (l.habilidades.isNotEmpty) ...[
                const SizedBox(height: 12),
                CerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SecaoTitulo('Habilidades que aprendi', icon: Icons.psychology_rounded),
                      TagWrap(tags: l.habilidades, color: const Color(0xFF10B981)),
                    ],
                  ),
                ),
              ],
              if (l.topicos.isNotEmpty) ...[
                const SizedBox(height: 12),
                CerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SecaoTitulo('Tópicos', icon: Icons.tag_rounded),
                      TagWrap(tags: l.topicos, color: const Color(0xFF60A5FA), icon: Icons.tag_rounded),
                    ],
                  ),
                ),
              ],
              if (l.frases.isNotEmpty) ...[
                const SizedBox(height: 12),
                CerCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SecaoTitulo('Frases', icon: Icons.format_quote_rounded),
                      ...l.frases.map((f) => _FraseTile(frase: f)),
                    ],
                  ),
                ),
              ],
              if (l.arquivos.isNotEmpty || l.link != null) ...[
                const SizedBox(height: 12),
                CerCard(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SecaoTitulo('Arquivos e link', icon: Icons.attach_file_rounded),
                      ...l.arquivos.map((a) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: Icon(_iconeArquivo(a.nome), color: kCerPrimary),
                            title: Text(a.nome,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white)),
                            subtitle: a.tamanho != null
                                ? Text(_tamanho(a.tamanho!), style: const TextStyle(color: kCerTextSec, fontSize: 12))
                                : null,
                            trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: kCerTextSec),
                            onTap: () => _abrirArquivo(context, ref, a),
                          )),
                      if (l.link != null)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: const Icon(Icons.link_rounded, color: kCerPrimary),
                          title: Text(l.link!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white)),
                          trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: kCerTextSec),
                          onTap: () => _abrirLink(context, l.link!),
                        ),
                    ],
                  ),
                ),
              ],
              if (l.ultimaEdicao != null) ...[
                const SizedBox(height: 20),
                Center(
                  child: Text('Última edição em ${dataHora(l.ultimaEdicao!)}',
                      style: const TextStyle(color: kCerTextSec, fontSize: 12)),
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

IconData _iconeArquivo(String nome) {
  final ext = nome.contains('.') ? nome.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'pdf' => Icons.picture_as_pdf_rounded,
    'epub' || 'mobi' => Icons.menu_book_rounded,
    'png' || 'jpg' || 'jpeg' || 'webp' => Icons.image_rounded,
    _ => Icons.insert_drive_file_rounded,
  };
}

String _tamanho(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
}

class _ProgressoCard extends StatelessWidget {
  const _ProgressoCard({required this.livro, required this.onAtualizar});
  final Livro livro;
  final VoidCallback onAtualizar;

  @override
  Widget build(BuildContext context) {
    final l = livro;
    return CerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('${l.progresso}%',
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(paginasLabel(l).split(' · ').first,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    Text(tempoLeituraLabel(l), style: const TextStyle(color: kCerTextSec, fontSize: 12)),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onAtualizar,
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('Páginas'),
                style: TextButton.styleFrom(foregroundColor: kCerPrimary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProgressoBar(progresso: l.progresso, height: 10),
          if (l.paginasRestantes != null && l.paginasRestantes! > 0) ...[
            const SizedBox(height: 8),
            Text('Faltam ${l.paginasRestantes} páginas', style: const TextStyle(color: kCerTextSec, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.livro});
  final Livro livro;

  @override
  Widget build(BuildContext context) {
    final l = livro;
    final linhas = <(IconData, String, String)>[
      (Icons.shopping_bag_outlined, 'Onde está (Conta)', l.conta ?? '—'),
      (Icons.calendar_today_rounded, 'Ano alvo / leitura', l.anoLeitura?.toString() ?? '—'),
      (Icons.layers_rounded, 'Camada de aprendizado', l.camadaAprendizado ?? '—'),
      (Icons.check_circle_outline_rounded, 'Foi lido?', l.lido ? 'Sim' : 'Não'),
      (Icons.play_circle_outline_rounded, 'Início', l.dataInicio != null ? dataLonga(l.dataInicio!) : '—'),
      (Icons.flag_outlined, 'Término', l.dataTermino != null ? dataLonga(l.dataTermino!) : '—'),
      (Icons.timer_outlined, 'Tempo de leitura', tempoLeituraLabel(l)),
      (Icons.lightbulb_outline_rounded, 'Fonte de inspiração', l.fonteInspiracao ?? '—'),
    ];
    return CerCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < linhas.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: kCerBorder),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(linhas[i].$1, size: 18, color: kCerTextSec),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 5,
                    child: Text(linhas[i].$2, style: const TextStyle(color: kCerTextSec, fontSize: 13)),
                  ),
                  Expanded(
                    flex: 6,
                    child: Text(
                      linhas[i].$3,
                      textAlign: TextAlign.right,
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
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
}

class _FraseTile extends StatelessWidget {
  const _FraseTile({required this.frase});
  final Frase frase;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: const BoxDecoration(
        color: kCerSurfaceAlt,
        border: Border(left: BorderSide(color: kCerPrimary, width: 3)),
        borderRadius: BorderRadius.only(topRight: Radius.circular(10), bottomRight: Radius.circular(10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText('“${frase.texto}”',
              style: const TextStyle(color: Colors.white, fontSize: 14, fontStyle: FontStyle.italic, height: 1.4)),
          if (frase.pagina != null) ...[
            const SizedBox(height: 6),
            Text('p. ${frase.pagina}', style: const TextStyle(color: kCerTextSec, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
