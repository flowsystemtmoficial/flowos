import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/cerebro_repository.dart';
import 'cerebro_theme.dart';

const _kCategoriasLinks = [
  'Ferramentas',
  'Estudos',
  'SaaS / Negócio',
  'Referências',
  'Documentação',
  'Vídeos',
  'Geral',
];

const _kLinkCyan = Color(0xFF00E5FF);
const _kLinkEmerald = Color(0xFF10B981);
const _kLinkPurple = Color(0xFFA855F7);
const _kLinkAmber = Color(0xFFF59E0B);

/// Tela de Links Importantes dentro do Segundo Cérebro.
class LinksScreen extends ConsumerStatefulWidget {
  const LinksScreen({super.key});

  @override
  ConsumerState<LinksScreen> createState() => _LinksScreenState();
}

class _LinksScreenState extends ConsumerState<LinksScreen> {
  final _buscaCtrl = TextEditingController();
  String _filtroCategoria = 'Todos';
  bool _somenteFavoritos = false;

  @override
  void initState() {
    super.initState();
    _buscaCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  Color _corCategoria(String cat) {
    final lower = cat.toLowerCase();
    if (lower.contains('ferramenta') || lower.contains('doc')) return _kLinkCyan;
    if (lower.contains('estudo') || lower.contains('refer')) return _kLinkPurple;
    if (lower.contains('saas') || lower.contains('neg')) return _kLinkEmerald;
    if (lower.contains('video') || lower.contains('vídeo')) return _kLinkAmber;
    return const Color(0xFF38BDF8);
  }

  String _extrairDominio(String url) {
    try {
      final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
      return uri.host.replaceFirst('www.', '');
    } catch (_) {
      return url;
    }
  }

  Future<void> _abrirUrl(String rawUrl) async {
    final normalized = rawUrl.startsWith('http') ? rawUrl : 'https://$rawUrl';
    final uri = Uri.tryParse(normalized);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _copiarUrl(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Link copiado: $url'),
        backgroundColor: _kLinkEmerald,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _toggleFavorito(CerLinkItem link) async {
    try {
      await ref.read(cerebroRepositoryProvider).toggleLinkFavorito(link.id);
      ref.invalidate(linksCerProvider);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao favoritar: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _excluir(CerLinkItem link) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kCerSurface,
        title: const Text('Excluir link', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        content: Text(
          'Deseja remover "${link.titulo}" dos seus links salvos?',
          style: const TextStyle(color: kCerTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(cerebroRepositoryProvider).deleteLink(link.id);
    ref.invalidate(linksCerProvider);
  }

  void _abrirDialog({CerLinkItem? link, String? categoriaInicial}) {
    showDialog<void>(
      context: context,
      builder: (_) => _DialogLinkItem(
        link: link,
        categoriaInicial: categoriaInicial,
        onSaved: () => ref.invalidate(linksCerProvider),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncDados = ref.watch(linksCerProvider);

    return Scaffold(
      backgroundColor: kCerBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kLinkCyan.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kLinkCyan.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.link_rounded, color: _kLinkCyan, size: 18),
            ),
            const SizedBox(width: 10),
            const Text(
              'Links · Cofre de Referências',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kLinkCyan,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => _abrirDialog(),
              icon: const Icon(Icons.add_link_rounded, size: 18),
              label: const Text('Novo Link', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: asyncDados.when(
        loading: () => const Center(child: CircularProgressIndicator(color: _kLinkCyan)),
        error: (err, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Erro ao carregar links: $err', style: const TextStyle(color: Colors.redAccent)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(linksCerProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
        data: (payload) {
          final cats = <String>{
            ..._kCategoriasLinks,
            ...payload.links.map((e) => e.categoria).where((c) => c.trim().isNotEmpty),
          }.toList();

          final q = _buscaCtrl.text.trim().toLowerCase();
          final filtrados = payload.links.where((l) {
            if (_somenteFavoritos && !l.favorito) return false;
            if (_filtroCategoria != 'Todos' && l.categoria != _filtroCategoria) return false;
            if (q.isEmpty) return true;
            final hay = [
              l.titulo,
              l.url,
              l.categoria,
              l.descricao ?? '',
              l.tags.join(' '),
            ].join(' ').toLowerCase();
            return hay.contains(q);
          }).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              _buildResumo(payload),
              const SizedBox(height: 16),
              _buildBarraBusca(cats),
              const SizedBox(height: 16),
              if (payload.links.isEmpty)
                _buildEmptyState()
              else if (filtrados.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  decoration: BoxDecoration(
                    color: kCerSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: const Center(
                    child: Text(
                      'Nenhum link encontrado com os filtros atuais.',
                      style: TextStyle(color: kCerTextSec),
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 1060
                        ? 3
                        : (constraints.maxWidth >= 660 ? 2 : 1);
                    final cardWidth = (constraints.maxWidth - (cols - 1) * 14) / cols;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (final link in filtrados)
                          SizedBox(
                            width: cardWidth,
                            child: _buildLinkCard(link),
                          ),
                      ],
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildResumo(CerLinksPayload payload) {
    final cards = [
      ('Total de Links', '${payload.total}', 'Salvos no cérebro', Icons.link_rounded, _kLinkCyan),
      ('Favoritos', '${payload.favoritos}', 'Acesso prioritário', Icons.star_rounded, _kLinkAmber),
      ('Categorias', '${payload.categorias}', 'Áreas organizadas', Icons.folder_special_rounded, _kLinkPurple),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 700 ? 3 : 1;
        final w = (constraints.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (label, val, sub, icon, cor) in cards)
              SizedBox(
                width: w,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: kCerSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: cor.withValues(alpha: 0.28)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: cor, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: const TextStyle(color: kCerTextSec, fontSize: 11.5, fontWeight: FontWeight.w700)),
                          Text(val, style: TextStyle(color: cor, fontSize: 22, fontWeight: FontWeight.w900)),
                          Text(sub, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildBarraBusca(List<String> categorias) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _buscaCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Buscar por título, URL, descrição ou #tag...',
                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                  prefixIcon: const Icon(Icons.search_rounded, color: _kLinkCyan),
                  suffixIcon: _buscaCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white54),
                          onPressed: _buscaCtrl.clear,
                        ),
                  filled: true,
                  fillColor: kCerSurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _kLinkCyan),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilterChip(
              selected: _somenteFavoritos,
              onSelected: (v) => setState(() => _somenteFavoritos = v),
              avatar: Icon(
                Icons.star_rounded,
                size: 16,
                color: _somenteFavoritos ? _kLinkAmber : Colors.white54,
              ),
              label: const Text('Favoritos'),
              selectedColor: _kLinkAmber.withValues(alpha: 0.2),
              backgroundColor: kCerSurface,
              side: BorderSide(color: _somenteFavoritos ? _kLinkAmber : Colors.white12),
              labelStyle: TextStyle(
                color: _somenteFavoritos ? _kLinkAmber : kCerTextSec,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final cat in ['Todos', ...categorias])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: _filtroCategoria == cat,
                    onSelected: (_) => setState(() => _filtroCategoria = cat),
                    label: Text(cat),
                    selectedColor: _kLinkCyan.withValues(alpha: 0.22),
                    backgroundColor: kCerSurface,
                    side: BorderSide(color: _filtroCategoria == cat ? _kLinkCyan : Colors.white12),
                    labelStyle: TextStyle(
                      color: _filtroCategoria == cat ? _kLinkCyan : kCerTextSec,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLinkCard(CerLinkItem link) {
    final cor = _corCategoria(link.categoria);
    final dominio = _extrairDominio(link.url);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kCerSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: link.favorito ? _kLinkAmber.withValues(alpha: 0.45) : cor.withValues(alpha: 0.26),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.public_rounded, color: cor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      link.titulo,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      dominio,
                      style: TextStyle(color: cor, fontSize: 11.5, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: link.favorito ? 'Remover dos favoritos' : 'Favoritar',
                onPressed: () => _toggleFavorito(link),
                icon: Icon(
                  link.favorito ? Icons.star_rounded : Icons.star_border_rounded,
                  color: link.favorito ? _kLinkAmber : Colors.white38,
                  size: 20,
                ),
              ),
              IconButton(
                tooltip: 'Editar',
                onPressed: () => _abrirDialog(link: link),
                icon: const Icon(Icons.edit_rounded, size: 17, color: Colors.white54),
              ),
              IconButton(
                tooltip: 'Excluir',
                onPressed: () => _excluir(link),
                icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    link.url,
                    style: const TextStyle(color: kCerTextSec, fontSize: 11.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _copiarUrl(link.url),
                  child: const Icon(Icons.copy_rounded, size: 14, color: Colors.white54),
                ),
              ],
            ),
          ),
          if ((link.descricao ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              link.descricao!,
              style: const TextStyle(color: kCerTextSec, fontSize: 12.5, height: 1.35),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  link.categoria,
                  style: TextStyle(color: cor, fontSize: 10.5, fontWeight: FontWeight.w700),
                ),
              ),
              for (final tag in link.tags)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '#$tag',
                    style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: _kLinkCyan,
                side: BorderSide(color: _kLinkCyan.withValues(alpha: 0.4)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => _abrirUrl(link.url),
              icon: const Icon(Icons.open_in_new_rounded, size: 15),
              label: const Text('Abrir Link', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
      decoration: BoxDecoration(
        color: kCerSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kLinkCyan.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _kLinkCyan.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.add_link_rounded, color: _kLinkCyan, size: 34),
          ),
          const SizedBox(height: 14),
          const Text(
            'Seu cofre de links está vazio',
            style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Salve ferramentas, documentações, dashboards, vídeos e referências importantes para acessar com 1 clique.',
            style: TextStyle(color: kCerTextSec, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final cat in _kCategoriasLinks)
                ActionChip(
                  label: Text(cat),
                  backgroundColor: _kLinkCyan.withValues(alpha: 0.10),
                  side: BorderSide(color: _kLinkCyan.withValues(alpha: 0.35)),
                  labelStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                  onPressed: () => _abrirDialog(categoriaInicial: cat),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DialogLinkItem extends ConsumerStatefulWidget {
  final CerLinkItem? link;
  final String? categoriaInicial;
  final VoidCallback onSaved;

  const _DialogLinkItem({
    this.link,
    this.categoriaInicial,
    required this.onSaved,
  });

  @override
  ConsumerState<_DialogLinkItem> createState() => _DialogLinkItemState();
}

class _DialogLinkItemState extends ConsumerState<_DialogLinkItem> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tituloCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _tagsCtrl;
  late String _categoria;
  late bool _favorito;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _tituloCtrl = TextEditingController(text: widget.link?.titulo ?? '');
    _urlCtrl = TextEditingController(text: widget.link?.url ?? '');
    _descCtrl = TextEditingController(text: widget.link?.descricao ?? '');
    _tagsCtrl = TextEditingController(text: widget.link?.tags.join(', ') ?? '');
    _categoria = widget.link?.categoria ?? widget.categoriaInicial ?? 'Ferramentas';
    _favorito = widget.link?.favorito ?? false;
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _urlCtrl.dispose();
    _descCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _salvando = true);
    try {
      final tags = _tagsCtrl.text
          .split(',')
          .map((e) => e.trim().replaceFirst('#', ''))
          .where((e) => e.isNotEmpty)
          .toList();

      await ref.read(cerebroRepositoryProvider).saveLink({
        if (widget.link != null) 'id': widget.link!.id,
        'titulo': _tituloCtrl.text.trim(),
        'url': _urlCtrl.text.trim(),
        'categoria': _categoria,
        'descricao': _descCtrl.text.trim(),
        'tags': tags,
        'favorito': _favorito,
      });
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar link: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.link != null;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 540),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: kCerSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _kLinkCyan.withValues(alpha: 0.35)),
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.link_rounded, color: _kLinkCyan),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isEdit ? 'Editar Link' : 'Salvar Novo Link',
                        style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: _salvando ? null : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white54),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _tituloCtrl,
                  style: const TextStyle(color: Colors.white),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe um título' : null,
                  decoration: _dec('Título *', Icons.title_rounded),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _urlCtrl,
                  style: const TextStyle(color: Colors.white),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe a URL' : null,
                  decoration: _dec('URL * (ex: https://...)', Icons.language_rounded),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _kCategoriasLinks.contains(_categoria) ? _categoria : _kCategoriasLinks.first,
                  dropdownColor: kCerSurface,
                  style: const TextStyle(color: Colors.white),
                  decoration: _dec('Categoria', Icons.category_rounded),
                  items: [
                    for (final c in _kCategoriasLinks)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _categoria = val);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  style: const TextStyle(color: Colors.white),
                  decoration: _dec('Por que este link é importante?', Icons.notes_rounded),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _tagsCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _dec('Tags (separadas por vírgula)', Icons.tag_rounded),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _favorito,
                  activeThumbColor: _kLinkAmber,
                  onChanged: (v) => setState(() => _favorito = v),
                  title: const Text('Fixar nos Favoritos', style: TextStyle(color: Colors.white, fontSize: 13.5)),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _salvando ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _kLinkCyan,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: _salvando ? null : _salvar,
                      icon: _salvando
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                            )
                          : const Icon(Icons.save_rounded, size: 18),
                      label: Text(
                        _salvando ? 'Salvando...' : 'Salvar Link',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _dec(String label, IconData icon) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: kCerTextSec, fontSize: 12.5),
    prefixIcon: Icon(icon, size: 18, color: _kLinkCyan),
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.04),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Colors.white12),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Colors.white12),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _kLinkCyan),
    ),
  );
}
