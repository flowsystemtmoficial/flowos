import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/clipboard_image.dart';
import '../../../core/widgets/flow_header.dart';
import 'providers/pomodoro_provider.dart';

const Color _accent = Color(0xFF007788);
const Color _surface = Color(0xFF1F2833);

class FlowOSTaskDetailsScreen extends ConsumerStatefulWidget {
  final String taskId;
  final Map<String, dynamic>? initialTask;

  const FlowOSTaskDetailsScreen({
    super.key,
    required this.taskId,
    this.initialTask,
  });

  @override
  ConsumerState<FlowOSTaskDetailsScreen> createState() => _FlowOSTaskDetailsScreenState();
}

class _FlowOSTaskDetailsScreenState extends ConsumerState<FlowOSTaskDetailsScreen> {
  Map<String, dynamic>? _task;
  List<dynamic> _subtasks = [];
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;
  bool _isCopyingAttachment = false;
  String? _errorMessage;

  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  String _priority = 'medium';
  String _productId = 'flowos';
  DateTime? _dueAt;
  bool _clearDue = false;
  String? _attachmentUrl;
  Uint8List? _pendingBytes;
  bool _clearAttachment = false;

  static final List<Map<String, dynamic>> _allProducts = [
    {'id': 'sites', 'name': 'FGA Sites', 'color': const Color(0xFF10B981), 'icon': Icons.language},
    {'id': 'open', 'name': 'OPEN Itapipoca', 'color': const Color(0xFFFF6B35), 'icon': Icons.emoji_events_outlined},
    {'id': 'fitflow', 'name': 'FitFlow', 'color': const Color(0xFF00F0FF), 'icon': Icons.fitness_center},
    {'id': 'guardian', 'name': 'Sentinela GPS', 'color': const Color(0xFF00E5FF), 'icon': Icons.shield},
    {'id': 'barberflow', 'name': 'Agenda OS', 'color': Colors.purpleAccent, 'icon': Icons.content_cut},
    {'id': 'grillflow', 'name': 'GrillFlow', 'color': Colors.orangeAccent, 'icon': Icons.local_fire_department},
    {'id': 'flowos', 'name': 'FGA / Interno', 'color': _accent, 'icon': Icons.dashboard_customize_outlined},
  ];

