import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/pilar.dart';
import '../data/vida.dart' show kNiveisPiramide;
import '../data/significado.dart' show ForcaPilar;
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'visao_form_screen.dart' show AlnCapaEIcone, showIconePicker;

/// Cadastro/edição de um Pilar da Vida Significativa.
class PilarFormScreen extends ConsumerWidget {
  final String? pilarId;
  const PilarFormScreen({super.key, this.pilarId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pilarId == null) return const _Form();
    return ref
        .watch(pilarProvider(pilarId!))
        .when(
          loading: () => const Scaffold(
            backgroundColor: kAlnBackground,
            body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          ),
          error: (e, _) => Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(backgroundColor: Colors.transparent),
            body: Center(
              child: Text(e.toString(), style: alnText(14, color: kAlnTextSec)),
            ),
          ),
          data: (d) => _Form(pilar: d.pilar),
        );
  }
}

class _Form extends ConsumerStatefulWidget {
  final Pilar? pilar;
  const _Form({this.pilar});

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _titulo = TextEditingController(text: widget.pilar?.titulo);
  late final _motivacao = TextEditingController(text: widget.pilar?.motivacao);
  late final _porque = TextEditingController(text: widget.pilar?.porque);
  late final _alvoHoras = TextEditingController(text: _horas(widget.pilar?.metaSemanalMin));

  static String _horas(int? min) {
    if (min == null || min == 0) return '';
    final h = min / 60;
    return h == h.roundToDouble() ? h.toInt().toString() : h.toStringAsFixed(1).replaceAll('.', ',');
  }

  late String? _icone = widget.pilar?.icone;
  late int? _nivel = widget.pilar?.nivelPiramide;
  late String? _forca = widget.pilar?.forca;
  late String? _capaStorageId = widget.pilar?.capaStorageId;
  late String? _capaUrl = widget.pilar?.capaUrl;
  Uint8List? _capaBytes;
  bool _enviandoCapa = false;
  bool _salvando = false;

  bool get _editando => widget.pilar != null;

  @override
  void dispose() {
    _titulo.dispose();
    _motivacao.dispose();
    _porque.dispose();
    _alvoHoras.dispose();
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dê um nome ao pilar.')));
      return;
    }
    setState(() => _salvando = true);
    final data = {
      'titulo': _titulo.text.trim(),
      'icone': _icone,
      'nivelPiramide': _nivel,
      'forca': _forca,
      'capaStorageId': _capaStorageId,
      'motivacao': _motivacao.text.trim(),
      'porque': _porque.text.trim(),
      'metaSemanalMin': () {
        final h = double.tryParse(_alvoHoras.text.trim().replaceAll(',', '.'));
        return h == null || h <= 0 ? null : (h * 60).round();
      }(),
    };
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        await repo.updatePilar(widget.pilar!.id, data);
        if (mounted) context.pop();
      } else {
        final id = await repo.createPilar(data);
        if (mounted) context.pushReplacement('/alinhamento/pilares/$id');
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
        title: Text('Excluir pilar?', style: alnText(17, weight: FontWeight.w800)),
        content: Text(
          'Os tópicos deste pilar serão apagados. Visões, metas, habilidades e hábitos continuam existindo, '
          'apenas sem pilar.',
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
    await ref.read(alinhamentoRepositoryProvider).removePilar(widget.pilar!.id);
    if (mounted) context.go('/alinhamento/pilares');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_editando ? 'Editar pilar' : 'Novo pilar', style: alnText(17, weight: FontWeight.w800)),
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
            decoration: alnInputDecoration(label: 'Pilar', hint: 'Ex: Bem-estar'),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _motivacao,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(
              label: 'Motivação central',
              hint: 'Uma frase que resume por que você cuida deste pilar.',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _porque,
            minLines: 4,
            maxLines: 10,
            textCapitalization: TextCapitalization.sentences,
            style: alnText(14),
            decoration: alnInputDecoration(
              label: 'Por que esse pilar é tão importante de ser preservado em minha vida?',
              hint: 'Coloque sua resposta aqui...',
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Força interna (motivação intrínseca) que este pilar alimenta',
            style: alnText(13, weight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in ForcaPilar.values)
                ChoiceChip(
                  selected: _forca == f.api,
                  onSelected: (sel) => setState(() => _forca = sel ? f.api : null),
                  label: Text('${f.emoji} ${f.label} · ${f.pilar}'),
                  showCheckmark: false,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Nível na Pirâmide da Vida Produtiva', style: alnText(13, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in kNiveisPiramide)
                ChoiceChip(
                  selected: _nivel == n.nivel,
                  onSelected: (sel) => setState(() => _nivel = sel ? n.nivel : null),
                  label: Text('${n.emoji} ${n.nivel}. ${n.titulo}'),
                  showCheckmark: false,
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _alvoHoras,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: alnText(14),
            decoration: alnInputDecoration(
              label: 'Tempo-alvo semanal (horas)',
              hint: 'Ex: 5 — quanto do seu tempo este pilar merece por semana',
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'É o que define "equilíbrio" para este pilar: o tempo real da semana é comparado com este alvo.',
            style: alnText(12, color: kAlnTextSec),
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
                  : Text(_editando ? 'Salvar alterações' : 'Criar pilar', style: alnText(15, weight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
