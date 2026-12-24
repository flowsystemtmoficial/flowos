import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/identidade.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'visao_form_screen.dart' show AlnCapaEIcone, showIconePicker;
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Cadastro/edição de um ID Pessoal (nome, descrição, ícone e capa).
class IdentidadeFormScreen extends ConsumerWidget {
  final String? identidadeId;
  const IdentidadeFormScreen({super.key, this.identidadeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (identidadeId == null) return const _Form();
    return ref
        .watch(identidadeProvider(identidadeId!))
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(identidadeProvider(identidadeId!))),
          ),
          data: (d) => _Form(identidade: d.identidade),
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final Identidade? identidade;
  const _Form({this.identidade});

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _titulo = TextEditingController(text: widget.identidade?.titulo);
  late final _descricao = TextEditingController(text: widget.identidade?.descricao);
  late String? _icone = widget.identidade?.icone;
  late String? _capaStorageId = widget.identidade?.capaStorageId;
  late String? _capaUrl = widget.identidade?.capaUrl;
  Uint8List? _capaBytes;
  bool _enviandoCapa = false;
  bool _salvando = false;

  bool get _editando => widget.identidade != null;

  @override
  void dispose() {
    _titulo.dispose();
    _descricao.dispose();
    super.dispose();
  }

  Future<void> _pickCapa() async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _capaBytes = bytes;
      _enviandoCapa = true;
    });
    try {
      final storageId = await ref.read(alinhamentoRepositoryProvider).uploadImagem(bytes, picked.name);
      if (mounted) setState(() => _capaStorageId = storageId);
    } catch (e) {
      if (mounted) {
        setState(() => _capaBytes = null);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar a imagem: $e')));
      }
    } finally {
      if (mounted) setState(() => _enviandoCapa = false);
    }
  }

  Future<void> _salvar() async {
    if (_enviandoCapa) return;
    if (_titulo.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome ao seu ID Pessoal.')));
      return;
    }
    setState(() => _salvando = true);
    final data = {
      'titulo': _titulo.text.trim(),
      'descricao': _descricao.text.trim(),
      'icone': _icone,
      'capaStorageId': _capaStorageId,
    };
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        await repo.updateIdentidade(widget.identidade!.id, data);
        if (mounted) context.pop();
      } else {
        final id = await repo.createIdentidade(data);
        if (mounted) context.pushReplacement('/alinhamento/ids/$id');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _excluir() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('Excluir ID Pessoal?', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'Metas, conquistas, habilidades, tarefas e anotações deste ID serão apagadas. '
          'As visões conectadas continuam no vision board.',
          style: alnText(14, color: kAlnTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir', style: TextStyle(color: Color(0xFFF87171))),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(alinhamentoRepositoryProvider).removeIdentidade(widget.identidade!.id);
    if (mounted) context.go('/alinhamento/ids');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_editando ? 'Editar ID Pessoal' : 'Novo ID Pessoal', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          if (_editando)
            IconButton(
              tooltip: 'Excluir',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: _excluir,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          AlnCapaEIcone(
            icone: _icone,
            capaBytes: _capaBytes,
            capaUrl: _capaUrl,
            enviando: _enviandoCapa,
            onPickCapa: _pickCapa,
            onRemoveCapa: () => setState(() {
              _capaStorageId = null;
              _capaUrl = null;
              _capaBytes = null;
            }),
            onPickIcone: () async {
              final e = await showIconePicker(context, atual: _icone);
              if (e != null) setState(() => _icone = e.isEmpty ? null : e);
            },
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _titulo,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(15),
            decoration: alnInputDecoration(label: 'Quem eu sou', hint: 'Ex: Serei um Escritor Inspirador'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _descricao,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(label: 'Descrição', hint: 'Como essa versão de você pensa, age e vive?'),
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: kAlnPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _salvando ? null : _salvar,
              child: _salvando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      _editando ? 'Salvar alterações' : 'Criar ID Pessoal',
                      style: alnText(15, weight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