  List<Map<String, dynamic>> get _products {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    return _allProducts
        .where((p) => permissions.hasFullAdmin || permissions.allowedProductIds.contains(p['id']))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    if (widget.initialTask != null) {
      _applyTask(Map<String, dynamic>.from(widget.initialTask!));
      _isLoading = false;
    }
    _load();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _applyTask(Map<String, dynamic> task) {
    _task = task;
    _subtasks = List<dynamic>.from(task['subtasks'] as List? ?? []);
    _titleCtrl.text = task['title']?.toString() ?? '';
    _descCtrl.text = task['description']?.toString() ?? '';
    _priority = task['priority']?.toString() ?? 'medium';
    _productId = task['productId']?.toString() ??
        (_products.isNotEmpty ? _products.first['id'] as String : 'flowos');
    _dueAt = _parseDueAt(task['dueAt']);
    _clearDue = false;
    _attachmentUrl = task['attachmentUrl']?.toString();
    _pendingBytes = null;
    _clearAttachment = false;
  }

  DateTime? _parseDueAt(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    if (raw is String && raw.trim().isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }

  Map<String, dynamic>? _productMeta(String? id) {
    if (id == null) return null;
    final match = _allProducts.where((p) => p['id'] == id);
    return match.isEmpty ? null : match.first;
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'proxima':
        return 'Próxima';
      case 'in_progress':
        return 'Em Progresso';
      case 'review':
        return 'Em Revisão';
      case 'done':
        return 'Concluído';
      default:
        return 'A Fazer';
    }
  }

  Color _priorityColor(String priority) {
    switch (priority) {
      case 'high':
        return Colors.redAccent;
      case 'low':
        return Colors.greenAccent;
      default:
        return Colors.blueAccent;
    }
  }

  String _priorityLabel(String priority) {
    switch (priority) {
      case 'high':
        return 'Alta';
      case 'low':
        return 'Baixa';
      default:
        return 'Média';
    }
  }

  String _formatDue(DateTime? due) {
    if (due == null) return 'Sem prazo';
    return '${due.day.toString().padLeft(2, '0')}/${due.month.toString().padLeft(2, '0')}/${due.year}';
  }

  bool _isOverdue(Map<String, dynamic> task) {
    final due = _parseDueAt(task['dueAt']);
    if (due == null || task['status'] == 'done') return false;
    final today = DateTime.now();
    final dueDay = DateTime(due.year, due.month, due.day);
    final todayDay = DateTime(today.year, today.month, today.day);
    return dueDay.isBefore(todayDay);
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = _task == null;
      _errorMessage = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:get', {'id': widget.taskId});
      if (!mounted) return;
      if (result == null) {
        setState(() {
          _errorMessage = 'Tarefa não encontrada.';
          _isLoading = false;
        });
        return;
      }
      setState(() {
        _applyTask(Map<String, dynamic>.from(result as Map));
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<String?> _uploadAttachment(Uint8List bytes) async {
    final token = ref.read(authTokenProvider);
    if (token == null || token.isEmpty) {
      throw Exception('Sessão expirada. Faça login novamente.');
    }
    return ref.read(authServiceProvider).uploadFile(
          token: token,
          fileBytes: bytes,
          filename: 'task_${DateTime.now().millisecondsSinceEpoch}.png',
        );
  }

  Future<void> _updateStatus(String status) async {
    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:updateStatus', {'id': widget.taskId, 'status': status});
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar status: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _saveEdit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o título.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      var attachmentUrl = _attachmentUrl;
      if (_pendingBytes != null) {
        attachmentUrl = await _uploadAttachment(_pendingBytes!);
      }

      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:update', {
        'id': widget.taskId,
        'title': title,
        'description': _descCtrl.text.trim(),
        'priority': _priority,
        'productId': _productId,
        'dueAt': _clearDue ? null : _dueAt?.millisecondsSinceEpoch,
        if (_clearAttachment || _pendingBytes != null || attachmentUrl != null)
          'attachmentUrl': _clearAttachment ? null : attachmentUrl,
      });

      if (!mounted) return;
      setState(() => _isEditing = false);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tarefa salva.'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteTask() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Excluir tarefa?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Esta ação não pode ser desfeita.',
          style: TextStyle(color: Colors.white70),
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

    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:remove', {'id': widget.taskId});
      if (!mounted) return;
      context.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _copyAttachment(String url) async {
    if (_isCopyingAttachment) return;
    setState(() => _isCopyingAttachment = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        throw Exception('Falha ao baixar a imagem.');
      }
      final png = await _toPngBytes(response.bodyBytes);
      final copied = await copyImageBytesToClipboard(png);
      if (!mounted) return;
      if (copied) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Imagem copiada. Cole com Ctrl+V.'), duration: Duration(seconds: 2)),
        );
      } else {
        await Clipboard.setData(ClipboardData(text: url));
        messenger.showSnackBar(
          const SnackBar(content: Text('Não copiou a imagem. Link do anexo copiado.')),
        );
      }
    } catch (e) {
      try {
        await Clipboard.setData(ClipboardData(text: url));
      } catch (_) {}
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Não copiou a imagem. Link copiado. $e')),
      );
    } finally {
      if (mounted) setState(() => _isCopyingAttachment = false);
    }
  }

  Future<Uint8List> _toPngBytes(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return bytes;
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _addSubtask() async {
    final titleCtrl = TextEditingController();
    String status = 'todo';
    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: _surface,
            title: const Text('Nova subtarefa', style: TextStyle(color: Colors.white)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    hintText: 'Título',
                    hintStyle: TextStyle(color: Colors.white38),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: status,
                  dropdownColor: _surface,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Status', labelStyle: TextStyle(color: Colors.white54)),
                  items: const [
                    DropdownMenuItem(value: 'todo', child: Text('A Fazer')),
                    DropdownMenuItem(value: 'in_progress', child: Text('Em Progresso')),
                    DropdownMenuItem(value: 'review', child: Text('Em Revisão')),
                    DropdownMenuItem(value: 'done', child: Text('Concluído')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => status = v);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Criar', style: TextStyle(color: _accent)),
              ),
            ],
          );
        },
      ),
    );
    final title = titleCtrl.text.trim();
    titleCtrl.dispose();
    if (created != true || title.isEmpty) return;

    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:create', {
        'title': title,
        'description': '',
        'status': status,
        'priority': _priority,
        'productId': _productId,
        'parentId': widget.taskId,
      });
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao criar subtarefa: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _enterEdit() {
    if (_task == null) return;
    _applyTask(Map<String, dynamic>.from(_task!));
    setState(() => _isEditing = true);
  }

  void _cancelEdit() {
    if (_task != null) _applyTask(Map<String, dynamic>.from(_task!));
    setState(() => _isEditing = false);
  }

  Future<void> _openSubtask(Map<String, dynamic> sub) async {
    final id = sub['_id']?.toString();
    if (id == null) return;
    await context.push('/admin/tasks/$id', extra: sub);
    if (mounted) _load();
  }

  InputDecoration _fieldDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
      filled: true,
      fillColor: const Color(0xFF0B0C10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final task = _task;
    final status = task?['status']?.toString() ?? 'todo';
    final overdue = task != null && _isOverdue(task);
    final prod = _productMeta(task?['productId']?.toString());

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: _isEditing ? 'Editar tarefa' : 'Detalhes da tarefa',
          icon: _isEditing ? Icons.edit_outlined : Icons.assignment_outlined,
          automaticallyImplyLeading: true,
          leading: IconButton(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
          actions: [
            if (task != null && !_isEditing) ...[
              IconButton(
                tooltip: ref.watch(pomodoroProvider).hasTask(widget.taskId)
                    ? 'Remover do Pomodoro'
                    : 'Incluir no Pomodoro',
                onPressed: () {
                  final pomo = ref.read(pomodoroProvider);
                  if (pomo.hasTask(widget.taskId)) {
                    pomo.removeTask(widget.taskId);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Removida da sessão de foco.'), duration: Duration(seconds: 1)),
                    );
                  } else {
                    pomo.addTask(
                      id: widget.taskId,
                      title: task['title']?.toString() ?? 'Tarefa',
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Incluída na sessão de foco.'), duration: Duration(seconds: 1)),
                    );
                  }
                },
                icon: Icon(
                  ref.watch(pomodoroProvider).hasTask(widget.taskId)
                      ? Icons.timer_off_outlined
                      : Icons.timer_outlined,
                  color: const Color(0xFFFF6B4A),
                ),
              ),
              IconButton(
                tooltip: 'Editar',
                onPressed: _isSaving ? null : _enterEdit,
                icon: const Icon(Icons.edit_outlined, color: Colors.white70),
              ),
              IconButton(
                tooltip: 'Excluir',
                onPressed: _isSaving ? null : _deleteTask,
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              ),
            ],
            if (_isEditing)
              IconButton(
                tooltip: 'Cancelar',
                onPressed: _isSaving ? null : _cancelEdit,
                icon: const Icon(Icons.close, color: Colors.white54),
              ),
            const SizedBox(width: 4),
          ],
        ),
        body: _isLoading && task == null
            ? const Center(child: CircularProgressIndicator(color: _accent))
            : _errorMessage != null && task == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent), textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          TextButton(onPressed: _load, child: const Text('Tentar novamente')),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: _accent,
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      children: [
                        if (_isSaving) const LinearProgressIndicator(color: _accent, minHeight: 2),
                        if (_isEditing) _buildEditForm() else _buildView(task!, status, overdue, prod),
                      ],
                    ),
                  ),
        bottomNavigationBar: _isEditing
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _saveEdit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _accent,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                            )
                          : Text(
                              'SALVAR',
                              style: GoogleFonts.inter(fontWeight: FontWeight.bold, letterSpacing: 0.5),
                            ),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildView(
    Map<String, dynamic> task,
    String status,
    bool overdue,
    Map<String, dynamic>? prod,
  ) {
    final due = _parseDueAt(task['dueAt']);
    final attachment = task['attachmentUrl']?.toString();
    final description = task['description']?.toString() ?? '';
    final priority = task['priority']?.toString() ?? 'medium';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (prod != null)
              _chip(
                label: prod['name'] as String,
                color: prod['color'] as Color,
                icon: prod['icon'] as IconData,
              ),
            _chip(
              label: _priorityLabel(priority),
              color: _priorityColor(priority),
              icon: Icons.flag_rounded,
            ),
            if (due != null)
              _chip(
                label: _formatDue(due),
                color: overdue ? Colors.redAccent : _accent,
                icon: Icons.event_outlined,
              ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          task['title']?.toString() ?? '',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 20),
        Text('STATUS', style: _sectionLabel),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in const [
              ('todo', 'A Fazer'),
              ('proxima', 'Próxima'),
              ('in_progress', 'Em Progresso'),
              ('review', 'Em Revisão'),
              ('done', 'Concluído'),
            ])
              ChoiceChip(
                label: Text(entry.$2),
                selected: status == entry.$1,
                onSelected: _isSaving
                    ? null
                    : (_) {
                        if (status != entry.$1) _updateStatus(entry.$1);
                      },
                selectedColor: _accent.withValues(alpha: 0.35),
                backgroundColor: const Color(0xFF0B0C10),
                labelStyle: TextStyle(
                  color: status == entry.$1 ? Colors.white : Colors.white54,
                  fontSize: 12,
                  fontWeight: status == entry.$1 ? FontWeight.bold : FontWeight.normal,
                ),
                side: BorderSide(
                  color: status == entry.$1 ? _accent : Colors.white12,
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Builder(
          builder: (context) {
            final inSession = ref.watch(pomodoroProvider).hasTask(widget.taskId);
            return SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () {
                  final pomo = ref.read(pomodoroProvider);
                  if (!inSession) {
                    pomo.addTask(
                      id: widget.taskId,
                      title: task['title']?.toString() ?? 'Tarefa',
                    );
                  }
                  context.push('/admin/tasks/pomodoro');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B4A),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: Icon(inSession ? Icons.timer : Icons.playlist_add_check),
                label: Text(
                  inSession ? 'ABRIR SESSÃO POMODORO' : 'INCLUIR NO POMODORO',
                  style: GoogleFonts.inter(fontWeight: FontWeight.bold, letterSpacing: 0.4),
                ),
              ),
            );
          },
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: Text('DESCRIÇÃO', style: _sectionLabel)),
              IconButton(
                tooltip: 'Copiar descrição',
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: description));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Descrição copiada.'), duration: Duration(seconds: 1)),
                  );
                },
                icon: const Icon(Icons.copy_outlined, color: Colors.white54, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _surface.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Text(
              description,
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 14, height: 1.45),
            ),
          ),
        ],
        if (attachment != null && attachment.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(child: Text('ANEXO', style: _sectionLabel)),
              IconButton(
                tooltip: 'Copiar imagem',
                onPressed: _isCopyingAttachment ? null : () => _copyAttachment(attachment),
                icon: _isCopyingAttachment
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54),
                      )
                    : const Icon(Icons.copy_outlined, color: Colors.white54, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220, maxHeight: 140),
                child: Image.network(
                  attachment,
                  fit: BoxFit.cover,
                  width: 220,
                  height: 140,
                  errorBuilder: (_, _, _) => Container(
                    width: 220,
                    height: 80,
                    alignment: Alignment.center,
                    color: Colors.black26,
                    child: const Text('Falha ao carregar anexo', style: TextStyle(color: Colors.white54)),
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(child: Text('SUBTAREFAS', style: _sectionLabel)),
            TextButton.icon(
              onPressed: _isSaving ? null : _addSubtask,
              icon: const Icon(Icons.add, size: 16, color: _accent),
              label: const Text('Adicionar', style: TextStyle(color: _accent)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_subtasks.isEmpty)
          Text(
            'Nenhuma subtarefa.',
            style: GoogleFonts.inter(color: Colors.white38, fontSize: 13),
          )
        else
          ..._subtasks.map((raw) {
            final sub = Map<String, dynamic>.from(raw as Map);
            final done = sub['status'] == 'done';
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: _surface.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: ListTile(
                onTap: () => _openSubtask(sub),
                leading: Icon(
                  done ? Icons.check_circle : Icons.circle_outlined,
                  color: done ? _accent : Colors.white30,
                  size: 20,
                ),
                title: Text(
                  sub['title']?.toString() ?? '',
                  style: TextStyle(
                    color: done ? Colors.white54 : Colors.white,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: Text(
                  _statusLabel(sub['status']?.toString() ?? 'todo'),
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.white24),
              ),
            );
          }),
        const SizedBox(height: 24),
        Text(
          'ID: ${widget.taskId}',
          style: const TextStyle(color: Colors.white24, fontSize: 10),
        ),
      ],
    );
  }

  Widget _buildEditForm() {
    final isSubtask = (_task?['parentId']?.toString() ?? '').isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAttachmentEditor(),
        const SizedBox(height: 16),
        TextField(
          controller: _titleCtrl,
          style: const TextStyle(color: Colors.white),
          decoration: _fieldDecoration('Título'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _descCtrl,
          maxLines: 5,
          style: const TextStyle(color: Colors.white),
          decoration: _fieldDecoration('Descrição / Detalhes'),
        ),
        const SizedBox(height: 16),
        Text('Prioridade', style: _sectionLabel),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final entry in const [
              ('low', 'Baixa', Colors.greenAccent),
              ('medium', 'Média', Colors.blueAccent),
              ('high', 'Alta', Colors.redAccent),
            ]) ...[
              if (entry.$1 != 'low') const SizedBox(width: 8),
              Expanded(
                child: _priorityCard(entry.$1, entry.$2, entry.$3),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(child: Text('Produto', style: TextStyle(color: Colors.white70))),
            DropdownButton<String>(
              value: _products.any((p) => p['id'] == _productId) ? _productId : null,
              disabledHint: Text(
                _productMeta(_productId)?['name']?.toString() ?? _productId,
                style: const TextStyle(color: Colors.white54),
              ),
              dropdownColor: _surface,
              style: const TextStyle(color: Colors.white),
              items: isSubtask
                  ? null
                  : _products
                      .map(
                        (prod) => DropdownMenuItem<String>(
                          value: prod['id'] as String,
                          child: Row(
                            children: [
                              Icon(prod['icon'] as IconData, color: prod['color'] as Color, size: 14),
                              const SizedBox(width: 8),
                              Text(prod['name'] as String),
                            ],
                          ),
                        ),
                      )
                      .toList(),
              onChanged: isSubtask
                  ? null
                  : (val) {
                      if (val != null) setState(() => _productId = val);
                    },
            ),
          ],
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.event_outlined, color: _accent.withValues(alpha: 0.9)),
          title: Text(
            _dueAt == null ? 'Sem prazo' : 'Prazo: ${_formatDue(_dueAt)}',
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_dueAt != null)
                IconButton(
                  tooltip: 'Remover prazo',
                  onPressed: () => setState(() {
                    _dueAt = null;
                    _clearDue = true;
                  }),
                  icon: const Icon(Icons.clear, color: Colors.white38, size: 18),
                ),
              TextButton(
                onPressed: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _dueAt ?? now,
                    firstDate: DateTime(now.year - 1),
                    lastDate: DateTime(now.year + 5),
                    builder: (context, child) {
                      return Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: const ColorScheme.dark(
                            primary: _accent,
                            onPrimary: Colors.white,
                            surface: Color(0xFF1A1A1A),
                            onSurface: Colors.white,
                          ),
                        ),
                        child: child!,
                      );
                    },
                  );
                  if (picked != null) {
                    setState(() {
                      _dueAt = picked;
                      _clearDue = false;
                    });
                  }
                },
                child: Text(_dueAt == null ? 'Definir' : 'Alterar', style: const TextStyle(color: _accent)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAttachmentEditor() {
    Widget preview() {
      if (_pendingBytes != null) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(_pendingBytes!, height: 140, width: double.infinity, fit: BoxFit.cover),
        );
      }
      if (_attachmentUrl != null && _attachmentUrl!.isNotEmpty && !_clearAttachment) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            _attachmentUrl!,
            height: 140,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              height: 80,
              alignment: Alignment.center,
              color: Colors.black26,
              child: const Text('Falha ao carregar anexo', style: TextStyle(color: Colors.white54)),
            ),
          ),
        );
      }
      return Container(
        height: 88,
        decoration: BoxDecoration(
          color: const Color(0xFF0B0C10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        alignment: Alignment.center,
        child: Text(
          kIsWeb ? 'Anexe um print' : 'Anexe um print da reclamação/bug',
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        preview(),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: _isSaving
                  ? null
                  : () async {
                      final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
                      if (file == null) return;
                      final bytes = await file.readAsBytes();
                      setState(() {
                        _pendingBytes = bytes;
                        _clearAttachment = false;
                      });
                    },
              icon: const Icon(Icons.image_outlined, size: 16, color: _accent),
              label: const Text('Anexar', style: TextStyle(color: _accent)),
            ),
            if (_pendingBytes != null ||
                (_attachmentUrl != null && _attachmentUrl!.isNotEmpty && !_clearAttachment))
              TextButton.icon(
                onPressed: _isSaving
                    ? null
                    : () => setState(() {
                          _pendingBytes = null;
                          _clearAttachment = true;
                          _attachmentUrl = null;
                        }),
                icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                label: const Text('Remover print', style: TextStyle(color: Colors.redAccent)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _priorityCard(String value, String label, Color color) {
    final selected = _priority == value;
    return InkWell(
      onTap: () => setState(() => _priority = value),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.15) : const Color(0xFF16161C).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? color : Colors.white10, width: 2),
        ),
        child: Column(
          children: [
            Icon(selected ? Icons.check_circle : Icons.circle_outlined, color: selected ? color : Colors.white30, size: 18),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? color : Colors.white54,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip({required String label, required Color color, required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  TextStyle get _sectionLabel => GoogleFonts.inter(
        color: Colors.white54,
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.1,
      );
}
