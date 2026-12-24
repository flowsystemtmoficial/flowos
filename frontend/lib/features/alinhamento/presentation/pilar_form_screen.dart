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
import 'package:flow_os/core/widgets/flow_error_view.dart';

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
            body: FlowErrorView(error: e, onRetry: () => ref.invalidate(pilarProvider(pilarId!))),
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
        scrolledUnderElevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_editando ? 'Editar pilar' : 'Novo pilar', style: alnText(17, weight: FontWeight.w800)),
        actions: [
          if (_editando)
            IconButton(
              tooltip: 'Excluir pilar',
              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
              onPressed: _excluir,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                        const SizedBox(height: 20),
                        _SecaoForm(
                          icone: Icons.flag_rounded,
                          cor: kAlnPrimary,
                          titulo: 'Identidade',
                          subtitulo: 'Como este pilar se chama e o que o move.',
                          children: [
                            TextField(
                              controller: _titulo,
                              textCapitalization: TextCapitalization.sentences,
                              style: alnText(16, weight: FontWeight.w700),
                              decoration: alnInputDecoration(label: 'Pilar', hint: 'Ex: Bem-estar'),
                            ),
                            const SizedBox(height: 12),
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
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SecaoForm(
                          icone: Icons.favorite_rounded,
                          cor: kAlnGold,
                          titulo: 'Por que este pilar importa?',
                          subtitulo: 'Por que ele é tão importante de ser preservado em minha vida?',
                          children: [
                            TextField(
                              controller: _porque,
                              minLines: 4,
                              maxLines: 10,
                              textCapitalization: TextCapitalization.sentences,
                              style: alnText(14).copyWith(height: 1.5),
                              decoration: alnInputDecoration(hint: 'Coloque sua resposta aqui...'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SecaoForm(
                          icone: Icons.bolt_rounded,
                          cor: const Color(0xFF22B8CF),
                          titulo: 'Força interna',
                          subtitulo: 'Motivação intrínseca que este pilar alimenta.',
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final f in ForcaPilar.values)
                                  _Opcao(
                                    selecionado: _forca == f.api,
                                    emoji: f.emoji,
                                    texto: '${f.label} · ${f.pilar}',
                                    onTap: () => setState(() => _forca = _forca == f.api ? null : f.api),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SecaoForm(
                          icone: Icons.stacked_bar_chart_rounded,
                          cor: const Color(0xFFF472B6),
                          titulo: 'Pirâmide da Vida Produtiva',
                          subtitulo: 'Em que nível da pirâmide este pilar se encaixa.',
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final n in kNiveisPiramide)
                                  _Opcao(
                                    selecionado: _nivel == n.nivel,
                                    emoji: n.emoji,
                                    texto: '${n.nivel}. ${n.titulo}',
                                    onTap: () => setState(() => _nivel = _nivel == n.nivel ? null : n.nivel),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _SecaoForm(
                          icone: Icons.schedule_rounded,
                          cor: const Color(0xFF34D399),
                          titulo: 'Tempo-alvo semanal',
                          subtitulo:
                              'Define o "equilíbrio" do pilar: o tempo real da semana é comparado com este alvo.',
                          children: [
                            SizedBox(
                              width: 240,
                              child: TextField(
                                controller: _alvoHoras,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: alnText(15, weight: FontWeight.w700),
                                decoration: alnInputDecoration(label: 'Horas por semana', hint: 'Ex: 5').copyWith(
                                  suffixText: 'h / semana',
                                  suffixStyle: alnText(12.5, color: kAlnTextSec),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: kAlnBackground,
              border: Border(top: BorderSide(color: kAlnBorder)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Row(
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          foregroundColor: kAlnTextSec,
                          side: const BorderSide(color: kAlnBorder),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: _salvando ? null : () => context.pop(),
                        child: Text('Cancelar', style: alnText(14, weight: FontWeight.w700, color: kAlnTextSec)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 50),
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
                                  _editando ? 'Salvar alterações' : 'Criar pilar',
                                  style: alnText(15, weight: FontWeight.w700),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cartão de seção do formulário: cabeçalho com ícone colorido + conteúdo.
class _SecaoForm extends StatelessWidget {
  final IconData icone;
  final Color cor;
  final String titulo;
  final String? subtitulo;
  final List<Widget> children;
  const _SecaoForm({
    required this.icone,
    required this.cor,
    required this.titulo,
    required this.children,
    this.subtitulo,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: cor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
                child: Icon(icone, size: 18, color: cor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: alnText(14.5, weight: FontWeight.w800)),
                    if (subtitulo != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitulo!, style: alnText(12, color: kAlnTextSec).copyWith(height: 1.35)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

/// Opção selecionável (substitui o ChoiceChip): destaque roxo quando ativa.
class _Opcao extends StatelessWidget {
  final bool selecionado;
  final String emoji;
  final String texto;
  final VoidCallback onTap;
  const _Opcao({required this.selecionado, required this.emoji, required this.texto, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selecionado ? kAlnPrimary.withValues(alpha: 0.18) : kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selecionado ? kAlnPrimary : kAlnBorder, width: selecionado ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 15)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  texto,
                  style: alnText(
                    12.5,
                    weight: selecionado ? FontWeight.w700 : FontWeight.w600,
                    color: selecionado ? Colors.white : const Color(0xFFD1D5DB),
                  ),
                ),
              ),
              if (selecionado) ...[
                const SizedBox(width: 6),
                const Icon(Icons.check_circle_rounded, size: 15, color: kAlnPrimary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
