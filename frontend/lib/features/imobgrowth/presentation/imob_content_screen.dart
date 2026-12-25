import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flow_os/features/imobgrowth/data/imob_content.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

String _error(Object e) => '$e'.replaceFirst('Exception: ', '');

/// Gestor › Blog e medição: artigos, lançamentos, Google Analytics e Pixel.
class ImobContentScreen extends ConsumerWidget {
  const ImobContentScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [ImobPost? post]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.imob.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(child: _PostForm(post: post)),
        ),
      ),
    );
    if (saved == true && context.mounted) ref.invalidate(imobPostsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(imobPostsProvider);
    final tracking = ref.watch(imobTrackingProvider).valueOrNull;
    final extras = ref.watch(imobSiteExtrasProvider).valueOrNull;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        maxWidth: 680,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 130),
          children: [
            ImobHeader(
              eyebrow: 'Conteúdo e anúncios do site',
              title: 'Blog e medição',
              trailing: ImobHeaderButton(icon: Icons.add_rounded, tooltip: 'Novo artigo', onPressed: () => _edit(context, ref)),
            ),
            if (tracking != null) _TrackingCard(tracking: tracking),
            if (extras != null) _SiteExtrasCard(extras: extras),
            ...posts.when(
              loading: () => [const Center(child: CircularProgressIndicator())],
              error: (e, _) => [Padding(padding: const EdgeInsets.all(16), child: Text(_error(e), style: imobText(13, color: Colors.redAccent)))],
              data: (list) => [
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Nenhum artigo ou lançamento ainda. Toque em + para escrever.', style: imobText(13, color: context.imob.textSec)),
                  ),
                for (final p in list)
                  Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      onTap: () => _edit(context, ref, p),
                      title: Text(p.title, style: imobText(14, weight: FontWeight.w800)),
                      subtitle: Text(
                        '${p.kind == 'launch' ? 'Lançamento' : 'Artigo'} · ${p.published ? 'publicado' : 'rascunho'}',
                        style: imobText(12, color: context.imob.textSec),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: context.imob.textSec),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackingCard extends ConsumerStatefulWidget {
  final ImobTrackingIds tracking;
  const _TrackingCard({required this.tracking});

  @override
  ConsumerState<_TrackingCard> createState() => _TrackingState();
}

class _TrackingState extends ConsumerState<_TrackingCard> {
  late final _ga = TextEditingController(text: widget.tracking.gaId);
  late final _pixel = TextEditingController(text: widget.tracking.pixelId);
  bool _saving = false;

  @override
  void dispose() {
    _ga.dispose();
    _pixel.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(imobContentRepositoryProvider).saveTracking(_ga.text, _pixel.text);
      if (mounted) imobSnack(context, 'Salvo. O site passa a pedir o aceite de cookies.');
    } catch (e) {
      if (mounted) imobSnack(context, _error(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: context.imob.surface, borderRadius: BorderRadius.circular(context.imob.card(20)), border: Border.all(color: context.imob.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Medição de visitas e anúncios', style: imobText(14, weight: FontWeight.w900)),
          const SizedBox(height: 10),
          TextField(controller: _ga, style: imobText(14), decoration: imobInput(context, 'Google Analytics', hint: 'G-XXXXXXXXXX')),
          const SizedBox(height: 10),
          TextField(controller: _pixel, style: imobText(14), decoration: imobInput(context, 'Pixel da Meta (só números)')),
          const SizedBox(height: 10),
          Row(children: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: 'https://imobgrowthos.com.br/imoveis/${widget.tracking.slug}/sitemap.xml'));
                imobSnack(context, 'Endereço do sitemap copiado.');
              },
              child: const Text('Copiar sitemap'),
            ),
            const Spacer(),
            FilledButton(onPressed: _saving ? null : _save, child: const Text('Salvar')),
          ]),
        ]),
      );
}

class _SiteExtrasCard extends ConsumerStatefulWidget {
  final ImobSiteExtras extras;
  const _SiteExtrasCard({required this.extras});

  @override
  ConsumerState<_SiteExtrasCard> createState() => _SiteExtrasState();
}

class _SiteExtrasState extends ConsumerState<_SiteExtrasCard> {
  late String _banner = widget.extras.bannerUrl;
  late final _link = TextEditingController(text: widget.extras.bannerLink);
  late final _redirects = TextEditingController(text: widget.extras.redirects);
  late bool _team = widget.extras.teamOnSite;
  bool _busy = false;

