import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flow_os/core/screens/screen_access.dart';
import'package:flow_os/features/imobgrowth/data/imob_ai.dart';
import 'package:flow_os/features/imobgrowth/data/imob_content.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

String _error(Object e) => '$e'.replaceFirst('Exception: ', '');

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.imob.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(child: child),
        ),
      ),
    );

/// Legenda de Instagram ou rascunho de artigo a partir de um imóvel salvo.
Future<void> showImobPostSheet(BuildContext context, {required String propertyId, String? coverUrl}) =>
    _sheet<void>(context, _PostSheet(propertyId: propertyId, coverUrl: coverUrl));

/// Campos do cadastro lidos de texto, áudio, foto ou PDF. Nulo se o corretor desistir.
Future<Map<String, dynamic>?> showImobFillSheet(BuildContext context) =>
    _sheet<Map<String, dynamic>>(context, const _FillSheet());

class _PostSheet extends ConsumerStatefulWidget {
  final String propertyId;
  final String? coverUrl;
  const _PostSheet({required this.propertyId, this.coverUrl});

  @override
  ConsumerState<_PostSheet> createState() => _PostSheetState();
}

class _PostSheetState extends ConsumerState<_PostSheet> {
  final _caption = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } catch (e) {
      _message = _error(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _instagram() => _run(() async {
        final out = await ref.read(imobAiRepositoryProvider).post(widget.propertyId, 'instagram');
        if (mounted) _caption.text = '${out['caption']}';
      });

  Future<void> _blog() => _run(() async {
        final out = await ref.read(imobAiRepositoryProvider).post(widget.propertyId, 'blog');
        await ref.read(imobContentRepositoryProvider).savePost({
          'kind': 'post',
          'title': out['title'],
          'excerpt': out['excerpt'],
          'body': out['body'],
          'coverUrl': widget.coverUrl ?? '',
          'published': false,
        });
        ref.invalidate(imobPostsProvider);
        _message = 'Rascunho salvo no Blog. Revise antes de publicar.';
      });

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Gerar post', style: imobText(17, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Usa os dados já salvos do imóvel. Nada é publicado sozinho.', style: imobText(12, color: context.imob.textSec)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
            onPressed: _busy ? null : _instagram,
            icon: const Icon(Icons.photo_camera_rounded, size: 18),
            label: const Text('Legenda para Instagram'),
          ),
          if (ref.watch(screenGateProvider)('/imobgrowth/conteudo')) OutlinedButton.icon(
            onPressed: _busy ? null : _blog,
            icon: const Icon(Icons.article_rounded, size: 18),
            label: const Text('Artigo do blog (rascunho)'),
          ),
        ]),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
        if (_message != null)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!, style: imobText(13))),
        if (_caption.text.isNotEmpty) ...[
          const SizedBox(height: 12),
          TextField(controller: _caption, style: imobText(14), minLines: 5, maxLines: 12, decoration: imobInput(context, 'Legenda')),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _caption.text));
                if (mounted) setState(() => _message = 'Legenda copiada.');
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copiar'),
            ),
            TextButton.icon(
              onPressed: () => SharePlus.instance.share(ShareParams(text: _caption.text)),
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('Compartilhar'),
            ),
          ]),
        ],
      ]);
}

const _mimeTypes = {
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'aac': 'audio/aac',
  'ogg': 'audio/ogg',
  'opus': 'audio/ogg',
  'wav': 'audio/wav',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'pdf': 'application/pdf',
};

class _FillSheet extends ConsumerStatefulWidget {
  const _FillSheet();

  @override
  ConsumerState<_FillSheet> createState() => _FillSheetState();
}

class _FillSheetState extends ConsumerState<_FillSheet> {
  static const _maxBytes = 7 * 1024 * 1024;

  final _text = TextEditingController();
  Uint8List? _bytes;
  String? _fileName;
  String? _mimeType;
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: _mimeTypes.keys.toList());
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final mime = _mimeTypes[file.name.split('.').last.toLowerCase()];
      if (!mounted) return;
      setState(() {
        if (mime == null || bytes.length > _maxBytes) {
          _message = 'Envie áudio, foto ou PDF de até 7 MB.';
          return;
        }
        _bytes = bytes;
        _fileName = file.name;
        _mimeType = mime;
        _message = null;
      });
    } catch (e) {
      if (mounted) setState(() => _message = _error(e));
    }
  }

  Future<void> _fill() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final bytes = _bytes;
      final fields = await ref.read(imobAiRepositoryProvider).parseProperty(
            text: _text.text.trim(),
            fileBase64: bytes == null ? null : base64Encode(bytes),
            mimeType: _mimeType,
          );
      if (mounted) Navigator.pop(context, fields);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = _error(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Preencher com IA', style: imobText(17, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Escreva, dite pelo microfone do teclado ou anexe um áudio, foto ou PDF (anúncio ou matrícula). Só os campos vazios são preenchidos.',
            style: imobText(12, color: context.imob.textSec)),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          style: imobText(14),
          minLines: 3,
          maxLines: 8,
          decoration: imobInput(context, 'Sobre o imóvel', hint: 'Casa no centro, 3 quartos, 2 vagas, 350 mil'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : _attach,
          icon: const Icon(Icons.attach_file_rounded, size: 18),
          label: Text(_fileName ?? 'Anexar arquivo', overflow: TextOverflow.ellipsis),
        ),
        if (_message != null)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(_message!, style: imobText(13, color: context.imob.danger))),
        const SizedBox(height: 12),
        FilledButton(onPressed: _busy ? null : _fill, child: Text(_busy ? 'Lendo…' : 'Preencher')),
      ]);
}
