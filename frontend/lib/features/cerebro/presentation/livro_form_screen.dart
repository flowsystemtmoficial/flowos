import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../alinhamento/presentation/aln_page_widgets.dart';
import '../data/cerebro_repository.dart';
import '../data/livro.dart';
import 'cerebro_theme.dart';

/// Sugestões iniciais de camada de aprendizado (somadas às que o usuário já usou).
const _camadasPadrao = ['Fundamento', 'Mentalidade', 'Técnica', 'Estratégia', 'Inspiração', 'Lazer'];

class LivroFormScreen extends ConsumerStatefulWidget {
  const LivroFormScreen({super.key, this.livroId});

  /// `null` = novo livro.
  final String? livroId;

  @override
  ConsumerState<LivroFormScreen> createState() => _LivroFormScreenState();
}

class _LivroFormScreenState extends ConsumerState<LivroFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titulo = TextEditingController();
  final _autor = TextEditingController();
  final _camada = TextEditingController();
  final _paginasLidas = TextEditingController();
  final _totalPaginas = TextEditingController();
  final _anoLeitura = TextEditingController();
  final _fonte = TextEditingController();
  final _link = TextEditingController();
  final _conta = TextEditingController();
  final _capaUrl = TextEditingController();

  StatusLeitura _status = StatusLeitura.queroLer;
  bool _favorito = false;
  DateTime? _dataInicio;
  DateTime? _dataTermino;
  int? _nota;
  List<String> _habilidades = [];
  List<String> _topicos = [];
  List<Frase> _frases = [];
  List<ArquivoLivro> _arquivos = [];

  SugestoesBiblioteca _sugestoes = const SugestoesBiblioteca();
  bool _carregando = false;
  bool _salvando = false;
  bool _enviandoArquivo = false;
  bool _enviandoCapa = false;
  bool _buscandoCapa = false;

  bool get _editando => widget.livroId != null;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() => _carregando = _editando);
    try {
      final repo = ref.read(cerebroRepositoryProvider);
      final results = await Future.wait([
        ref.read(bibliotecaProvider.future).then<Object?>((p) => p.sugestoes).catchError((_) => null),
        if (_editando) repo.getLivro(widget.livroId!),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is SugestoesBiblioteca) _sugestoes = results[0] as SugestoesBiblioteca;
        if (_editando) _preencher(results[1] as Livro);
      });
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _preencher(Livro l) {
    _titulo.text = l.titulo;
    _autor.text = l.autor ?? '';
    _camada.text = l.camadaAprendizado ?? '';
    _paginasLidas.text = l.paginasLidas > 0 ? '${l.paginasLidas}' : '';
    _totalPaginas.text = l.totalPaginas?.toString() ?? '';
    _anoLeitura.text = l.anoLeitura?.toString() ?? '';
    _fonte.text = l.fonteInspiracao ?? '';
    _link.text = l.link ?? '';
    _conta.text = l.conta ?? '';
    _capaUrl.text = l.capaUrl ?? '';
    _status = l.status;
    _favorito = l.favorito;
    _dataInicio = l.dataInicio;
    _dataTermino = l.dataTermino;
    _nota = l.nota;
    _habilidades = [...l.habilidades];
    _topicos = [...l.topicos];
    _frases = [...l.frases];
    _arquivos = [...l.arquivos];
  }

  @override
  void dispose() {
    for (final c in [_titulo, _autor, _camada, _paginasLidas, _totalPaginas, _anoLeitura, _fonte, _link, _conta, _capaUrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enviarFotoCapa() async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null) return;
    setState(() => _enviandoCapa = true);
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.length > 10 * 1024 * 1024) {
        throw Exception('Imagem maior que 10 MB.');
      }
      final repo = ref.read(cerebroRepositoryProvider);
      final storageId = await repo.uploadArquivo(bytes, picked.name);
      final url = await repo.arquivoUrl(storageId);
      if (!mounted) return;
      if (url != null) {
        setState(() => _capaUrl.text = url);
      }
    } catch (e) {
      if (mounted) showCerSnack(context, 'Falha ao enviar capa: ${erroAmigavel(e)}', erro: true);
    } finally {
      if (mounted) setState(() => _enviandoCapa = false);
    }
  }

  Future<void> _buscarCapaAuto() async {
    if (_titulo.text.trim().isEmpty) {
      showCerSnack(context, 'Informe o título do livro primeiro para buscar a capa.', erro: true);
      return;
    }
    setState(() => _buscandoCapa = true);
    try {
      final url = await buscarCapaAutomaticaLivro(_titulo.text, _autor.text);
      if (!mounted) return;
      if (url != null) {
        setState(() => _capaUrl.text = url);
        showCerSnack(context, '✨ Capa encontrada automaticamente!');
      } else {
        showCerSnack(context, 'Não encontramos uma capa automática para este título. Você pode enviar uma foto ou colar a URL.');
      }
    } finally {
      if (mounted) setState(() => _buscandoCapa = false);
    }
  }

  void _onStatus(StatusLeitura s) {
    setState(() {
      _status = s;
      final hoje = DateTime.now();
      if (s == StatusLeitura.lendo) _dataInicio ??= hoje;
      if (s == StatusLeitura.lido) {
        _dataTermino ??= hoje;
        if (_anoLeitura.text.isEmpty) _anoLeitura.text = '${_dataTermino!.year}';
        if (_totalPaginas.text.isNotEmpty) _paginasLidas.text = _totalPaginas.text;
      }
    });
  }

  Future<void> _escolherData({required bool inicio}) async {
    final atual = inicio ? _dataInicio : _dataTermino;
    final picked = await showDatePicker(
      context: context,
      initialDate: atual ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (picked == null) return;
    setState(() {
      if (inicio) {
        _dataInicio = picked;
      } else {
        _dataTermino = picked;
        if (_anoLeitura.text.isEmpty) _anoLeitura.text = '${picked.year}';
      }
    });
  }

  Future<void> _adicionarFrase([int? index]) async {
    final existente = index != null ? _frases[index] : null;
    final texto = TextEditingController(text: existente?.texto ?? '');
    final pagina = TextEditingController(text: existente?.pagina?.toString() ?? '');
    final frase = await showDialog<Frase>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCerSurfaceAlt,
        title: Text(existente == null ? 'Nova frase' : 'Editar frase', style: const TextStyle(color: Colors.white)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: texto,
                autofocus: true,
                minLines: 3,
                maxLines: 8,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Frase / citação'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pagina,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Página (opcional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
            onPressed: () {
              if (texto.text.trim().isEmpty) return;
              Navigator.pop(ctx, Frase(texto: texto.text.trim(), pagina: int.tryParse(pagina.text)));
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (frase == null) return;
    setState(() {
      if (index != null) {
        _frases[index] = frase;
      } else {
        _frases.add(frase);
      }
    });
  }

  Future<void> _adicionarArquivo() async {
    final picked = await FilePicker.pickFile(type: FileType.any);
    if (picked == null) return;
    setState(() => _enviandoArquivo = true);
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.length > 10 * 1024 * 1024) {
        throw Exception('Arquivo maior que 10 MB.');
      }
      final storageId = await ref.read(cerebroRepositoryProvider).uploadArquivo(bytes, picked.name);
      if (!mounted) return;
      setState(() => _arquivos.add(ArquivoLivro(
            storageId: storageId,
            nome: picked.name,
            mime: mimeFromFileName(picked.name),
            tamanho: bytes.length,
          )));
    } catch (e) {
      if (mounted) showCerSnack(context, 'Falha ao enviar o arquivo: ${erroAmigavel(e)}', erro: true);
    } finally {
      if (mounted) setState(() => _enviandoArquivo = false);
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    String? vazio(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

    final data = <String, dynamic>{
      'titulo': _titulo.text.trim(),
      'autor': vazio(_autor),
      'camadaAprendizado': vazio(_camada),
      'status': _status.api,
      'favorito': _favorito,
      'dataInicio': _dataInicio != null ? toApiDate(_dataInicio!) : null,
      'dataTermino': _dataTermino != null ? toApiDate(_dataTermino!) : null,
      'paginasLidas': int.tryParse(_paginasLidas.text) ?? 0,
      'totalPaginas': int.tryParse(_totalPaginas.text),
      'habilidades': _habilidades,
      'nota': _nota,
      'anoLeitura': int.tryParse(_anoLeitura.text),
      'fonteInspiracao': vazio(_fonte),
      'frases': _frases.map((f) => f.toJson()).toList(),
      'topicos': _topicos,
      'arquivos': _arquivos.map((a) => a.toJson()).toList(),
      'link': vazio(_link),
      'conta': vazio(_conta),
      'capaUrl': vazio(_capaUrl),
    };

    setState(() => _salvando = true);
    try {
      final repo = ref.read(cerebroRepositoryProvider);
      ref.invalidate(bibliotecaProvider);
      if (_editando) {
        await repo.updateLivro(widget.livroId!, data);
        ref.invalidate(livroProvider(widget.livroId!));
        ref.invalidate(bibliotecaProvider);
        if (mounted) context.pop();
      } else {
        final id = await repo.createLivro(data);
        ref.invalidate(bibliotecaProvider);
        if (mounted) context.pushReplacement('/cerebro/biblioteca/$id');
      }
    } catch (e) {
      if (mounted) showCerSnack(context, erroAmigavel(e), erro: true);
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final camadas = {..._camadasPadrao, ..._sugestoes.camadas}.toList();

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
        title: Text(_editando ? 'Editar livro' : 'Novo livro'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kCerPrimary),
              onPressed: _salvando || _carregando ? null : _salvar,
              child: _salvando
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Salvar'),
            ),
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator(color: kCerPrimary))
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
                children: [
                  AlnCentro(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ── Livro & Capa ─────────────────────────────────────
                        const SecaoTitulo('Livro & Capa', icon: Icons.menu_book_rounded),
                        CerCard(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LivroCapaWidget(
                                titulo: _titulo.text.trim().isEmpty ? 'Título do Livro' : _titulo.text.trim(),
                                autor: _autor.text.trim().isEmpty ? null : _autor.text.trim(),
                                capaUrl: _capaUrl.text.trim().isEmpty ? null : _capaUrl.text.trim(),
                                camada: _camada.text.trim().isEmpty ? null : _camada.text.trim(),
                                width: 92,
                                height: 136,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Foto de Capa do Livro',
                                      style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Envie uma imagem do seu computador, busque a capa oficial com 1 clique ou cole o link da imagem.',
                                      style: TextStyle(color: kCerTextSec, fontSize: 12),
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        FilledButton.tonalIcon(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: kCerPrimary.withValues(alpha: 0.22),
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: _enviandoCapa ? null : _enviarFotoCapa,
                                          icon: _enviandoCapa
                                              ? const SizedBox(
                                                  width: 14,
                                                  height: 14,
                                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                                )
                                              : const Icon(Icons.upload_file_rounded, size: 16),
                                          label: Text(_enviandoCapa ? 'Enviando...' : 'Enviar foto'),
                                        ),
                                        OutlinedButton.icon(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: const Color(0xFF38BDF8),
                                            side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.5)),
                                          ),
                                          onPressed: _buscandoCapa ? null : _buscarCapaAuto,
                                          icon: _buscandoCapa
                                              ? const SizedBox(
                                                  width: 14,
                                                  height: 14,
                                                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF38BDF8)),
                                                )
                                              : const Icon(Icons.auto_awesome_rounded, size: 16),
                                          label: Text(_buscandoCapa ? 'Buscando...' : 'Buscar capa automática'),
                                        ),
                                        if (_capaUrl.text.trim().isNotEmpty)
                                          TextButton.icon(
                                            onPressed: () => setState(() => _capaUrl.clear()),
                                            icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.redAccent),
                                            label: const Text('Remover', style: TextStyle(color: Colors.redAccent)),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    TextFormField(
                                      controller: _capaUrl,
                                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                      onChanged: (_) => setState(() {}),
                                      decoration: _inputDecoration('Ou cole a URL da imagem de capa (https://...)', icon: Icons.image_outlined),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _titulo,
                          style: const TextStyle(color: Colors.white),
                          onChanged: (_) => setState(() {}),
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _inputDecoration('Título *'),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o título' : null,
                        ),
                        const SizedBox(height: 12),
                        _AutoField(controller: _autor, label: 'Autor', opcoes: _sugestoes.autores),
                        const SizedBox(height: 12),
                        _AutoField(
                          controller: _conta,
                          label: 'Onde está este livro? (Conta Amazon, Kindle, Físico, PDF...)',
                          hint: 'Ex: Amazon (gabriel@...), Amazon Conta 2, Livro Físico...',
                          icon: Icons.shopping_bag_outlined,
                          opcoes: {...kContasSugeridasPadrao, ..._sugestoes.contas}.toList(),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: {...kContasSugeridasPadrao, ..._sugestoes.contas}
                              .map(
                                (c) => ActionChip(
                                  avatar: Icon(iconeContaLivro(c), size: 14, color: corContaLivro(c)),
                                  label: Text(c),
                                  onPressed: () => setState(() => _conta.text = c),
                                  backgroundColor: _conta.text == c
                                      ? corContaLivro(c).withValues(alpha: 0.25)
                                      : kCerSurface,
                                  side: BorderSide(
                                    color: _conta.text == c ? corContaLivro(c) : kCerBorder,
                                  ),
                                  labelStyle: const TextStyle(color: Colors.white70, fontSize: 12),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _link,
                          style: const TextStyle(color: Colors.white),
                          keyboardType: TextInputType.url,
                          decoration: _inputDecoration('Link (loja, resumo, PDF online...)', icon: Icons.link_rounded),
                        ),
                        const SizedBox(height: 28),

                  // ── Leitura ──────────────────────────────────────────
                  const SecaoTitulo('Leitura', icon: Icons.auto_stories_rounded),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: StatusLeitura.values
                        .map((s) => ChoiceChip(
                              avatar: Icon(statusIcon(s), size: 16, color: _status == s ? Colors.white : statusColor(s)),
                              label: Text(s.label),
                              selected: _status == s,
                              onSelected: (_) => _onStatus(s),
                              backgroundColor: kCerSurface,
                              selectedColor: statusColor(s).withValues(alpha: 0.35),
                              side: BorderSide(color: _status == s ? statusColor(s) : kCerBorder),
                              labelStyle: TextStyle(color: _status == s ? Colors.white : kCerTextSec),
                              showCheckmark: false,
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  _SwitchTile(
                    icon: Icons.favorite_rounded,
                    iconColor: kCerFavorito,
                    label: 'É um dos meus favoritos',
                    value: _favorito,
                    onChanged: (v) => setState(() => _favorito = v),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _DataField(
                          label: 'Data de início',
                          data: _dataInicio,
                          onTap: () => _escolherData(inicio: true),
                          onClear: () => setState(() => _dataInicio = null),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DataField(
                          label: 'Data de término',
                          data: _dataTermino,
                          onTap: () => _escolherData(inicio: false),
                          onClear: () => setState(() => _dataTermino = null),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _numeroField(_paginasLidas, 'Páginas lidas')),
                      const SizedBox(width: 12),
                      Expanded(child: _numeroField(_totalPaginas, 'Total de páginas')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _ProgressoPreview(paginasLidas: _paginasLidas, totalPaginas: _totalPaginas, lido: _status == StatusLeitura.lido),
                  const SizedBox(height: 12),
                  _numeroField(_anoLeitura, 'Ano alvo / Ano da leitura (ex: 2026, 2027)', maxLength: 4),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [2025, 2026, 2027, 2028]
                        .map(
                          (ano) => ActionChip(
                            avatar: const Icon(Icons.calendar_today_rounded, size: 13, color: Color(0xFF60A5FA)),
                            label: Text('Meta $ano'),
                            onPressed: () => setState(() => _anoLeitura.text = '$ano'),
                            backgroundColor: _anoLeitura.text.trim() == '$ano'
                                ? const Color(0xFF60A5FA).withValues(alpha: 0.25)
                                : kCerSurface,
                            side: BorderSide(
                              color: _anoLeitura.text.trim() == '$ano'
                                  ? const Color(0xFF60A5FA)
                                  : kCerBorder,
                            ),
                            labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 28),

                  // ── Aprendizado ──────────────────────────────────────
                  const SecaoTitulo('Aprendizado', icon: Icons.psychology_rounded),
                  TextFormField(
                    controller: _camada,
                    style: const TextStyle(color: Colors.white),
                    decoration: _inputDecoration('Camada de aprendizado', icon: Icons.layers_rounded),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: camadas
                        .map((c) => ActionChip(
                              label: Text(c),
                              onPressed: () => setState(() => _camada.text = c),
                              backgroundColor: _camada.text == c ? kCerPrimary.withValues(alpha: 0.3) : kCerSurface,
                              side: BorderSide(color: _camada.text == c ? kCerPrimary : kCerBorder),
                              labelStyle: const TextStyle(color: Colors.white70, fontSize: 12),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  _TagInput(
                    label: 'Habilidades que aprendi',
                    hint: 'Ex: Negociação, Hábitos...',
                    color: const Color(0xFF10B981),
                    values: _habilidades,
                    sugestoes: _sugestoes.habilidades,
                    onChanged: (v) => setState(() => _habilidades = v),
                  ),
                  const SizedBox(height: 16),
                  _TagInput(
                    label: 'Tópicos',
                    hint: 'Ex: Produtividade, Finanças...',
                    color: const Color(0xFF60A5FA),
                    values: _topicos,
                    sugestoes: _sugestoes.topicos,
                    onChanged: (v) => setState(() => _topicos = v),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text('Nota do livro', style: TextStyle(color: kCerTextSec)),
                      const Spacer(),
                      NotaEstrelas(nota: _nota, size: 28, onChanged: (n) => setState(() => _nota = n)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _AutoField(
                    controller: _fonte,
                    label: 'Fonte de inspiração para ler',
                    hint: 'Ex: indicação de um amigo, podcast, Instagram...',
                    icon: Icons.lightbulb_outline_rounded,
                    opcoes: _sugestoes.fontes,
                  ),
                  const SizedBox(height: 28),

                  // ── Frases ───────────────────────────────────────────
                  SecaoTitulo(
                    'Frases',
                    icon: Icons.format_quote_rounded,
                    trailing: TextButton.icon(
                      onPressed: () => _adicionarFrase(),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Adicionar'),
                      style: TextButton.styleFrom(foregroundColor: kCerPrimary),
                    ),
                  ),
                  if (_frases.isEmpty)
                    const Text('Nenhuma frase ainda.', style: TextStyle(color: kCerTextSec, fontSize: 13)),
                  ..._frases.asMap().entries.map((e) => Card(
                        color: kCerSurface,
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: () => _adicionarFrase(e.key),
                          title: Text('“${e.value.texto}”',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontStyle: FontStyle.italic)),
                          subtitle: e.value.pagina != null
                              ? Text('p. ${e.value.pagina}', style: const TextStyle(color: kCerTextSec))
                              : null,
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: kCerTextSec),
                            onPressed: () => setState(() => _frases.removeAt(e.key)),
                          ),
                        ),
                      )),
                  const SizedBox(height: 20),

                  // ── Arquivos ─────────────────────────────────────────
                  SecaoTitulo(
                    'Arquivos',
                    icon: Icons.attach_file_rounded,
                    trailing: _enviandoArquivo
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: SizedBox(
                                width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kCerPrimary)),
                          )
                        : TextButton.icon(
                            onPressed: _adicionarArquivo,
                            icon: const Icon(Icons.upload_file_rounded, size: 18),
                            label: const Text('Anexar'),
                            style: TextButton.styleFrom(foregroundColor: kCerPrimary),
                          ),
                  ),
                  if (_arquivos.isEmpty)
                    const Text('PDF, EPUB, resumos, imagens... (até 10 MB cada)',
                        style: TextStyle(color: kCerTextSec, fontSize: 13)),
                  ..._arquivos.asMap().entries.map((e) => Card(
                        color: kCerSurface,
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.insert_drive_file_rounded, color: kCerPrimary),
                          title: Text(e.value.nome,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white)),
                          trailing: IconButton(
                            icon: const Icon(Icons.close_rounded, color: kCerTextSec),
                            onPressed: () => setState(() => _arquivos.removeAt(e.key)),
                          ),
                        ),
                      )),
                    ],
                  ),
                ),
              ],
            ),
          ),
    );
  }

  Widget _numeroField(TextEditingController c, String label, {int? maxLength}) {
    return TextFormField(
      controller: c,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
      ],
      style: const TextStyle(color: Colors.white),
      decoration: _inputDecoration(label),
      onChanged: (_) => setState(() {}),
    );
  }
}

