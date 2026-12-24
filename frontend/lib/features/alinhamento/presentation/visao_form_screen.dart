import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/alinhamento_repository.dart';
import '../data/visao.dart';
import 'alinhamento_theme.dart';
import 'vision_board_screen.dart' show confirmarExclusao;
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Cadastro/edição de uma visão. Sem [visaoId] = nova visão.
class VisaoFormScreen extends ConsumerWidget {
  final String? visaoId;
  final TipoVisao tipoInicial;

  /// Pilar pré-selecionado (nova visão criada a partir de um pilar).
  final String? pillarIdInicial;

  /// Grande sonho pré-selecionado (visão criada a partir de um sonho).
  final String? dreamIdInicial;
  const VisaoFormScreen({
    super.key,
    this.visaoId,
    this.tipoInicial = TipoVisao.idPessoal,
    this.pillarIdInicial,
    this.dreamIdInicial,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (visaoId == null) {
      return _VisaoForm(tipoInicial: tipoInicial, pillarIdInicial: pillarIdInicial, dreamIdInicial: dreamIdInicial);
    }
    final visao = ref.watch(visaoProvider(visaoId!));
    return visao.when(
      loading: () => const Scaffold(
        backgroundColor: kAlnBackground,
        body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: kAlnBackground,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: FlowErrorView(error: e, onRetry: () => ref.invalidate(visaoProvider(visaoId!))),
      ),
      data: (d) => _VisaoForm(visao: d.visao, tipoInicial: d.visao.tipo),
    );
  }
}

class _VisaoForm extends ConsumerStatefulWidget {
  final Visao? visao;
  final TipoVisao tipoInicial;
  final String? pillarIdInicial;
  final String? dreamIdInicial;
  const _VisaoForm({this.visao, required this.tipoInicial, this.pillarIdInicial, this.dreamIdInicial});

  @override
  ConsumerState<_VisaoForm> createState() => _VisaoFormState();
}

class _ItemImagem {
  String? storageId;
  String? url;
  Uint8List? bytes;
  String? nome;
  bool enviando;

  _ItemImagem({
    this.storageId,
    this.url,
    this.bytes,
    this.nome,
    this.enviando = false,
  });
}

class _VisaoFormState extends ConsumerState<_VisaoForm> {
  late final _titulo = TextEditingController(text: widget.visao?.titulo);
  late final _descricao = TextEditingController(text: widget.visao?.descricaoVivida);
  late TipoVisao _tipo = widget.tipoInicial;
  late String? _pillarId = widget.visao?.pillarId ?? widget.pillarIdInicial;
  late String? _dreamId = widget.visao?.dreamId ?? widget.dreamIdInicial;
  late String? _visaoInfinitaId = widget.visao?.visaoInfinitaId;
  late PrioridadeSonho? _prioridade = widget.visao?.prioridade;
  late final _categoria = TextEditingController(text: widget.visao?.categoria);
  late final _objetivo = TextEditingController(text: widget.visao?.objetivoEssencial);
  late final _paraQuem = TextEditingController(text: widget.visao?.paraQuem);
  late final _contribuicao = TextEditingController(text: widget.visao?.contribuicaoInfinita);

  bool get _sonho => _tipo == TipoVisao.grandeSonho;
  late bool _ativa = widget.visao?.ativa ?? true;
  late DateTime _dataInsight = widget.visao?.dataInsight ?? DateTime.now();
  late DateTime? _dataAlvo = widget.visao?.dataAlvo;
  late DateTime? _dataConquista = widget.visao?.dataConquista;
  bool _salvando = false;
  late String? _icone = widget.visao?.icone;
  final List<_ItemImagem> _imagens = [];

  bool get _editando => widget.visao != null;

  @override
  void initState() {
    super.initState();
    if (widget.visao != null) {
      final v = widget.visao!;
      final ids = List<String>.from(v.galeriaStorageIds);
      if (v.capaStorageId != null && !ids.contains(v.capaStorageId)) {
        ids.insert(0, v.capaStorageId!);
      }
      final urls = List<String>.from(v.imagensUrls);
      if (v.capaUrl != null && !urls.contains(v.capaUrl)) {
        urls.insert(0, v.capaUrl!);
      }
      if (ids.isNotEmpty) {
        for (var i = 0; i < ids.length; i++) {
          final id = ids[i];
          final url = i < urls.length ? urls[i] : null;
          _imagens.add(_ItemImagem(storageId: id, url: url));
        }
      } else if (urls.isNotEmpty) {
        for (final u in urls) {
          _imagens.add(_ItemImagem(url: u));
        }
      }
    }
  }

