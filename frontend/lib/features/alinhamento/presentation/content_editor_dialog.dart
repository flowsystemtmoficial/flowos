import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/utils/file_downloader.dart';
import '../data/business_contents.dart';
import 'alinhamento_theme.dart';

Future<void> showContentEditorDialog(
  BuildContext context, {
  BusinessContent? content,
  VoidCallback? onSaved,
}) =>
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => ContentEditorDialog(content: content, onSaved: onSaved),
    );

class ContentEditorDialog extends ConsumerStatefulWidget {
  final BusinessContent? content;
  final VoidCallback? onSaved;
  const ContentEditorDialog({super.key, this.content, this.onSaved});

  @override
  ConsumerState<ContentEditorDialog> createState() => _ContentEditorDialogState();
}

class _ContentEditorDialogState extends ConsumerState<ContentEditorDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _objectiveCtrl;
  late final TextEditingController _visualIdeaCtrl;
  late final TextEditingController _readyTextCtrl;
  late final TextEditingController _callToActionCtrl;

  late String _status;
  late String _contentType;
  late List<Map<String, dynamic>> _attachments;

  bool _busy = false;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.content;
    _titleCtrl = TextEditingController(text: c?.title ?? '');
    _objectiveCtrl = TextEditingController(text: c?.objective ?? '');
    _visualIdeaCtrl = TextEditingController(text: c?.visualIdea ?? '');
    _readyTextCtrl = TextEditingController(text: c?.readyText ?? '');
    _callToActionCtrl = TextEditingController(text: c?.callToAction ?? '');
    _status = c?.status ?? 'a_fazer';
    _contentType = c?.contentType ?? 'imagem';
    _attachments = c != null ? List<Map<String, dynamic>>.from(c.attachments) : [];
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _objectiveCtrl.dispose();
    _visualIdeaCtrl.dispose();
    _readyTextCtrl.dispose();
    _callToActionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImages() async {
    setState(() => _uploading = true);
    try {
      final picker = ImagePicker();
      final images = await picker.pickMultiImage();

      if (images.isEmpty) {
        setState(() => _uploading = false);
        return;
      }

      final client = ref.read(convexClientProvider);
      final uploadUrl = '${client.url}/api/convex_upload';

      for (final file in images) {
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;

        final ext = file.name.split('.').last.toLowerCase();
        final mime = ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg');

        final response = await http.post(
          Uri.parse(uploadUrl),
          headers: {'Content-Type': mime},
          body: bytes,
        );

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final storageId = data['storageId']?.toString();
          if (storageId != null) {
            final fullUrl = '${client.url}/uploads/$storageId';
            _attachments.add({
              'storageId': storageId,
              'url': fullUrl,
              'name': file.name,
              'size': bytes.length,
            });
          }
        } else {
          throw Exception('Falha ao enviar arquivo "${file.name}": HTTP ${response.statusCode}');
        }
      }

      setState(() {
        _uploading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _uploading = false;
          _error = 'Erro no upload: ${e.toString().replaceAll('Exception:', '').trim()}';
        });
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final payload = {
        if (widget.content?.id != null) 'id': widget.content!.id,
        if (widget.content?.revision != null) 'revision': widget.content!.revision,
        'title': _titleCtrl.text.trim(),
        'objective': _objectiveCtrl.text.trim(),
        'visual_idea': _visualIdeaCtrl.text.trim(),
        'ready_text': _readyTextCtrl.text.trim(),
        'call_to_action': _callToActionCtrl.text.trim(),
        'status': _status,
        'content_type': _contentType,
        'attachments': _attachments,
      };

      await ref.read(businessContentRepositoryProvider).save(payload);
      if (mounted) {
        widget.onSaved?.call();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString().replaceAll('Exception:', '').trim();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.content != null;

    return Dialog(
      backgroundColor: const Color(0xFF13151D),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Colors.white12),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Cabeçalho do Dialog
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEC4899).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.post_add_rounded, color: Color(0xFFEC4899), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEdit ? 'Editar Conteúdo' : 'Novo Conteúdo de Marketing',
                            style: alnText(17, weight: FontWeight.w800),
                          ),
                          Text(
                            'Planeje objetivo, ideia visual, copy pronta, CTA e imagens anexadas',
                            style: alnText(12, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white60),
                      onPressed: _busy ? null : () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                    ),
                    child: Text(_error!, style: alnText(12, color: const Color(0xFFFCA5A5))),
                  ),
                  const SizedBox(height: 16),
                ],

                // 1. TÍTULO DO CONTEÚDO
                TextFormField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: '1. Título do Conteúdo *',
                    hintText: 'Ex.: Carrossel: Como a IA reduz em 70% o tempo de resposta',
                    prefixIcon: Icon(Icons.title_rounded, size: 18),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Informe o título do conteúdo' : null,
                ),
                const SizedBox(height: 14),

                // 2. TIPO E STATUS (SELETORES)
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _contentType,
                        decoration: const InputDecoration(
                          labelText: 'Tipo de Mídia',
                          prefixIcon: Icon(Icons.perm_media_outlined, size: 18),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'imagem',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.image_outlined, size: 16, color: Color(0xFF38BDF8)),
                                SizedBox(width: 8),
                                Flexible(child: Text('Imagem / Carrossel', overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'video',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.videocam_outlined, size: 16, color: Color(0xFFA78BFA)),
                                SizedBox(width: 8),
                                Flexible(child: Text('Vídeo / Reels / Shorts', overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _contentType = v ?? 'imagem'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _status,
                        decoration: const InputDecoration(
                          labelText: 'Status do Conteúdo',
                          prefixIcon: Icon(Icons.flag_outlined, size: 18),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'a_fazer',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.hourglass_empty_rounded, size: 16, color: Color(0xFFFBBF24)),
                                SizedBox(width: 8),
                                Flexible(child: Text('A Fazer (Ideia)', overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'pronto',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle_outline_rounded, size: 16, color: Color(0xFF38BDF8)),
                                SizedBox(width: 8),
                                Flexible(child: Text('Pronto (Aprovado)', overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'publicado',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.done_all_rounded, size: 16, color: Color(0xFF10B981)),
                                SizedBox(width: 8),
                                Flexible(child: Text('Publicado', overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'arquivado',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.archive_outlined, size: 16, color: Colors.white38),
                                SizedBox(width: 8),
                                Flexible(child: Text('Arquivado', overflow: TextOverflow.ellipsis)),
                              ],
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _status = v ?? 'a_fazer'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 3. OBJETIVO
                TextFormField(
                  controller: _objectiveCtrl,
                  decoration: const InputDecoration(
                    labelText: '2. Objetivo Estratégico',
                    hintText: 'Ex.: Gerar autoridade para gestores e atrair mensagens no direct',
                    prefixIcon: Icon(Icons.flag_circle_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 14),

                // 4. IDEIA VISUAL
                TextFormField(
                  controller: _visualIdeaCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '3. Ideia Visual / Direção de Arte',
                    hintText: 'Ex.: Fundo escuro com mockup de tela celular mostrando o dashboard do FlowOS e prints de métricas neon',
                    prefixIcon: Icon(Icons.palette_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 14),

                // 5. TEXTO PRONTO (COPY)
                TextFormField(
                  controller: _readyTextCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: '4. Texto Pronto (Copy / Legenda da Postagem)',
                    hintText: 'Escreva ou cole a legenda completa pronta para ser copiada e postada...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 14),

                // 6. CHAMADA PARA AÇÃO (CTA)
                TextFormField(
                  controller: _callToActionCtrl,
                  decoration: const InputDecoration(
                    labelText: '5. Chamada para Ação (CTA)',
                    hintText: 'Ex.: Comente "INFRA" para receber o diagnóstico gratuito no direct',
                    prefixIcon: Icon(Icons.touch_app_outlined, size: 18, color: Color(0xFFEC4899)),
                  ),
                ),
                const SizedBox(height: 20),

                // 7. ÁREA DE ANEXOS / IMAGENS
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1117),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEC4899).withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.image_search_rounded, color: Color(0xFFEC4899), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'IMAGENS & ANEXOS DO CONTEÚDO',
                              style: alnText(12, weight: FontWeight.w800, color: const Color(0xFFEC4899)),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: (_busy || _uploading) ? null : _pickAndUploadImages,
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFEC4899)),
                              foregroundColor: const Color(0xFFEC4899),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: _uploading
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFEC4899)))
                                : const Icon(Icons.attach_file_rounded, size: 16),
                            label: Text(_uploading ? 'Enviando...' : 'Anexar Imagens'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Anexe imagens, mockups ou criativos para salvar e baixar quando quiser',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                      const SizedBox(height: 12),

                      if (_attachments.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.02),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white10, style: BorderStyle.solid),
                          ),
                          child: Text(
                            'Nenhuma imagem anexada ainda. Clique em "Anexar Imagens" acima.',
                            style: alnText(11.5, color: Colors.white38),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (int i = 0; i < _attachments.length; i++)
                              _buildAttachmentThumbnail(i),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // BOTÕES DE AÇÃO
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: (_busy || _uploading) ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFEC4899),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      ),
                      icon: _busy
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.check, size: 18),
                      label: Text(
                        isEdit ? 'Salvar Alterações' : 'Criar Conteúdo',
                        style: alnText(13, weight: FontWeight.w800, color: Colors.white),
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

  Widget _buildAttachmentThumbnail(int index) {
    final att = _attachments[index];
    final url = '${att['url'] ?? ''}';
    final name = '${att['name'] ?? 'imagem_$index.jpg'}';

    return Container(
      width: 120,
      decoration: BoxDecoration(
        color: const Color(0xFF13151D),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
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
            padding: const EdgeInsets.all(6),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: alnText(10, color: Colors.white70),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                icon: const Icon(Icons.download_rounded, size: 16, color: Color(0xFF38BDF8)),
                tooltip: 'Baixar imagem',
                onPressed: () => downloadFileUniversal(url, name),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 16, color: Color(0xFFEF4444)),
                tooltip: 'Remover',
                onPressed: () {
                  setState(() {
                    _attachments.removeAt(index);
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