InputDecoration _inputDecoration(String label, {String? hint, IconData? icon}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: const TextStyle(color: kCerTextSec),
    hintStyle: TextStyle(color: kCerTextSec.withValues(alpha: 0.6), fontSize: 13),
    prefixIcon: icon != null ? Icon(icon, color: kCerTextSec, size: 20) : null,
    filled: true,
    fillColor: kCerSurface,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kCerBorder)),
    enabledBorder:
        OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kCerBorder)),
    focusedBorder:
        OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kCerPrimary)),
  );
}

class _ProgressoPreview extends StatelessWidget {
  const _ProgressoPreview({required this.paginasLidas, required this.totalPaginas, required this.lido});
  final TextEditingController paginasLidas;
  final TextEditingController totalPaginas;
  final bool lido;

  @override
  Widget build(BuildContext context) {
    final total = int.tryParse(totalPaginas.text) ?? 0;
    final lidas = int.tryParse(paginasLidas.text) ?? 0;
    final pct = lido ? 100 : (total > 0 ? ((lidas / total) * 100).round().clamp(0, 100) : 0);
    return Row(
      children: [
        Expanded(child: ProgressoBar(progresso: pct, height: 8)),
        const SizedBox(width: 10),
        Text('$pct%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final Color iconColor;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: kCerSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kCerBorder),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        activeThumbColor: iconColor,
        secondary: Icon(value ? icon : Icons.favorite_border_rounded, color: value ? iconColor : kCerTextSec),
        title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14)),
      ),
    );
  }
}