  @override
  void dispose() {
    _titulo.dispose();
    _descricao.dispose();
    _categoria.dispose();
    _objetivo.dispose();
    _paraQuem.dispose();
    _contribuicao.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDate(DateTime? inicial, {DateTime? first, DateTime? last}) {
    final now = DateTime.now();
    final lastDate = last ?? DateTime(now.year + 30);
    final firstDate = first ?? DateTime(1950);
    var initial = inicial ?? now;
    if (initial.isAfter(lastDate)) initial = lastDate;
    if (initial.isBefore(firstDate)) initial = firstDate;
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      locale: const Locale('pt', 'BR'),
    );
  }

  Future<void> _pickImagens() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;

      for (final file in files) {
        final bytes = await file.readAsBytes();
        final item = _ItemImagem(bytes: bytes, nome: file.name, enviando: true);
        setState(() => _imagens.add(item));

        try {
          final storageId = await ref.read(alinhamentoRepositoryProvider).uploadImagem(bytes, file.name);
          if (mounted) {
            setState(() {
              item.storageId = storageId;
              item.enviando = false;
            });
          }
        } catch (e) {
          if (mounted) {
            setState(() => _imagens.remove(item));
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao enviar imagem ${file.name}: $e')));
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao selecionar arquivos: $e')));
      }
    }
  }

  void _removerImagem(int index) {
    if (index >= 0 && index < _imagens.length) {
      setState(() => _imagens.removeAt(index));
    }
  }

