import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_header.dart';

const Color _accent = Color(0xFFE1306C);

const _statuses = [
  ('idea', 'Ideia'),
  ('draft', 'Rascunho'),
  ('published', 'Publicado'),
  ('archived', 'Arquivado'),
];

class FgaSocialProfileDetailScreen extends ConsumerStatefulWidget {
  final String profileId;

  const FgaSocialProfileDetailScreen({super.key, required this.profileId});

  @override
  ConsumerState<FgaSocialProfileDetailScreen> createState() => _FgaSocialProfileDetailScreenState();
}

class _FgaSocialProfileDetailScreenState extends ConsumerState<FgaSocialProfileDetailScreen> {
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _posts = [];
  bool _loading = true;
  String? _error;
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final profile = await convex.query('gt_social:getProfile', {'id': widget.profileId});
      final posts = await convex.query('gt_social:listPosts', {
        'profileId': widget.profileId,
        if (_statusFilter != null) 'status': _statusFilter,
      });
      if (!mounted) return;
      setState(() {
        _profile = profile == null ? null : Map<String, dynamic>.from(profile as Map);
        _posts = (posts as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<String?> _uploadBytes(Uint8List bytes) async {
    final token = ref.read(authTokenProvider);
    if (token == null || token.isEmpty) throw Exception('Sessão expirada');
    return ref.read(authServiceProvider).uploadFile(
          token: token,
          fileBytes: bytes,
          filename: 'social_post_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
  }

  Future<void> _showPostSheet({Map<String, dynamic>? post}) async {
    final isEdit = post != null;
    final titleCtrl = TextEditingController(text: post?['title']?.toString() ?? '');
    final captionCtrl = TextEditingController(text: post?['caption']?.toString() ?? '');
    final promptCtrl = TextEditingController(text: post?['prompt']?.toString() ?? '');
    final permalinkCtrl = TextEditingController(text: post?['permalink']?.toString() ?? '');
    final likesCtrl = TextEditingController(text: '${post?['likes'] ?? 0}');
    final commentsCtrl = TextEditingController(text: '${post?['comments'] ?? 0}');
    final reachCtrl = TextEditingController(text: '${post?['reach'] ?? 0}');
    final savesCtrl = TextEditingController(text: '${post?['saves'] ?? 0}');
    final sharesCtrl = TextEditingController(text: '${post?['shares'] ?? 0}');
    var status = post?['status']?.toString() ?? 'draft';
    String? imageUrl = post?['imageUrl']?.toString();
    Uint8List? pendingBytes;
    var saving = false;

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1F2833),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            Future<void> pickImage() async {
              final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
              if (file == null) return;
              final bytes = await file.readAsBytes();
              setSheet(() => pendingBytes = bytes);
            }

            Widget preview() {
              if (pendingBytes != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(pendingBytes!, height: 160, width: double.infinity, fit: BoxFit.cover),
                );
              }
              if (imageUrl != null && imageUrl!.isNotEmpty) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(normalizeUrl(imageUrl), height: 160, width: double.infinity, fit: BoxFit.cover),
                );
              }
              return Container(
                height: 100,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0C10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: const Text('Anexe a imagem / print do post', style: TextStyle(color: Colors.white38)),
              );
            }

            InputDecoration deco(String label) => InputDecoration(
                  labelText: label,
                  labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                  filled: true,
                  fillColor: const Color(0xFF0B0C10),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                );

            Widget field(TextEditingController c, String label, {int maxLines = 1, TextInputType? kb}) {
              return TextField(
                controller: c,
                maxLines: maxLines,
                keyboardType: kb,
                style: const TextStyle(color: Colors.white),
                decoration: deco(label),
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isEdit ? 'EDITAR POST' : 'NOVO POST',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    preview(),
                    TextButton.icon(
                      onPressed: saving ? null : pickImage,
                      icon: const Icon(Icons.image_outlined, color: _accent, size: 16),
                      label: const Text('Anexar imagem', style: TextStyle(color: _accent)),
                    ),
                    field(titleCtrl, 'Título interno'),
                    const SizedBox(height: 10),
                    field(captionCtrl, 'Legenda', maxLines: 3),
                    const SizedBox(height: 10),
                    field(promptCtrl, 'Prompt da imagem', maxLines: 4),
                    const SizedBox(height: 10),
                    field(permalinkCtrl, 'Permalink (URL do Instagram)'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(child: Text('Status', style: TextStyle(color: Colors.white70))),
                        DropdownButton<String>(
                          value: status,
                          dropdownColor: const Color(0xFF1F2833),
                          style: const TextStyle(color: Colors.white),
                          items: _statuses
                              .map((s) => DropdownMenuItem(value: s.$1, child: Text(s.$2)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheet(() => status = v);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text('Métricas', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: field(likesCtrl, 'Likes', kb: TextInputType.number)),
                        const SizedBox(width: 8),
                        Expanded(child: field(commentsCtrl, 'Coments', kb: TextInputType.number)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: field(reachCtrl, 'Alcance', kb: TextInputType.number)),
                        const SizedBox(width: 8),
                        Expanded(child: field(savesCtrl, 'Saves', kb: TextInputType.number)),
                        const SizedBox(width: 8),
                        Expanded(child: field(sharesCtrl, 'Shares', kb: TextInputType.number)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (isEdit)
                          IconButton(
                            onPressed: saving ? null : () => Navigator.pop(ctx, 'delete'),
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          ),
                        const Spacer(),
                        TextButton(
                          onPressed: saving ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: _accent),
                          onPressed: saving
                              ? null
                              : () async {
                                  setSheet(() => saving = true);
                                  try {
                                    if (pendingBytes != null) {
                                      imageUrl = normalizeUrl(await _uploadBytes(pendingBytes!));
                                    }
                                    final convex = ref.read(convexClientProvider);
                                    final payload = {
                                      'title': titleCtrl.text.trim(),
                                      'caption': captionCtrl.text.trim(),
                                      'prompt': promptCtrl.text.trim(),
                                      'imageUrl': imageUrl,
                                      'permalink': permalinkCtrl.text.trim(),
                                      'status': status,
                                    };
                                    if (isEdit) {
                                      await convex.mutation('gt_social:updatePost', {
                                        'id': post['_id'],
                                        ...payload,
                                      });
                                      await convex.mutation('gt_social:updatePostStats', {
                                        'id': post['_id'],
                                        'likes': int.tryParse(likesCtrl.text.trim()) ?? 0,
                                        'comments': int.tryParse(commentsCtrl.text.trim()) ?? 0,
                                        'reach': int.tryParse(reachCtrl.text.trim()) ?? 0,
                                        'saves': int.tryParse(savesCtrl.text.trim()) ?? 0,
                                        'shares': int.tryParse(sharesCtrl.text.trim()) ?? 0,
                                      });
                                    } else {
                                      final id = await convex.mutation('gt_social:createPost', {
                                        'profileId': widget.profileId,
                                        ...payload,
                                        'likes': int.tryParse(likesCtrl.text.trim()) ?? 0,
                                        'comments': int.tryParse(commentsCtrl.text.trim()) ?? 0,
                                        'reach': int.tryParse(reachCtrl.text.trim()) ?? 0,
                                        'saves': int.tryParse(savesCtrl.text.trim()) ?? 0,
                                        'shares': int.tryParse(sharesCtrl.text.trim()) ?? 0,
                                      });
                                      if (id != null) {
                                        await convex.mutation('gt_social:updatePostStats', {
                                          'id': id,
                                          'likes': int.tryParse(likesCtrl.text.trim()) ?? 0,
                                          'comments': int.tryParse(commentsCtrl.text.trim()) ?? 0,
                                          'reach': int.tryParse(reachCtrl.text.trim()) ?? 0,
                                          'saves': int.tryParse(savesCtrl.text.trim()) ?? 0,
                                          'shares': int.tryParse(sharesCtrl.text.trim()) ?? 0,
                                        });
                                      }
                                    }
                                    if (ctx.mounted) Navigator.pop(ctx, 'save');
                                  } catch (e) {
                                    setSheet(() => saving = false);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.redAccent),
                                      );
                                    }
                                  }
                                },
                          child: saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : Text(isEdit ? 'Salvar' : 'Criar', style: const TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    for (final c in [
      titleCtrl,
      captionCtrl,
      promptCtrl,
      permalinkCtrl,
      likesCtrl,
      commentsCtrl,
      reachCtrl,
      savesCtrl,
      sharesCtrl,
    ]) {
      c.dispose();
    }

    if (result == 'delete' && post != null) {
      try {
        await ref.read(convexClientProvider).mutation('gt_social:removePost', {'id': post['_id']});
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.redAccent),
          );
        }
      }
      await _fetch();
    } else if (result == 'save') {
      await _fetch();
    }
  }

  String _statusLabel(String? status) {
    for (final s in _statuses) {
      if (s.$1 == status) return s.$2;
    }
    return status ?? 'draft';
  }

  @override
  Widget build(BuildContext context) {
    final handle = _profile?['handle']?.toString() ?? '';
    final name = _profile?['displayName']?.toString() ?? handle;
    final avatar = normalizeUrl(_profile?['avatarUrl']?.toString());
    final followers = _profile?['followersCount'] ?? 0;
    final following = _profile?['followingCount'] ?? 0;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showPostSheet(),
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Novo post'),
        ),
        appBar: FlowHeader(
          title: handle.isEmpty ? 'PERFIL' : '@$handle'.toUpperCase(),
          icon: Icons.person_outline,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: _accent))
              : _error != null
                  ? Center(child: Text('Erro: $_error', style: const TextStyle(color: Colors.redAccent)))
                  : _profile == null
                      ? const Center(child: Text('Perfil não encontrado', style: TextStyle(color: Colors.white54)))
                      : RefreshIndicator(
                          color: _accent,
                          onRefresh: _fetch,
                          child: CustomScrollView(
                            slivers: [
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0B0C10),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: Colors.white10),
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 28,
                                          backgroundColor: _accent.withValues(alpha: 0.2),
                                          backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                                          child: avatar.isEmpty
                                              ? const Icon(Icons.person, color: _accent)
                                              : null,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                name,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              Text('@$handle', style: const TextStyle(color: Colors.white54)),
                                              const SizedBox(height: 6),
                                              Text(
                                                '$followers seguidores · $following seguindo · ${_posts.length} posts',
                                                style: const TextStyle(color: Colors.white38, fontSize: 12),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        _filterChip(null, 'Todos'),
                                        ..._statuses.map((s) => Padding(
                                              padding: const EdgeInsets.only(left: 8),
                                              child: _filterChip(s.$1, s.$2),
                                            )),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (_posts.isEmpty)
                                const SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: Center(
                                    child: Text('Nenhum post neste filtro.', style: TextStyle(color: Colors.white54)),
                                  ),
                                )
                              else
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                                  sliver: SliverGrid(
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 2,
                                      mainAxisSpacing: 10,
                                      crossAxisSpacing: 10,
                                      childAspectRatio: 0.72,
                                    ),
                                    delegate: SliverChildBuilderDelegate(
                                      (context, index) {
                                        final post = _posts[index];
                                        return _PostCard(
                                          post: post,
                                          statusLabel: _statusLabel(post['status']?.toString()),
                                          onTap: () => _showPostSheet(post: post),
                                          onCopyPrompt: () {
                                            final prompt = post['prompt']?.toString() ?? '';
                                            if (prompt.isEmpty) return;
                                            Clipboard.setData(ClipboardData(text: prompt));
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Prompt copiado')),
                                            );
                                          },
                                        );
                                      },
                                      childCount: _posts.length,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
        ),
      ),
    );
  }

  Widget _filterChip(String? status, String label) {
    final selected = _statusFilter == status;
    return InkWell(
      onTap: () {
        setState(() => _statusFilter = status);
        _fetch();
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.2) : const Color(0xFF0B0C10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? _accent : Colors.white12),
        ),
        child: Text(
          label,
          style: TextStyle(color: selected ? _accent : Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final String statusLabel;
  final VoidCallback onTap;
  final VoidCallback onCopyPrompt;

  const _PostCard({
    required this.post,
    required this.statusLabel,
    required this.onTap,
    required this.onCopyPrompt,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = normalizeUrl(post['imageUrl']?.toString());
    final title = (post['title']?.toString().isNotEmpty == true)
        ? post['title'].toString()
        : (post['caption']?.toString().isNotEmpty == true ? post['caption'].toString() : 'Sem título');
    final likes = post['likes'] ?? 0;
    final reach = post['reach'] ?? 0;
    final hasPrompt = (post['prompt']?.toString() ?? '').isNotEmpty;

    return Material(
      color: const Color(0xFF0B0C10),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: imageUrl.isNotEmpty
                    ? Image.network(imageUrl, fit: BoxFit.cover)
                    : Container(
                        color: Colors.white10,
                        alignment: Alignment.center,
                        child: const Icon(Icons.image_not_supported_outlined, color: Colors.white24),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$statusLabel · ❤ $likes · 👁 $reach',
                      style: const TextStyle(color: Colors.white38, fontSize: 10),
                    ),
                    if (hasPrompt)
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          tooltip: 'Copiar prompt',
                          onPressed: onCopyPrompt,
                          icon: const Icon(Icons.content_copy, size: 14, color: Colors.white38),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
