import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';

const Color _accent = Color(0xFF10B981);

const _categories = [
  'Geral',
  'Drive',
  'Design',
  'Redes sociais',
  'Financeiro',
  'Fornecedor',
  'Documentação',
];

class FgaMarketingLinksScreen extends ConsumerStatefulWidget {
  final bool embeddedInTriforce;
  const FgaMarketingLinksScreen({super.key, this.embeddedInTriforce = false});

  @override
  ConsumerState<FgaMarketingLinksScreen> createState() => _FgaMarketingLinksScreenState();
}

class _FgaMarketingLinksScreenState extends ConsumerState<FgaMarketingLinksScreen> {
  List<Map<String, dynamic>> _links = [];
  bool _loading = true;
  String? _error;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_marketing_links:list', {});
      final list = (result as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
      if (!mounted) return;
      setState(() => _links = list);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openUrl(Map<String, dynamic> link) async {
    var raw = (link['url']?.toString() ?? '').trim();
    if (raw.isEmpty) return;
    if (!raw.startsWith('http://') && !raw.startsWith('https://')) raw = 'https://$raw';
    final uri = Uri.parse(raw);
    final ok = await canLaunchUrl(uri);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível abrir o link.'), backgroundColor: Colors.redAccent),
      );
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _copyUrl(Map<String, dynamic> link) async {
    await Clipboard.setData(ClipboardData(text: link['url']?.toString() ?? ''));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Link copiado'), backgroundColor: _accent),
    );
  }

  Future<void> _delete(Map<String, dynamic> link) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF15161C),
        title: const Text('Excluir link', style: TextStyle(color: Colors.white)),
        content: Text(
          'Remover "${link['title'] ?? ''}" da lista?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_marketing_links:remove', {'id': link['_id']});
      if (!mounted) return;
      setState(() => _links.removeWhere((l) => l['_id'] == link['_id']));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _openForm({Map<String, dynamic>? existing}) async {
    final titleCtrl = TextEditingController(text: existing?['title']?.toString() ?? '');
    final urlCtrl = TextEditingController(text: existing?['url']?.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?['notes']?.toString() ?? '');
    var category = existing?['category']?.toString();
    if (category == null || category.isEmpty) category = _categories.first;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0C10),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    existing == null ? 'Novo link' : 'Editar link',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: titleCtrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: _fieldDeco('Título', hint: 'ex: Drive de artes'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    style: const TextStyle(color: Colors.white),
                    keyboardType: TextInputType.url,
                    decoration: _fieldDeco('URL', hint: 'https://...'),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((c) {
                      final selected = category == c;
                      return InkWell(
                        onTap: () => setModal(() => category = c),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: selected ? _accent.withValues(alpha: 0.2) : Colors.white10,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: selected ? _accent : Colors.white12),
                          ),
                          child: Text(
                            c,
                            style: TextStyle(
                              color: selected ? _accent : Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    style: const TextStyle(color: Colors.white),
                    maxLines: 2,
                    decoration: _fieldDeco('Notas (opcional)', hint: 'contexto rápido sobre o link'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      final title = titleCtrl.text.trim();
                      final url = urlCtrl.text.trim();
                      if (title.isEmpty || url.isEmpty) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(content: Text('Preencha título e URL.')),
                        );
                        return;
                      }
                      try {
                        final convex = ref.read(convexClientProvider);
                        if (existing == null) {
                          await convex.mutation('gt_marketing_links:create', {
                            'title': title,
                            'url': url,
                            'category': category,
                            'notes': notesCtrl.text.trim(),
                          });
                        } else {
                          await convex.mutation('gt_marketing_links:update', {
                            'id': existing['_id'],
                            'title': title,
                            'url': url,
                            'category': category,
                            'notes': notesCtrl.text.trim(),
                          });
                        }
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Erro ao salvar: $e'), backgroundColor: Colors.redAccent),
                          );
                        }
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      existing == null ? 'Salvar link' : 'Salvar alterações',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    urlCtrl.dispose();
    notesCtrl.dispose();

    if (saved == true) _load();
  }

  InputDecoration _fieldDeco(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  List<Map<String, dynamic>> get _filteredLinks {
    if (_search.trim().isEmpty) return _links;
    final q = _search.trim().toLowerCase();
    return _links.where((l) {
      final title = (l['title']?.toString() ?? '').toLowerCase();
      final url = (l['url']?.toString() ?? '').toLowerCase();
      final category = (l['category']?.toString() ?? '').toLowerCase();
      return title.contains(q) || url.contains(q) || category.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final links = _filteredLinks;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'Links',
          icon: Icons.link_rounded,
          automaticallyImplyLeading: !widget.embeddedInTriforce,
          leading: widget.embeddedInTriforce
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => context.pop(),
                ),
          actions: [
            IconButton(
              tooltip: 'Novo link',
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add, color: Colors.white),
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _accent))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: _accent,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      TextField(
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 20),
                          hintText: 'Buscar por título, URL ou categoria',
                          hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 12.5),
                          filled: true,
                          fillColor: const Color(0xFF0B0C10),
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Colors.white10),
                          ),
                        ),
                        onChanged: (v) => setState(() => _search = v),
                      ),
                      const SizedBox(height: 14),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            'Erro ao carregar links: $_error',
                            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                          ),
                        )
                      else if (links.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Column(
                              children: [
                                const Icon(Icons.link_off, color: Colors.white24, size: 32),
                                const SizedBox(height: 10),
                                Text(
                                  _links.isEmpty
                                      ? 'Nenhum link salvo ainda.'
                                      : 'Nenhum link encontrado para "$_search".',
                                  style: const TextStyle(color: Colors.white38, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...links.map(_buildLinkCard),
                    ],
                  ),
                ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _openForm(),
          backgroundColor: _accent,
          foregroundColor: Colors.black,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildLinkCard(Map<String, dynamic> link) {
    final title = link['title']?.toString() ?? 'Sem título';
    final url = link['url']?.toString() ?? '';
    final category = link['category']?.toString();
    final notes = link['notes']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: InkWell(
        onTap: () => _openUrl(link),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.link, color: _accent, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                        if (category != null && category.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              category,
                              style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white38, fontSize: 11.5),
                    ),
                    if (notes != null && notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                color: const Color(0xFF15161C),
                icon: const Icon(Icons.more_vert, color: Colors.white54, size: 20),
                onSelected: (value) {
                  if (value == 'edit') _openForm(existing: link);
                  if (value == 'copy') _copyUrl(link);
                  if (value == 'delete') _delete(link);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'copy', child: Text('Copiar link')),
                  PopupMenuItem(value: 'edit', child: Text('Editar')),
                  PopupMenuItem(value: 'delete', child: Text('Excluir')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