  void _definirComoCapa(int index) {
    if (index > 0 && index < _imagens.length) {
      setState(() {
        final item = _imagens.removeAt(index);
        _imagens.insert(0, item);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⭐ Imagem definida como capa principal!'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _pickIcone() async {
    final escolhido = await showIconePicker(context, atual: _icone);
    if (escolhido != null) setState(() => _icone = escolhido.isEmpty ? null : escolhido);
  }

  Future<void> _salvar() async {
    if (_imagens.any((i) => i.enviando)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Aguarde o envio das imagens terminar.')));
      return;
    }
    if (_titulo.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Descreva a visão.')));
      return;
    }
    setState(() => _salvando = true);
    final storageIds = _imagens.map((i) => i.storageId).whereType<String>().toList();
    final capaStorageId = storageIds.isNotEmpty ? storageIds.first : null;

    final data = {
      'titulo': _titulo.text.trim(),
      'descricaoVivida': _descricao.text.trim(),
      'tipo': _tipo.api,
      'pillarId': _pillarId,
      'dreamId': _sonho ? null : _dreamId,
      if (_sonho) ...{
        'prioridade': _prioridade?.api,
        'categoria': _categoria.text.trim(),
        'objetivoEssencial': _objetivo.text.trim(),
        'paraQuem': _paraQuem.text.trim(),
        'contribuicaoInfinita': _contribuicao.text.trim(),
        if (_sonho) 'visaoInfinitaId': _visaoInfinitaId,
      },
      'ativa': _ativa,
      'dataInsight': toApiDate(_dataInsight),
      'dataAlvo': _dataAlvo == null ? null : toApiDate(_dataAlvo!),
      'dataConquista': _dataConquista == null ? null : toApiDate(_dataConquista!),
      'icone': _icone,
      'capaStorageId': capaStorageId,
      'galeriaStorageIds': storageIds,
    };
    try {
      final repo = ref.read(alinhamentoRepositoryProvider);
      if (_editando) {
        await repo.updateVisao(widget.visao!.id, data);
      } else {
        await repo.createVisao(data);
      }
      ref.invalidate(visionBoardProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _excluir() async {
    if (!await confirmarExclusao(context, widget.visao!.titulo)) return;
    await ref.read(alinhamentoRepositoryProvider).removeVisao(widget.visao!.id);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final hoje = DateTime.now();
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(_editando ? 'Editar visão' : 'Nova visão', style: alnText(17, weight: FontWeight.w800)),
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
            capaBytes: _imagens.isNotEmpty ? _imagens.first.bytes : null,
            capaUrl: _imagens.isNotEmpty ? _imagens.first.url : null,
            enviando: _imagens.isNotEmpty && _imagens.first.enviando,
            onPickCapa: _pickImagens,
            onRemoveCapa: () {
              if (_imagens.isNotEmpty) _removerImagem(0);
            },
            onPickIcone: _pickIcone,
          ),
          const SizedBox(height: 12),
          _GaleriaVisionBoardEditor(
            imagens: _imagens,
            onAddImagens: _pickImagens,
            onRemoveImagem: _removerImagem,
            onSetCapa: _definirComoCapa,
          ),
          const SizedBox(height: 16),
          _Label('Tipo'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in TipoVisao.values)
                ChoiceChip(
                  selected: _tipo == t,
                  onSelected: (_) => setState(() => _tipo = t),
                  avatar: Icon(tipoIcon(t), size: 16, color: _tipo == t ? Colors.white : tipoColor(t)),
                  label: Text(t.label),
                  labelStyle: alnText(13, weight: FontWeight.w600, color: _tipo == t ? Colors.white : kAlnTextSec),
                  selectedColor: tipoColor(t).withValues(alpha: 0.35),
                  backgroundColor: kAlnSurface,
                  side: BorderSide(color: _tipo == t ? tipoColor(t) : kAlnBorder),
                  showCheckmark: false,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_tipo.descricao, style: alnText(12, color: kAlnTextSec)),
          ),
          _Label(_sonho ? 'Grande sonho' : 'Visão — como quero ser'),
          _Field(
            controller: _titulo,
            hint: _sonho ? 'Ex: Lançar meu primeiro livro' : 'Ex: Sou uma pessoa saudável, com energia todos os dias',
          ),
          if (_sonho) ...[
            _Label('Prioridade'),
            Wrap(
              spacing: 8,
              children: [
                for (final p in PrioridadeSonho.values)
                  ChoiceChip(
                    selected: _prioridade == p,
                    onSelected: (sel) => setState(() => _prioridade = sel ? p : null),
                    label: Text('${p.emoji} ${p.label}'),
                    labelStyle: alnText(
                      12.5,
                      weight: FontWeight.w600,
                      color: _prioridade == p ? Colors.white : kAlnTextSec,
                    ),
                    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                    backgroundColor: kAlnSurface,
                    side: BorderSide(color: _prioridade == p ? kAlnPrimary : kAlnBorder),
                    showCheckmark: false,
                  ),
              ],
            ),
            _Label('Categoria'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in kCategoriasSonho)
                  ChoiceChip(
                    selected: _categoria.text == c,
                    onSelected: (sel) => setState(() => _categoria.text = sel ? c : ''),
                    label: Text(c),
                    labelStyle: alnText(
                      12,
                      weight: FontWeight.w600,
                      color: _categoria.text == c ? Colors.white : kAlnTextSec,
                    ),
                    selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                    backgroundColor: kAlnSurface,
                    side: BorderSide(color: _categoria.text == c ? kAlnPrimary : kAlnBorder),
                    showCheckmark: false,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _Field(controller: _categoria, hint: 'Ou escreva outra categoria'),
            _Label('Objetivo essencial'),
            _Field(
              controller: _objetivo,
              hint:
                  'Concreto e inspirador, mensurável e significativo. Ex: Publicar um romance de 300 páginas até dez/2027.',
              maxLines: 4,
            ),
            _Label('Para quem isso importa?'),
            _Field(
              controller: _paraQuem,
              hint: 'Quem ganha quando você conquistar? Família, filhos, clientes, comunidade…',
              maxLines: 2,
            ),
            _Label('Qual Visão Infinita este sonho serve? 👁️'),
            Builder(
              builder: (context) {
                final vis = ref.watch(visoesInfinitasProvider).value?.visoes ?? const [];
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final v in vis)
                      ChoiceChip(
                        selected: _visaoInfinitaId == v.id,
                        onSelected: (s) => setState(() => _visaoInfinitaId = s ? v.id : null),
                        label: Text('${v.emoji} ${v.titulo}'),
                        showCheckmark: false,
                      ),
                  ],
                );
              },
            ),
            _Label('Como este sonho serve a ela? (passo finito de uma visão infinita)'),
            _Field(
              controller: _contribuicao,
              hint: 'O sonho é finito; a causa maior não. Que passo da sua visão infinita este sonho realiza?',
              maxLines: 3,
            ),
          ],
          _Label(_sonho ? 'Qual a imagem que vem à sua cabeça ao conquistar esse objetivo?' : 'Descrição vívida'),
          _Field(
            controller: _descricao,
            hint: _sonho
                ? 'Descreva a cena: onde você está, quem está com você, o que sente no momento da conquista.'
                : 'Descreva no presente, com detalhes: o que você vê, sente e vive quando essa visão é real.',
            maxLines: 6,
          ),
          if (!_sonho) _SonhoSelector(value: _dreamId, onChanged: (v) => setState(() => _dreamId = v)),
          _Label('Pilar da vida significativa'),
          ref
              .watch(pilaresProvider)
              .when(
                loading: () => const LinearProgressIndicator(color: kAlnPrimary, backgroundColor: kAlnBorder),
                error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(pilaresProvider), compact: true),
                data: (dados) => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in dados.pilares)
                      ChoiceChip(
                        selected: _pillarId == r.pilar.id,
                        onSelected: (sel) => setState(() => _pillarId = sel ? r.pilar.id : null),
                        avatar: Text(r.pilar.icone ?? '🏛️'),
                        label: Text(r.pilar.titulo),
                        labelStyle: alnText(
                          12.5,
                          weight: FontWeight.w600,
                          color: _pillarId == r.pilar.id ? Colors.white : kAlnTextSec,
                        ),
                        selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                        backgroundColor: kAlnSurface,
                        side: BorderSide(color: _pillarId == r.pilar.id ? kAlnPrimary : kAlnBorder),
                        showCheckmark: false,
                      ),
                  ],
                ),
              ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kAlnBorder),
            ),
            child: SwitchListTile(
              value: _ativa,
              onChanged: (v) => setState(() => _ativa = v),
              activeThumbColor: kAlnPrimary,
              title: Text('Visão ativa', style: alnText(14, weight: FontWeight.w600)),
              subtitle: Text(
                _ativa ? 'Faz parte da sua jornada atual' : 'Pausada — fica guardada, sem cobrar prazo',
                style: alnText(12, color: kAlnTextSec),
              ),
            ),
          ),
          _Label('Datas da jornada'),
          _DateTile(
            icon: Icons.lightbulb_rounded,
            label: 'Data de insight',
            value: _dataInsight,
            onTap: () async {
              final d = await _pickDate(_dataInsight, last: hoje);
              if (d != null) setState(() => _dataInsight = d);
            },
          ),
          const SizedBox(height: 8),
          _DateTile(
            icon: Icons.flag_rounded,
            label: 'Data alvo',
            value: _dataAlvo,
            onClear: () => setState(() => _dataAlvo = null),
            onTap: () async {
              final d = await _pickDate(
                _dataAlvo ?? DateTime(hoje.year + 1, hoje.month, hoje.day),
                first: _dataInsight,
              );
              if (d != null) setState(() => _dataAlvo = d);
            },
          ),
          const SizedBox(height: 8),
          _DateTile(
            icon: Icons.emoji_events_rounded,
            label: 'Data de conquista',
            value: _dataConquista,
            onClear: () => setState(() => _dataConquista = null),
            onTap: () async {
              final d = await _pickDate(_dataConquista, first: _dataInsight, last: hoje);
              if (d != null) setState(() => _dataConquista = d);
            },
          ),
          if (widget.visao != null) ...[
            const SizedBox(height: 18),
            Text(
              jornadaLabel(widget.visao!),
              style: alnText(12.5, weight: FontWeight.w600, color: statusColor(widget.visao!.statusJornada)),
            ),
          ],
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
                      _editando ? 'Salvar alterações' : 'Adicionar ao vision board',
                      style: alnText(15, weight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      text.toUpperCase(),
      style: alnText(10.5, weight: FontWeight.w800, color: kAlnPrimary, spacing: 1.2),
    ),
  );
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final int maxLines;
  const _Field({required this.controller, required this.hint, this.maxLines = 2});

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    minLines: 1,
    maxLines: maxLines,
    textCapitalization: TextCapitalization.sentences,
    style: alnText(14),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: alnText(13, color: const Color(0xFF6B7280)),
      filled: true,
      fillColor: kAlnSurface,
      contentPadding: const EdgeInsets.all(14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: kAlnBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: kAlnPrimary),
      ),
    ),
  );
}

