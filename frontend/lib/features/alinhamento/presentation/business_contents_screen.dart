import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/file_downloader.dart';
import '../data/business_contents.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'content_editor_dialog.dart';

class BusinessContentsScreen extends ConsumerStatefulWidget {
  const BusinessContentsScreen({super.key});

  @override
  ConsumerState<BusinessContentsScreen> createState() => _BusinessContentsScreenState();
}

class _BusinessContentsScreenState extends ConsumerState<BusinessContentsScreen> {
  String _selectedStatus = 'todos';
  String _selectedType = 'todos';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'publicado':
        return const Color(0xFF10B981);
      case 'pronto':
        return const Color(0xFF38BDF8);
      case 'arquivado':
        return Colors.white38;
      case 'a_fazer':
      default:
        return const Color(0xFFFBBF24);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = (
      status: _selectedStatus == 'todos' ? null : _selectedStatus,
      contentType: _selectedType == 'todos' ? null : _selectedType,
      search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
    );

    final contentsAsync = ref.watch(businessContentsProvider(filter));

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1300),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header Superior de Marketing & Conteúdos ──
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: kAlnSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEC4899).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.campaign_rounded, color: Color(0xFFEC4899), size: 26),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Posicionamento · Módulo de Conteúdos',
                                style: alnText(18, weight: FontWeight.w900),
                              ),
                              Text(
                                'Centralize títulos, objetivos, ideias visuais, copy pronta, chamadas para ação e anexos de imagem com download imediato',
                                style: alnText(12, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => showContentEditorDialog(
                            context,
                            onSaved: () => ref.invalidate(businessContentsProvider),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFEC4899),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: Text(
                            'Novo Conteúdo',
                            style: alnText(13, weight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(color: Colors.white10, height: 1),
                    const SizedBox(height: 14),

                    // Barra de Filtros e Busca
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Status: ', style: alnText(12, color: kAlnTextSec)),
                        for (final s in [
                          ('todos', 'Todos'),
                          ('a_fazer', 'A Fazer'),
                          ('pronto', 'Pronto'),
                          ('publicado', 'Publicado'),
                          ('arquivado', 'Arquivado'),
                        ])
                          ChoiceChip(
                            label: Text(s.$2, style: alnText(11.5, weight: FontWeight.w700)),
                            selected: _selectedStatus == s.$1,
                            onSelected: (val) {
                              if (val) setState(() => _selectedStatus = s.$1);
                            },
                            selectedColor: const Color(0xFFEC4899).withValues(alpha: 0.25),
                            side: BorderSide(
                              color: _selectedStatus == s.$1 ? const Color(0xFFEC4899) : Colors.white12,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Text('Tipo: ', style: alnText(12, color: kAlnTextSec)),
                        for (final t in [
                          ('todos', 'Todos'),
                          ('imagem', 'Imagem / Carrossel'),
                          ('video', 'Vídeo / Reels'),
                        ])
                          ChoiceChip(
                            label: Text(t.$2, style: alnText(11.5, weight: FontWeight.w700)),
                            selected: _selectedType == t.$1,
                            onSelected: (val) {
                              if (val) setState(() => _selectedType = t.$1);
                            },
                            selectedColor: const Color(0xFF38BDF8).withValues(alpha: 0.25),
                            side: BorderSide(
                              color: _selectedType == t.$1 ? const Color(0xFF38BDF8) : Colors.white12,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Campo de Busca
                    SizedBox(
                      height: 40,
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: 'Buscar por título, objetivo ou texto pronto...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 18),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Conteúdos / Cards ──
              contentsAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40),
                    child: CircularProgressIndicator(color: Color(0xFFEC4899)),
                  ),
                ),
                error: (err, _) => Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                  ),
                  child: Text('Erro ao carregar conteúdos: $err', style: alnText(13, color: Colors.white70)),
                ),
                data: (data) {
                  final contents = data.contents;
                  if (contents.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: kAlnSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white10),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.post_add_rounded, size: 48, color: Colors.white24),
                          const SizedBox(height: 12),
                          Text('Nenhum conteúdo encontrado', style: alnText(15, weight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(
                            'Clique em "+ Novo Conteúdo" para planejar posts, ideias visuais, copy e anexos de imagem.',
                            style: alnText(12, color: kAlnTextSec),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }

                  return Column(
                    children: [
                      for (final item in contents)
                        _buildContentCard(context, item),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContentCard(BuildContext context, BusinessContent item) {
    final statusCor = _statusColor(item.status);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: BizCard(
        color: statusCor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Topo do Card
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.title,
                              style: alnText(16, weight: FontWeight.w900),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Badge de Tipo
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: item.isVideo
                                  ? const Color(0xFFA78BFA).withValues(alpha: 0.18)
                                  : const Color(0xFF38BDF8).withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: item.isVideo ? const Color(0xFFA78BFA) : const Color(0xFF38BDF8),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.isVideo ? Icons.videocam_outlined : Icons.image_outlined,
                                  size: 11,
                                  color: item.isVideo ? const Color(0xFFA78BFA) : const Color(0xFF38BDF8),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  item.isVideo ? 'Vídeo' : 'Imagem',
                                  style: alnText(
                                    10.5,
                                    weight: FontWeight.w700,
                                    color: item.isVideo ? const Color(0xFFA78BFA) : const Color(0xFF38BDF8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (item.objective.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.flag_circle_outlined, size: 13, color: Color(0xFFEC4899)),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                'Objetivo: ${item.objective}',
                                style: alnText(12, color: Colors.white70),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // Badge de Status
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusCor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: statusCor.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    item.statusLabel,
                    style: alnText(11, weight: FontWeight.w800, color: statusCor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // ── Ideia Visual ──
            if (item.visualIdea.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1117),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.palette_outlined, size: 16, color: Color(0xFFA78BFA)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ideia Visual / Direção de Arte:', style: alnText(10.5, color: kAlnTextSec, weight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(item.visualIdea, style: alnText(12, color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // ── Texto Pronto (Copy) ──
            if (item.readyText.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1117),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.article_outlined, size: 15, color: Color(0xFF38BDF8)),
                        const SizedBox(width: 6),
                        Text('Texto Pronto (Copy):', style: alnText(11, weight: FontWeight.w800, color: const Color(0xFF38BDF8))),
                        const Spacer(),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: item.readyText));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Texto copiado para a área de transferência!'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(4),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.copy_rounded, size: 12, color: Color(0xFF38BDF8)),
                                const SizedBox(width: 4),
                                Text('Copiar Texto', style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFF38BDF8))),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.readyText,
                      style: alnText(12, color: Colors.white70),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // ── Chamada para Ação (CTA) ──
            if (item.callToAction.isNotEmpty) ...[
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEC4899).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFEC4899).withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.touch_app_rounded, size: 12, color: Color(0xFFEC4899)),
                        const SizedBox(width: 4),
                        Text('CTA: ${item.callToAction}', style: alnText(11, weight: FontWeight.w700, color: const Color(0xFFF472B6))),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],

            // ── Anexos / Imagens com Download ──
            if (item.attachments.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Anexos (${item.attachments.length}):',
                style: alnText(11, color: kAlnTextSec, weight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final att in item.attachments)
                    _buildAttachmentCard(context, att),
                ],
              ),
              const SizedBox(height: 10),
            ],

            const Divider(color: Colors.white10, height: 1),
            const SizedBox(height: 8),

            // ── Ações na Base ──
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () => showContentEditorDialog(
                    context,
                    content: item,
                    onSaved: () => ref.invalidate(businessContentsProvider),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Editar'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: const Color(0xFF13151D),
                        title: const Text('Excluir Conteúdo?'),
                        content: Text('Deseja excluir "${item.title}"? Esta ação não pode ser desfeita.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                            child: const Text('Excluir'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await ref.read(businessContentRepositoryProvider).remove(item.id);
                      ref.invalidate(businessContentsProvider);
                    }
                  },
                  icon: const Icon(Icons.delete_outline, size: 15, color: Color(0xFFEF4444)),
                  label: const Text('Excluir', style: TextStyle(color: Color(0xFFEF4444))),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentCard(BuildContext context, Map<String, dynamic> att) {
    final url = '${att['url'] ?? ''}';
    final name = '${att['name'] ?? 'imagem.jpg'}';

    return Container(
      width: 140,
      decoration: BoxDecoration(
        color: const Color(0xFF0F1117),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            child: SizedBox(
              height: 80,
              child: Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(Icons.broken_image_outlined, color: Colors.white24, size: 28),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: alnText(10, color: Colors.white70),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 6, right: 6, bottom: 6),
            child: FilledButton.tonalIcon(
              onPressed: () => downloadFileUniversal(url, name),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                foregroundColor: const Color(0xFF38BDF8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.download_rounded, size: 13),
              label: Text('Baixar', style: alnText(10, weight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