  @override
  void dispose() {
    _link.dispose();
    _redirects.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) imobSnack(context, _error(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickBanner() => _run(() async {
        final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 82);
        if (file == null || !mounted) return;
        final url = await ref.read(imobGrowthRepositoryProvider).uploadImage(await file.readAsBytes(), file.name);
        if (mounted) setState(() => _banner = url);
      });

  Future<void> _save() => _run(() async {
        await ref.read(imobContentRepositoryProvider).saveSiteExtras({
          'bannerUrl': _banner,
          'bannerLink': _link.text,
          'teamOnSite': _team,
          'redirects': _redirects.text,
        });
        if (mounted) imobSnack(context, 'Site atualizado.');
      });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: context.imob.surface, borderRadius: BorderRadius.circular(context.imob.card(20)), border: Border.all(color: context.imob.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Páginas e campanhas do site', style: imobText(14, weight: FontWeight.w900)),
          Row(children: [
            TextButton.icon(
              onPressed: _busy ? null : _pickBanner,
              icon: const Icon(Icons.image_rounded, size: 18),
              label: Text(_banner.isEmpty ? 'Adicionar banner' : 'Trocar banner'),
            ),
            if (_banner.isNotEmpty)
              TextButton(onPressed: _busy ? null : () => setState(() => _banner = ''), child: const Text('Remover')),
          ]),
          TextField(controller: _link, style: imobText(14), decoration: imobInput(context, 'Link do banner (opcional)', hint: 'https://')),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Mostrar a equipe no site', style: imobText(14)),
              subtitle: Text('Publica o nome dos corretores ativos.', style: imobText(12, color: context.imob.textSec)),
              value: _team,
              onChanged: (v) => setState(() => _team = v),
            ),
          ),
          TextField(
            controller: _redirects,
            style: imobText(13),
            minLines: 3,
            maxLines: 8,
            decoration: imobInput(context, 'Links do site antigo', hint: '/imovel.php?id=12 -> /casa-no-centro'),
          ),
          const SizedBox(height: 6),
          Text('Um por linha. Vale só no domínio próprio.', style: imobText(11.5, color: context.imob.textSec)),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Aguarde…' : 'Salvar')),
          ),
        ]),
      );
}

class _PostForm extends ConsumerStatefulWidget {
  final ImobPost? post;
  const _PostForm({this.post});

  @override
  ConsumerState<_PostForm> createState() => _PostFormState();
}

class _PostFormState extends ConsumerState<_PostForm> {
  late final _title = TextEditingController(text: widget.post?.title);
  late final _excerpt = TextEditingController(text: widget.post?.excerpt);
  late final _body = TextEditingController(text: widget.post?.body);
  late String _kind = widget.post?.kind ?? 'post';
  late String _cover = widget.post?.coverUrl ?? '';
  late bool _published = widget.post?.published ?? false;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _excerpt.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) imobSnack(context, _error(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickCover() => _run(() async {
        final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2000, imageQuality: 82);
        if (file == null || !mounted) return;
        final url = await ref.read(imobGrowthRepositoryProvider).uploadImage(await file.readAsBytes(), file.name);
        if (mounted) setState(() => _cover = url);
      });

  Future<void> _save() => _run(() async {
        await ref.read(imobContentRepositoryProvider).savePost({
          'id': ?widget.post?.id,
          'kind': _kind,
          'title': _title.text,
          'excerpt': _excerpt.text,
          'body': _body.text,
          'coverUrl': _cover,
          'published': _published,
        });
        if (mounted) Navigator.pop(context, true);
      });

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir este texto?'),
        content: const Text('Ele sai do site e não dá para recuperar.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await ref.read(imobContentRepositoryProvider).deletePost(widget.post!.id);
      if (mounted) Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'post', label: Text('Artigo')),
            ButtonSegment(value: 'launch', label: Text('Lançamento')),
          ],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 10),
        TextField(controller: _title, style: imobText(14), decoration: imobInput(context, 'Título')),
        const SizedBox(height: 10),
        TextField(controller: _excerpt, style: imobText(14), decoration: imobInput(context, 'Resumo curto (opcional)')),
        const SizedBox(height: 10),
        TextField(controller: _body, style: imobText(14), decoration: imobInput(context, 'Texto'), minLines: 6, maxLines: 14),
        const SizedBox(height: 6),
        Text('Use ## para subtítulo, - para lista e [texto](https://...) para link.',
            style: imobText(11.5, color: context.imob.textSec)),
        TextButton.icon(
          onPressed: _busy ? null : _pickCover,
          icon: const Icon(Icons.image_rounded, size: 18),
          label: Text(_cover.isEmpty ? 'Adicionar foto de capa' : 'Trocar foto de capa'),
        ),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Publicado no site', style: imobText(14)),
            value: _published,
            onChanged: (v) => setState(() => _published = v),
          ),
        ),
        Row(children: [
          if (widget.post != null) TextButton(onPressed: _busy ? null : _delete, child: const Text('Excluir')),
          const Spacer(),
          FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Aguarde…' : 'Salvar')),
        ]),
      ]);
}