class _DateTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  const _DateTile({required this.icon, required this.label, required this.value, required this.onTap, this.onClear});

  @override
  Widget build(BuildContext context) => Material(
    color: kAlnSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: kAlnBorder),
    ),
    child: ListTile(
      onTap: onTap,
      leading: Icon(icon, color: kAlnGold, size: 20),
      title: Text(label, style: alnText(13, color: kAlnTextSec)),
      subtitle: Text(
        value == null ? 'Não definida' : dataLonga(value!),
        style: alnText(14.5, weight: FontWeight.w700, color: value == null ? const Color(0xFF6B7280) : Colors.white),
      ),
      trailing: value != null && onClear != null
          ? IconButton(
              icon: const Icon(Icons.close_rounded, color: kAlnTextSec, size: 18),
              onPressed: onClear,
            )
          : null,
    ),
  );
}

/// Capa (imagem larga) + ícone sobreposto, como no topo de uma página do Notion.
class AlnCapaEIcone extends StatelessWidget {
  final String? icone;
  final Uint8List? capaBytes;
  final String? capaUrl;
  final bool enviando;
  final VoidCallback onPickCapa;
  final VoidCallback onRemoveCapa;
  final VoidCallback onPickIcone;

  const AlnCapaEIcone({
    super.key,
    required this.icone,
    required this.capaBytes,
    required this.capaUrl,
    required this.enviando,
    required this.onPickCapa,
    required this.onRemoveCapa,
    required this.onPickIcone,
  });