class _DataField extends StatelessWidget {
  const _DataField({required this.label, required this.data, required this.onTap, required this.onClear});
  final String label;
  final DateTime? data;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: InputDecorator(
        decoration: _inputDecoration(label).copyWith(
          suffixIcon: data != null
              ? IconButton(icon: const Icon(Icons.close_rounded, size: 18, color: kCerTextSec), onPressed: onClear)
              : const Icon(Icons.event_rounded, size: 18, color: kCerTextSec),
        ),
        child: Text(
          data != null ? dataLonga(data!) : '—',
          style: TextStyle(color: data != null ? Colors.white : kCerTextSec),
        ),
      ),
    );
  }
}

/// Campo de texto com autocomplete a partir de valores já usados.
class _AutoField extends StatefulWidget {
  const _AutoField({required this.controller, required this.label, required this.opcoes, this.hint, this.icon});
  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final List<String> opcoes;

  @override
  State<_AutoField> createState() => _AutoFieldState();
}

class _AutoFieldState extends State<_AutoField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focus,
      optionsBuilder: (value) {
        final q = value.text.trim().toLowerCase();
        if (q.isEmpty) return const Iterable<String>.empty();
        return widget.opcoes.where((o) => o.toLowerCase().contains(q) && o.toLowerCase() != q);
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmit) => TextFormField(
        controller: controller,
        focusNode: focusNode,
        style: const TextStyle(color: Colors.white),
        textCapitalization: TextCapitalization.words,
        decoration: _inputDecoration(widget.label, hint: widget.hint, icon: widget.icon),
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          color: kCerSurfaceAlt,
          elevation: 6,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220, maxWidth: 400),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: options
                  .map((o) => ListTile(
                        dense: true,
                        title: Text(o, style: const TextStyle(color: Colors.white)),
                        onTap: () => onSelected(o),
                      ))
                  .toList(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Entrada de tags (Enter/vírgula adiciona) com sugestões dos valores já usados.
class _TagInput extends StatefulWidget {
  const _TagInput({
    required this.label,
    required this.values,
    required this.sugestoes,
    required this.onChanged,
    required this.color,
    this.hint,
  });
  final String label;
  final String? hint;
  final Color color;
  final List<String> values;
  final List<String> sugestoes;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_TagInput> createState() => _TagInputState();
}

class _TagInputState extends State<_TagInput> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _tem(String tag) => widget.values.any((v) => v.toLowerCase() == tag.toLowerCase());

  void _adicionar(String raw) {
    final novos = raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty && !_tem(s)).toList();
    _controller.clear();
    if (novos.isNotEmpty) widget.onChanged([...widget.values, ...novos]);
  }

  @override
  Widget build(BuildContext context) {
    final q = _controller.text.trim().toLowerCase();
    final sugestoes = widget.sugestoes
        .where((s) => !_tem(s) && (q.isEmpty || s.toLowerCase().contains(q)))
        .take(12)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _controller,
          style: const TextStyle(color: Colors.white),
          decoration: _inputDecoration(widget.label, hint: widget.hint).copyWith(
            suffixIcon: IconButton(
              icon: Icon(Icons.add_circle_rounded, color: widget.color),
              onPressed: () => _adicionar(_controller.text),
            ),
          ),
          onChanged: (v) {
            if (v.endsWith(',')) {
              _adicionar(v);
            } else {
              setState(() {});
            }
          },
          onSubmitted: _adicionar,
        ),
        if (widget.values.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.values
                .map((v) => InputChip(
                      label: Text(v),
                      onDeleted: () => widget.onChanged(widget.values.where((x) => x != v).toList()),
                      backgroundColor: widget.color.withValues(alpha: 0.15),
                      side: BorderSide(color: widget.color.withValues(alpha: 0.4)),
                      labelStyle: TextStyle(color: widget.color, fontWeight: FontWeight.w600, fontSize: 12),
                      deleteIconColor: widget.color,
                    ))
                .toList(),
          ),
        ],
        if (sugestoes.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: sugestoes
                .map((s) => ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 14, color: kCerTextSec),
                      label: Text(s),
                      onPressed: () => _adicionar(s),
                      backgroundColor: kCerSurface,
                      side: const BorderSide(color: kCerBorder),
                      labelStyle: const TextStyle(color: kCerTextSec, fontSize: 12),
                      visualDensity: VisualDensity.compact,
                    ))
                .toList(),
          ),
        ],
      ],
    );
  }
}
