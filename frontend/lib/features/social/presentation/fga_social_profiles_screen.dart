import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_header.dart';

const Color _accent = Color(0xFFE1306C);

class FgaSocialProfilesScreen extends ConsumerStatefulWidget {
  const FgaSocialProfilesScreen({super.key});

  @override
  ConsumerState<FgaSocialProfilesScreen> createState() => _FgaSocialProfilesScreenState();
}

class _FgaSocialProfilesScreenState extends ConsumerState<FgaSocialProfilesScreen> {
  List<Map<String, dynamic>> _profiles = [];
  bool _loading = true;
  String? _error;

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
      final result = await convex.query('gt_social:listProfiles', {});
      if (!mounted) return;
      setState(() {
        _profiles = (result as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList() ?? [];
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

  Future<void> _showProfileSheet({Map<String, dynamic>? profile}) async {
    final isEdit = profile != null;
    final handleCtrl = TextEditingController(text: profile?['handle']?.toString() ?? '');
    final nameCtrl = TextEditingController(text: profile?['displayName']?.toString() ?? '');
    final bioCtrl = TextEditingController(text: profile?['bio']?.toString() ?? '');
    final notesCtrl = TextEditingController(text: profile?['notes']?.toString() ?? '');
    final followersCtrl = TextEditingController(text: '${profile?['followersCount'] ?? 0}');
    final followingCtrl = TextEditingController(text: '${profile?['followingCount'] ?? 0}');
    String? avatarUrl = profile?['avatarUrl']?.toString();
    Uint8List? pendingAvatar;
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
            Future<void> pickAvatar() async {
              final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
              if (file == null) return;
              final bytes = await file.readAsBytes();
              setSheet(() => pendingAvatar = bytes);
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isEdit ? 'EDITAR PERFIL' : 'NOVO PERFIL',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: GestureDetector(
                        onTap: saving ? null : pickAvatar,
                        child: CircleAvatar(
                          radius: 36,
                          backgroundColor: Colors.white12,
                          backgroundImage: pendingAvatar != null
                              ? MemoryImage(pendingAvatar!)
                              : (avatarUrl != null && avatarUrl!.isNotEmpty
                                      ? NetworkImage(normalizeUrl(avatarUrl))
                                      : null)
                                  as ImageProvider?,
                          child: pendingAvatar == null && (avatarUrl == null || avatarUrl!.isEmpty)
                              ? const Icon(Icons.camera_alt, color: Colors.white54)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _field(handleCtrl, 'Handle (@sem @)'),
                    const SizedBox(height: 10),
                    _field(nameCtrl, 'Nome de exibição'),
                    const SizedBox(height: 10),
                    _field(bioCtrl, 'Bio', maxLines: 2),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _field(followersCtrl, 'Seguidores', keyboard: TextInputType.number)),
                        const SizedBox(width: 10),
                        Expanded(child: _field(followingCtrl, 'Seguindo', keyboard: TextInputType.number)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _field(notesCtrl, 'Notas internas', maxLines: 2),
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
                                  if (handleCtrl.text.trim().isEmpty) return;
                                  setSheet(() => saving = true);
                                  try {
                                    if (pendingAvatar != null) {
                                      final token = ref.read(authTokenProvider);
                                      if (token == null) throw Exception('Sessão expirada');
                                      avatarUrl = normalizeUrl(await ref.read(authServiceProvider).uploadFile(
                                            token: token,
                                            fileBytes: pendingAvatar!,
                                            filename: 'social_avatar_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                          ));
                                    }
                                    final convex = ref.read(convexClientProvider);
                                    if (isEdit) {
                                      await convex.mutation('gt_social:updateProfile', {
                                        'id': profile['_id'],
                                        'platform': 'instagram',
                                        'handle': handleCtrl.text.trim(),
                                        'displayName': nameCtrl.text.trim(),
                                        'avatarUrl': avatarUrl,
                                        'bio': bioCtrl.text.trim(),
                                        'notes': notesCtrl.text.trim(),
                                      });
                                      await convex.mutation('gt_social:updateProfileStats', {
                                        'id': profile['_id'],
                                        'followersCount': int.tryParse(followersCtrl.text.trim()) ?? 0,
                                        'followingCount': int.tryParse(followingCtrl.text.trim()) ?? 0,
                                      });
                                    } else {
                                      await convex.mutation('gt_social:createProfile', {
                                        'platform': 'instagram',
                                        'handle': handleCtrl.text.trim(),
                                        'displayName': nameCtrl.text.trim(),
                                        'avatarUrl': avatarUrl,
                                        'bio': bioCtrl.text.trim(),
                                        'notes': notesCtrl.text.trim(),
                                        'followersCount': int.tryParse(followersCtrl.text.trim()) ?? 0,
                                        'followingCount': int.tryParse(followingCtrl.text.trim()) ?? 0,
                                      });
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

    handleCtrl.dispose();
    nameCtrl.dispose();
    bioCtrl.dispose();
    notesCtrl.dispose();
    followersCtrl.dispose();
    followingCtrl.dispose();

    if (result == 'delete' && profile != null) {
      try {
        await ref.read(convexClientProvider).mutation('gt_social:removeProfile', {'id': profile['_id']});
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

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
      filled: true,
      fillColor: const Color(0xFF0B0C10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label, {
    int maxLines = 1,
    TextInputType? keyboard,
  }) {
    return TextField(
      controller: ctrl,
      maxLines: maxLines,
      keyboardType: keyboard,
      style: const TextStyle(color: Colors.white),
      decoration: _decoration(label),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showProfileSheet(),
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: const Text('Novo perfil'),
        ),
        appBar: FlowHeader(
          title: 'REDES SOCIAIS',
          icon: Icons.camera_alt_outlined,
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
                  : _profiles.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.photo_camera_outlined, size: 48, color: _accent.withValues(alpha: 0.5)),
                              const SizedBox(height: 12),
                              const Text('Nenhum perfil ainda.', style: TextStyle(color: Colors.white54)),
                              TextButton(
                                onPressed: () => _showProfileSheet(),
                                child: const Text('Criar primeiro perfil', style: TextStyle(color: _accent)),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: _accent,
                          onRefresh: _fetch,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                            itemCount: _profiles.length,
                            itemBuilder: (context, index) {
                              final p = _profiles[index];
                              final handle = p['handle']?.toString() ?? '';
                              final name = p['displayName']?.toString() ?? handle;
                              final avatar = normalizeUrl(p['avatarUrl']?.toString());
                              final followers = p['followersCount'] ?? 0;
                              final posts = p['postsCount'] ?? 0;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0B0C10),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white10),
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  leading: CircleAvatar(
                                    backgroundColor: _accent.withValues(alpha: 0.2),
                                    backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
                                    child: avatar.isEmpty
                                        ? Text(
                                            handle.isNotEmpty ? handle[0].toUpperCase() : '?',
                                            style: const TextStyle(color: _accent, fontWeight: FontWeight.bold),
                                          )
                                        : null,
                                  ),
                                  title: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  subtitle: Text(
                                    '@$handle · $followers seguidores · $posts posts',
                                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.edit_outlined, color: Colors.white38, size: 18),
                                    onPressed: () => _showProfileSheet(profile: p),
                                  ),
                                  onTap: () async {
                                    await context.push('/admin/social/${p['_id']}');
                                    if (mounted) _fetch();
                                  },
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ),
    );
  }
}