  @override
  Widget build(BuildContext context) {
    final temCapa = capaBytes != null || capaUrl != null;
    return SizedBox(
      height: 200,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            bottom: 36,
            child: Material(
              color: kAlnSurface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: kAlnBorder),
              ),
              child: InkWell(
                onTap: enviando ? null : onPickCapa,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (capaBytes != null)
                      Image.memory(capaBytes!, fit: BoxFit.cover)
                    else if (capaUrl != null)
                      Image.network(
                        capaUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: kAlnTextSec),
                      )
                    else
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_photo_alternate_outlined, color: kAlnTextSec),
                          const SizedBox(height: 6),
                          Text('Adicionar imagem de capa', style: alnText(12.5, color: kAlnTextSec)),
                        ],
                      ),
                    if (enviando)
                      Container(
                        color: Colors.black45,
                        child: const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
                      ),
                    if (temCapa && !enviando)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IconButton.filledTonal(
                          tooltip: 'Remover capa',
                          style: IconButton.styleFrom(backgroundColor: Colors.black54),
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                          onPressed: onRemoveCapa,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 0,
            child: Material(
              color: kAlnSurfaceAlt,
              shape: const CircleBorder(side: BorderSide(color: kAlnBorder, width: 2)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPickIcone,
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Center(
                    child: icone == null
                        ? const Icon(Icons.add_reaction_outlined, color: kAlnTextSec, size: 28)
                        : Text(icone!, style: const TextStyle(fontSize: 36)),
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

/// Bottom sheet de escolha do ícone. Retorna '' para remover, null se cancelar.
Future<String?> showIconePicker(BuildContext context, {String? atual}) {
  final custom = TextEditingController(text: atual);
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: kAlnSurfaceAlt,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Ícone da visão', style: alnText(16, weight: FontWeight.w800)),
              ),
              if (atual != null) TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Remover')),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in kIconesSugeridos)
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.pop(ctx, e),
                  child: Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: e == atual ? kAlnPrimary.withValues(alpha: 0.3) : kAlnSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 24)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Ou digite/cole qualquer emoji', style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: custom,
                  style: const TextStyle(fontSize: 22),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: kAlnSurface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                onPressed: () => Navigator.pop(ctx, custom.text.trim()),
                child: const Text('Usar'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Escolha do grande sonho ao qual a visão serve (vision board do sonho).
class _SonhoSelector extends ConsumerWidget {
  final String? value;
  final ValueChanged<String?> onChanged;
  const _SonhoSelector({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sonhos = (ref.watch(visionBoardProvider).valueOrNull?.visoes ?? const <Visao>[])
        .where((v) => v.tipo == TipoVisao.grandeSonho)
        .toList();
    if (sonhos.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label('Serve a um grande sonho'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final d in sonhos)
              ChoiceChip(
                selected: value == d.id,
                onSelected: (sel) => onChanged(sel ? d.id : null),
                avatar: Text(d.icone ?? '🚀'),
                label: Text(d.titulo, overflow: TextOverflow.ellipsis),
                labelStyle: alnText(12, weight: FontWeight.w600, color: value == d.id ? Colors.white : kAlnTextSec),
                selectedColor: kAlnPrimary.withValues(alpha: 0.35),
                backgroundColor: kAlnSurface,
                side: BorderSide(color: value == d.id ? kAlnPrimary : kAlnBorder),
                showCheckmark: false,
              ),
          ],
        ),
      ],
    );
  }
}

/// Editor e organizador da galeria de múltiplas imagens do Vision Board.
class _GaleriaVisionBoardEditor extends StatelessWidget {
  final List<_ItemImagem> imagens;
  final VoidCallback onAddImagens;
  final ValueChanged<int> onRemoveImagem;
  final ValueChanged<int> onSetCapa;

  const _GaleriaVisionBoardEditor({
    required this.imagens,
    required this.onAddImagens,
    required this.onRemoveImagem,
    required this.onSetCapa,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.collections_rounded, color: kAlnPrimary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Galeria do Vision Board (${imagens.length})',
                  style: alnText(14, weight: FontWeight.w700, color: Colors.white),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: onAddImagens,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                label: const Text('Adicionar fotos'),
                style: FilledButton.styleFrom(
                  backgroundColor: kAlnPrimary.withValues(alpha: 0.15),
                  foregroundColor: kAlnPrimary,
                  textStyle: alnText(12, weight: FontWeight.w700),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Adicione múltiplas fotos (interior, exterior, detalhes, estilo de vida). A 1ª é a capa de destaque.',
            style: alnText(11.5, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          if (imagens.isEmpty)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onAddImagens,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  color: kAlnSurfaceAlt.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: kAlnBorder, strokeAlign: BorderSide.strokeAlignCenter),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_photo_alternate_rounded, color: kAlnTextSec, size: 32),
                    const SizedBox(height: 8),
                    Text(
                      'Nenhuma imagem na galeria ainda',
                      style: alnText(13, weight: FontWeight.w600, color: Colors.white70),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Toque para selecionar uma ou várias fotos do seu computador/celular',
                      style: alnText(11.5, color: kAlnTextSec),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: imagens.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  if (idx == imagens.length) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onAddImagens,
                      child: Container(
                        width: 100,
                        height: 120,
                        decoration: BoxDecoration(
                          color: kAlnSurfaceAlt,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: kAlnBorder),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add_rounded, color: kAlnPrimary, size: 28),
                            const SizedBox(height: 4),
                            Text('Mais fotos', style: alnText(11, weight: FontWeight.w600, color: kAlnPrimary)),
                          ],
                        ),
                      ),
                    );
                  }

                  final item = imagens[idx];
                  final isCapa = idx == 0;

                  return Container(
                    width: 110,
                    height: 120,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCapa ? const Color(0xFFF59E0B) : kAlnBorder,
                        width: isCapa ? 2 : 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (item.bytes != null)
                          Image.memory(item.bytes!, fit: BoxFit.cover)
                        else if (item.url != null)
                          Image.network(
                            item.url!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_rounded, color: kAlnTextSec),
                          )
                        else
                          Container(color: kAlnSurfaceAlt),
                        if (item.enviando)
                          Container(
                            color: Colors.black54,
                            child: const Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2, color: kAlnPrimary),
                              ),
                            ),
                          ),
                        // Badge de Capa ou Botão de tornar capa
                        Positioned(
                          top: 6,
                          left: 6,
                          child: isCapa
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black87,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFFF59E0B), width: 0.8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 12),
                                      const SizedBox(width: 3),
                                      Text(
                                        'CAPA',
                                        style: alnText(9, weight: FontWeight.w800, color: const Color(0xFFF59E0B)),
                                      ),
                                    ],
                                  ),
                                )
                              : InkWell(
                                  onTap: () => onSetCapa(idx),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Virar capa',
                                      style: alnText(9, weight: FontWeight.w700, color: Colors.white),
                                    ),
                                  ),
                                ),
                        ),
                        // Botão de Excluir
                        Positioned(
                          top: 4,
                          right: 4,
                          child: InkWell(
                            onTap: () => onRemoveImagem(idx),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Color(0x99000000),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close_rounded, color: Colors.white, size: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
