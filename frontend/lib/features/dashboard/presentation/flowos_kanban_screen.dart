import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/clipboard_image.dart';
import '../../../core/widgets/flow_header.dart';
import 'providers/pomodoro_provider.dart';

enum _KanbanViewMode { focus, board }

enum _DueFilter { all, withDue, overdue, thisWeek }

class FlowOSKanbanScreen extends ConsumerStatefulWidget {
  const FlowOSKanbanScreen({super.key});

  @override
  ConsumerState<FlowOSKanbanScreen> createState() => _FlowOSKanbanScreenState();
}

class _FlowOSKanbanScreenState extends ConsumerState<FlowOSKanbanScreen> {
  static const _accent = Color(0xFF007788);

  List<dynamic> _tasks = [];
  bool _isLoading = true;
  String? _errorMsg;

  _KanbanViewMode _viewMode = _KanbanViewMode.focus;
  String? _selectedProductId;
  String _priorityFilter = 'all';
  _DueFilter _dueFilter = _DueFilter.all;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  StreamSubscription<Uint8List>? _pasteSub;
  bool _captureSheetOpen = false;

  final List<Map<String, dynamic>> _allProducts = [
    {
      'id': 'sites',
      'name': 'FGA Sites',
      'color': const Color(0xFF10B981),
      'icon': Icons.language,
    },
    {
      'id': 'open',
      'name': 'OPEN Itapipoca',
      'color': const Color(0xFFFF6B35),
      'icon': Icons.emoji_events_outlined,
    },
    {
      'id': 'fitflow',
      'name': 'FitFlow',
      'color': const Color(0xFF00F0FF),
      'icon': Icons.fitness_center,
    },
    {
      'id': 'guardian',
      'name': 'Sentinela GPS',
      'color': const Color(0xFF00E5FF),
      'icon': Icons.shield,
    },
    {
      'id': 'barberflow',
      'name': 'Agenda OS',
      'color': Colors.purpleAccent,
      'icon': Icons.content_cut,
    },
    {
      'id': 'grillflow',
      'name': 'GrillFlow',
      'color': Colors.orangeAccent,
      'icon': Icons.local_fire_department,
    },
    {
      'id': 'flowos',
      'name': 'FGA / Interno',
      'color': _accent,
      'icon': Icons.dashboard_customize_outlined,
    },
  ];

  List<Map<String, dynamic>> get _products {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    return _allProducts
        .where((p) => permissions.hasFullAdmin || permissions.allowedProductIds.contains(p['id']))
        .toList();
  }

  List<dynamic> get _permissionScopedTasks {
    final permissions = getPermissions(ref.read(currentUserProvider)?.email);
    if (permissions.hasFullAdmin) return _tasks;
    return _tasks.where((t) => permissions.allowedProductIds.contains(t['productId'])).toList();
  }

  @override
  void initState() {
    super.initState();
    _fetchTasks();
    _pasteSub = listenClipboardImages((bytes) {
      if (!mounted || _captureSheetOpen) return;
      _showTaskSheet(initialStatus: 'todo', initialImageBytes: bytes);
    });
  }

  @override
  void dispose() {
    _pasteSub?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  DateTime? _parseDueAt(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is num) return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw);
    }
    return null;
  }

  bool _isOverdue(dynamic task) {
    final due = _parseDueAt(task['dueAt']);
    if (due == null) return false;
    if (task['status'] == 'done') return false;
    final today = DateTime.now();
    final dueDay = DateTime(due.year, due.month, due.day);
    final todayDay = DateTime(today.year, today.month, today.day);
    return dueDay.isBefore(todayDay);
  }

  bool _isDueThisWeek(dynamic task) {
    final due = _parseDueAt(task['dueAt']);
    if (due == null) return false;
    final today = DateTime.now();
    final todayDay = DateTime(today.year, today.month, today.day);
    final end = todayDay.add(const Duration(days: 7));
    final dueDay = DateTime(due.year, due.month, due.day);
    return !dueDay.isBefore(todayDay) && dueDay.isBefore(end);
  }

  int _priorityRank(String? priority) {
    switch (priority) {
      case 'high':
        return 0;
      case 'medium':
        return 1;
      case 'low':
        return 2;
      default:
        return 3;
    }
  }

  List<dynamic> get _filteredTasks {
    final q = _searchQuery.trim().toLowerCase();
    return _permissionScopedTasks.where((t) {
      if (_selectedProductId != null && t['productId'] != _selectedProductId) return false;
      if (_priorityFilter != 'all' && (t['priority']?.toString() ?? 'medium') != _priorityFilter) {
        return false;
      }
      switch (_dueFilter) {
        case _DueFilter.withDue:
          if (_parseDueAt(t['dueAt']) == null) return false;
          break;
        case _DueFilter.overdue:
          if (!_isOverdue(t)) return false;
          break;
        case _DueFilter.thisWeek:
          if (!_isDueThisWeek(t)) return false;
          break;
        case _DueFilter.all:
          break;
      }
      if (q.isEmpty) return true;
      final hay = '${t['title'] ?? ''} ${t['description'] ?? ''}'.toLowerCase();
      return hay.contains(q);
    }).toList();
  }

  List<dynamic> get _focusTasks {
    final open = _filteredTasks.where((t) {
      final status = t['status']?.toString() ?? 'todo';
      final parent = t['parentId'];
      final isRoot = parent == null || parent.toString().isEmpty;
      return isRoot && status != 'done';
    }).toList();

    open.sort((a, b) {
      final aOver = _isOverdue(a);
      final bOver = _isOverdue(b);
      if (aOver != bOver) return aOver ? -1 : 1;

      final aDue = _parseDueAt(a['dueAt']);
      final bDue = _parseDueAt(b['dueAt']);
      if (aDue != null && bDue != null) {
        final byDue = aDue.compareTo(bDue);
        if (byDue != 0) return byDue;
      } else if (aDue != null) {
        return -1;
      } else if (bDue != null) {
        return 1;
      }

      final byPriority = _priorityRank(a['priority']?.toString()).compareTo(_priorityRank(b['priority']?.toString()));
      if (byPriority != 0) return byPriority;

      final aCreated = a['createdAt'];
      final bCreated = b['createdAt'];
      if (aCreated is num && bCreated is num) return bCreated.compareTo(aCreated);
      return 0;
    });

    return open;
  }

  Future<void> _fetchTasks() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:list', {});
      if (!mounted) return;
      setState(() {
        _tasks = (result as List?) ?? [];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _updateTaskStatus(String id, String status) async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:updateStatus', {'id': id, 'status': status});
      await _fetchTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar status: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  String _nextStatus(String status) {
    switch (status) {
      case 'todo':
        return 'in_progress';
      case 'in_progress':
        return 'review';
      case 'review':
        return 'done';
      default:
        return 'done';
    }
  }

  Future<void> _deleteTask(String id) async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:remove', {'id': id});
      await _fetchTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir tarefa: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  Future<String?> _uploadAttachment(Uint8List bytes) async {
    final token = ref.read(authTokenProvider);
    if (token == null || token.isEmpty) {
      throw Exception('Sessão expirada. Faça login novamente.');
    }
    final auth = ref.read(authServiceProvider);
    return auth.uploadFile(
      token: token,
      fileBytes: bytes,
      filename: 'task_${DateTime.now().millisecondsSinceEpoch}.png',
    );
  }

  Future<void> _saveTask({
    String? taskId,
    required String title,
    required String description,
    required String status,
    required String priority,
    required String productId,
    DateTime? dueAt,
    String? parentId,
    bool clearDue = false,
    String? attachmentUrl,
    bool clearAttachment = false,
  }) async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      if (taskId == null) {
        await convex.mutation('gt_tasks:create', {
          'title': title,
          'description': description,
          'status': status,
          'priority': priority,
          'productId': productId,
          if (parentId != null) 'parentId': parentId,
          if (dueAt != null) 'dueAt': dueAt.millisecondsSinceEpoch,
          if (clearDue) 'dueAt': null,
          if (attachmentUrl != null) 'attachmentUrl': attachmentUrl,
        });
      } else {
        await convex.mutation('gt_tasks:update', {
          'id': taskId,
          'title': title,
          'description': description,
          'priority': priority,
          'productId': productId,
          'dueAt': clearDue ? null : dueAt?.millisecondsSinceEpoch,
          if (clearAttachment || attachmentUrl != null)
            'attachmentUrl': clearAttachment ? null : attachmentUrl,
        });
      }
      await _fetchTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar tarefa: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  Map<String, dynamic>? _productMeta(String? productId) {
    if (productId == null) return null;
    final match = _allProducts.where((p) => p['id'] == productId);
    return match.isEmpty ? null : match.first;
  }

  String _dueBadgeLabel(DateTime? due, {required bool overdue}) {
    if (due == null) return '';
    if (overdue) return 'Venceu';
    final today = DateTime.now();
    final dueDay = DateTime(due.year, due.month, due.day);
    final todayDay = DateTime(today.year, today.month, today.day);
    final diff = dueDay.difference(todayDay).inDays;
    if (diff == 0) return 'Hoje';
    if (diff == 1) return 'Amanhã';
    if (diff > 1 && diff <= 7) return 'Em ${diff}d';
    return '${due.day.toString().padLeft(2, '0')}/${due.month.toString().padLeft(2, '0')}';
  }

  String _statusLabel(String status) {
    switch (status) {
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

  Future<void> _openTaskDetails(Map<String, dynamic> task) async {
    final id = task['_id']?.toString();
    if (id == null || id.isEmpty) return;
    await context.push('/admin/tasks/$id', extra: task);
    if (mounted) await _fetchTasks();
  }

  Future<void> _showTaskSheet({
    Map<String, dynamic>? task,
    String initialStatus = 'todo',
    String? parentId,
    Uint8List? initialImageBytes,
  }) async {
    final isEdit = task != null;
    final titleController = TextEditingController(text: task?['title']?.toString() ?? '');
    final descController = TextEditingController(text: task?['description']?.toString() ?? '');
    String priority = task?['priority']?.toString() ?? (initialImageBytes != null ? 'high' : 'medium');
    DateTime? dueAt = _parseDueAt(task?['dueAt']);
    bool clearDue = false;

    String? existingAttachmentUrl = task?['attachmentUrl']?.toString();
    Uint8List? pendingBytes = initialImageBytes;
    bool clearAttachment = false;
    bool uploading = false;

    String? parentProductId;
    if (parentId != null) {
      for (final t in _permissionScopedTasks) {
        if (t['_id'] == parentId) {
          parentProductId = t['productId'] as String?;
          break;
        }
      }
    }

    String dialogProductId = task?['productId'] as String? ??
        parentProductId ??
        _selectedProductId ??
        (_products.isNotEmpty ? _products.first['id'] as String : 'fitflow');

    _captureSheetOpen = true;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1F2833),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> pickFromGallery() async {
              final picker = ImagePicker();
              final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
              if (file == null) return;
              final bytes = await file.readAsBytes();
              setSheetState(() {
                pendingBytes = bytes;
                clearAttachment = false;
              });
            }

            Widget preview() {
              if (pendingBytes != null) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(pendingBytes!, height: 140, width: double.infinity, fit: BoxFit.cover),
                );
              }
              if (existingAttachmentUrl != null && existingAttachmentUrl!.isNotEmpty && !clearAttachment) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    existingAttachmentUrl!,
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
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
                  kIsWeb ? 'Ctrl+V para colar print · ou anexar' : 'Anexe um print da reclamação/bug',
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      isEdit
                          ? 'EDITAR TAREFA'
                          : (initialImageBytes != null
                              ? 'CAPTURA RÁPIDA'
                              : (parentId != null ? 'NOVA SUBTAREFA' : 'NOVA TAREFA')),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 12),
                    preview(),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: uploading ? null : pickFromGallery,
                          icon: const Icon(Icons.image_outlined, size: 16, color: _accent),
                          label: const Text('Anexar', style: TextStyle(color: _accent)),
                        ),
                        if (pendingBytes != null ||
                            (existingAttachmentUrl != null &&
                                existingAttachmentUrl!.isNotEmpty &&
                                !clearAttachment))
                          TextButton.icon(
                            onPressed: uploading
                                ? null
                                : () => setSheetState(() {
                                      pendingBytes = null;
                                      clearAttachment = true;
                                      existingAttachmentUrl = null;
                                    }),
                            icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                            label: const Text('Remover print', style: TextStyle(color: Colors.redAccent)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      autofocus: initialImageBytes != null,
                      style: const TextStyle(color: Colors.white),
                      decoration: _fieldDecoration('Título (ex: bug login FitFlow)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descController,
                      maxLines: 3,
                      style: const TextStyle(color: Colors.white),
                      decoration: _fieldDecoration('Descrição / Detalhes'),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(child: Text('Prioridade', style: TextStyle(color: Colors.white70))),
                        DropdownButton<String>(
                          value: priority,
                          dropdownColor: const Color(0xFF1F2833),
                          style: const TextStyle(color: Colors.white),
                          items: const [
                            DropdownMenuItem(value: 'low', child: Text('Baixa', style: TextStyle(color: Colors.greenAccent))),
                            DropdownMenuItem(value: 'medium', child: Text('Média', style: TextStyle(color: Colors.blueAccent))),
                            DropdownMenuItem(value: 'high', child: Text('Alta', style: TextStyle(color: Colors.redAccent))),
                          ],
                          onChanged: (val) {
                            if (val != null) setSheetState(() => priority = val);
                          },
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        const Expanded(child: Text('Produto', style: TextStyle(color: Colors.white70))),
                        DropdownButton<String>(
                          value: dialogProductId,
                          disabledHint: Text(
                            _productMeta(dialogProductId)?['name']?.toString() ?? dialogProductId,
                            style: const TextStyle(color: Colors.white54),
                          ),
                          dropdownColor: const Color(0xFF1F2833),
                          style: const TextStyle(color: Colors.white),
                          items: parentId != null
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
                          onChanged: parentId != null
                              ? null
                              : (val) {
                                  if (val != null) setSheetState(() => dialogProductId = val);
                                },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.event_outlined, color: _accent.withValues(alpha: 0.9)),
                      title: Text(
                        dueAt == null
                            ? 'Sem prazo'
                            : 'Prazo: ${dueAt!.day.toString().padLeft(2, '0')}/${dueAt!.month.toString().padLeft(2, '0')}/${dueAt!.year}',
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (dueAt != null)
                            IconButton(
                              tooltip: 'Remover prazo',
                              onPressed: () => setSheetState(() {
                                dueAt = null;
                                clearDue = true;
                              }),
                              icon: const Icon(Icons.clear, color: Colors.white38, size: 18),
                            ),
                          TextButton(
                            onPressed: () async {
                              final now = DateTime.now();
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: dueAt ?? now,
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
                                setSheetState(() {
                                  dueAt = picked;
                                  clearDue = false;
                                });
                              }
                            },
                            child: Text(dueAt == null ? 'Definir' : 'Alterar', style: TextStyle(color: _accent)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (isEdit)
                          IconButton(
                            onPressed: uploading ? null : () => Navigator.pop(ctx, 'delete'),
                            tooltip: 'Excluir',
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          ),
                        const Spacer(),
                        TextButton(
                          onPressed: uploading ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: uploading
                              ? null
                              : () async {
                                  if (titleController.text.trim().isEmpty) return;
                                  if (pendingBytes != null) {
                                    setSheetState(() => uploading = true);
                                    try {
                                      final url = await _uploadAttachment(pendingBytes!);
                                      existingAttachmentUrl = url;
                                      pendingBytes = null;
                                      clearAttachment = false;
                                    } catch (e) {
                                      setSheetState(() => uploading = false);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Falha no upload: $e'),
                                            backgroundColor: Colors.redAccent,
                                          ),
                                        );
                                      }
                                      return;
                                    }
                                    setSheetState(() => uploading = false);
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx, 'save');
                                },
                          style: ElevatedButton.styleFrom(backgroundColor: _accent),
                          child: uploading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                                )
                              : Text(
                                  isEdit ? 'Salvar' : 'Criar',
                                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                                ),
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
    _captureSheetOpen = false;

    if (result == 'delete' && task != null) {
      await _deleteTask(task['_id'] as String);
      titleController.dispose();
      descController.dispose();
      return;
    }

    if (result == 'save') {
      await _saveTask(
        taskId: task?['_id'] as String?,
        title: titleController.text.trim(),
        description: descController.text.trim(),
        status: task?['status']?.toString() ?? initialStatus,
        priority: priority,
        productId: dialogProductId,
        dueAt: dueAt,
        parentId: parentId,
        clearDue: clearDue && dueAt == null,
        attachmentUrl: clearAttachment ? null : existingAttachmentUrl,
        clearAttachment: clearAttachment,
      );
    }

    titleController.dispose();
    descController.dispose();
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

  Widget _attachmentThumb(String? url, {double height = 72}) {
    if (url == null || url.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showTaskSheet(initialStatus: 'todo'),
          backgroundColor: _accent,
          foregroundColor: Colors.black,
          icon: const Icon(Icons.flash_on),
          label: Text(kIsWeb ? 'Captura (Ctrl+V)' : 'Captura rápida'),
        ),
        appBar: FlowHeader(
          title: 'KANBAN DE TAREFAS',
          icon: Icons.assignment_rounded,
          automaticallyImplyLeading: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          actions: [
            IconButton(
              tooltip: 'Pomodoro',
              onPressed: () => context.push('/admin/tasks/pomodoro'),
              icon: const Icon(Icons.timer_outlined, color: Color(0xFFFF6B4A)),
            ),
            IconButton(
              tooltip: 'Pulso da Semana',
              onPressed: () => context.push('/admin/tasks/week'),
              icon: const Icon(Icons.monitor_heart_outlined, color: Colors.white70),
            ),
            IconButton(
              tooltip: 'Nova tarefa',
              onPressed: () => _showTaskSheet(initialStatus: 'todo'),
              icon: const Icon(Icons.add, color: Colors.white),
            ),
          ],
        ),
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: _accent))
              : _errorMsg != null
                  ? Center(child: Text('Erro: $_errorMsg', style: const TextStyle(color: Colors.redAccent)))
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildPomodoroBanner(),
                          _buildViewToggle(),
                          const SizedBox(height: 10),
                          _buildCounters(),
                          const SizedBox(height: 10),
                          _buildSearchField(),
                          const SizedBox(height: 10),
                          _buildProductFilterBar(),
                          const SizedBox(height: 8),
                          _buildPriorityDueFilters(),
                          if (kIsWeb) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Dica: na tela do Kanban, Ctrl+V cola o print e abre captura rápida.',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 11),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Expanded(
                            child: _viewMode == _KanbanViewMode.focus ? _buildFocusView() : _buildBoardView(),
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _buildPomodoroBanner() {
    final session = ref.watch(pomodoroProvider).session;
    final idleFresh = !session.isRunning &&
        session.phase == PomodoroPhase.focus &&
        session.remainingSeconds == PomodoroController.focusSeconds &&
        session.completedFocus == 0 &&
        (session.taskId == null);
    if (idleFresh) return const SizedBox.shrink();

    final color = session.phase == PomodoroPhase.focus ? const Color(0xFFFF6B4A) : const Color(0xFF2DD4BF);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.push('/admin/tasks/pomodoro'),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(
                  session.isRunning ? Icons.timer : Icons.timer_outlined,
                  color: color,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${session.phaseLabel} · ${session.mmss}'
                    '${session.taskTitle != null && session.taskTitle!.isNotEmpty ? ' · ${session.taskTitle}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
                Icon(Icons.chevron_right, color: color.withValues(alpha: 0.8), size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildViewToggle() {
    return Row(
      children: [
        Expanded(child: _viewChip('Foco', _KanbanViewMode.focus, Icons.bolt_outlined)),
        const SizedBox(width: 8),
        Expanded(child: _viewChip('Board', _KanbanViewMode.board, Icons.view_column_outlined)),
        const SizedBox(width: 8),
        Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => context.push('/admin/tasks/week'),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0C10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.monitor_heart_outlined, size: 16, color: Colors.white54),
                    SizedBox(width: 6),
                    Text(
                      'Semana',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _viewChip(String label, _KanbanViewMode mode, IconData icon) {
    final selected = _viewMode == mode;
    return InkWell(
      onTap: () => setState(() => _viewMode = mode),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.2) : const Color(0xFF0B0C10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? _accent : Colors.white12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? _accent : Colors.white54),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? _accent : Colors.white70,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCounters() {
    final scoped = _permissionScopedTasks;
    int countStatus(String s) => scoped.where((t) => (t['status']?.toString() ?? 'todo') == s).length;
    final overdue = scoped.where(_isOverdue).length;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _counterChip('Fazer', countStatus('todo'), Colors.blueGrey),
        _counterChip('Progresso', countStatus('in_progress'), Colors.amber),
        _counterChip('Revisão', countStatus('review'), Colors.purpleAccent),
        _counterChip('Feito', countStatus('done'), _accent),
        if (overdue > 0) _counterChip('Atrasadas', overdue, Colors.redAccent),
      ],
    );
  }

  Widget _counterChip(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label $count',
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchCtrl,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      onChanged: (v) => setState(() => _searchQuery = v),
      decoration: InputDecoration(
        hintText: 'Buscar tarefa...',
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35)),
        prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 20),
        filled: true,
        fillColor: const Color(0xFF0B0C10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildProductFilterBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _productChip(null, 'Todos', Icons.apps, Colors.white54),
          ..._products.map(
            (p) => Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _productChip(p['id'] as String, p['name'] as String, p['icon'] as IconData, p['color'] as Color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _productChip(String? id, String label, IconData icon, Color color) {
    final selected = _selectedProductId == id;
    return InkWell(
      onTap: () => setState(() => _selectedProductId = id),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : const Color(0xFF0B0C10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? color : Colors.white12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: selected ? color : Colors.white54),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: selected ? color : Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _buildPriorityDueFilters() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _filterChip('Prio: todas', _priorityFilter == 'all', () => setState(() => _priorityFilter = 'all')),
        _filterChip('Alta', _priorityFilter == 'high', () => setState(() => _priorityFilter = 'high'), color: Colors.redAccent),
        _filterChip('Média', _priorityFilter == 'medium', () => setState(() => _priorityFilter = 'medium'), color: Colors.blueAccent),
        _filterChip('Baixa', _priorityFilter == 'low', () => setState(() => _priorityFilter = 'low'), color: Colors.greenAccent),
        _filterChip('Com prazo', _dueFilter == _DueFilter.withDue, () => setState(() => _dueFilter = _DueFilter.withDue)),
        _filterChip('Atrasadas', _dueFilter == _DueFilter.overdue, () => setState(() => _dueFilter = _DueFilter.overdue), color: Colors.redAccent),
        _filterChip('Esta semana', _dueFilter == _DueFilter.thisWeek, () => setState(() => _dueFilter = _DueFilter.thisWeek)),
        if (_dueFilter != _DueFilter.all)
          _filterChip('Limpar prazo', true, () => setState(() => _dueFilter = _DueFilter.all), color: Colors.white54),
      ],
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap, {Color color = _accent}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? color : Colors.white12),
        ),
        child: Text(label, style: TextStyle(color: selected ? color : Colors.white54, fontSize: 11, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildFocusView() {
    final tasks = _focusTasks;
    if (tasks.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, color: _accent.withValues(alpha: 0.5), size: 42),
            const SizedBox(height: 12),
            const Text(
              'Nada urgente no filtro atual.',
              style: TextStyle(color: Colors.white54, fontSize: 14),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _showTaskSheet(initialStatus: 'todo'),
              icon: const Icon(Icons.add, color: _accent),
              label: const Text('Criar tarefa', style: TextStyle(color: _accent)),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        final task = tasks[index] as Map<String, dynamic>;
        return _buildFocusTile(task);
      },
    );
  }

  Widget _buildFocusTile(Map<String, dynamic> task) {
    final due = _parseDueAt(task['dueAt']);
    final overdue = _isOverdue(task);
    final priority = task['priority']?.toString() ?? 'medium';
    final status = task['status']?.toString() ?? 'todo';
    final prod = _productMeta(task['productId'] as String?);
    final attachmentUrl = task['attachmentUrl']?.toString();
    final priorityColor = priority == 'high'
        ? Colors.redAccent
        : priority == 'low'
            ? Colors.greenAccent
            : Colors.blueAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: overdue ? Colors.redAccent.withValues(alpha: 0.45) : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _openTaskDetails(task),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: priorityColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        priority == 'high' ? 'ALTA' : priority == 'low' ? 'BAIXA' : 'MÉDIA',
                        style: TextStyle(color: priorityColor, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (prod != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (prod['color'] as Color).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          (prod['name'] as String).toUpperCase(),
                          style: TextStyle(color: prod['color'] as Color, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (due != null)
                      Text(
                        _dueBadgeLabel(due, overdue: overdue),
                        style: TextStyle(
                          color: overdue ? Colors.redAccent : Colors.white54,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  task['title']?.toString() ?? '',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
                if ((task['description']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    task['description'].toString(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
                _attachmentThumb(attachmentUrl),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(_statusLabel(status), style: const TextStyle(color: Colors.white38, fontSize: 11)),
                    const Spacer(),
                    if (status != 'done')
                      TextButton.icon(
                        onPressed: () => _updateTaskStatus(task['_id'] as String, _nextStatus(status)),
                        icon: const Icon(Icons.arrow_forward, size: 14, color: _accent),
                        label: Text(
                          status == 'review' ? 'Concluir' : 'Avançar',
                          style: const TextStyle(color: _accent, fontSize: 12, fontWeight: FontWeight.bold),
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

  Widget _buildBoardView() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;
        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildKanbanColumn('A Fazer', 'todo', Colors.blueGrey)),
              const SizedBox(width: 12),
              Expanded(child: _buildKanbanColumn('Em Progresso', 'in_progress', Colors.amber)),
              const SizedBox(width: 12),
              Expanded(child: _buildKanbanColumn('Em Revisão', 'review', Colors.purpleAccent)),
              const SizedBox(width: 12),
              Expanded(child: _buildKanbanColumn('Concluído', 'done', _accent)),
            ],
          );
        }
        return ListView(
          children: [
            _buildKanbanVerticalSection('A Fazer', 'todo', Colors.blueGrey),
            const SizedBox(height: 16),
            _buildKanbanVerticalSection('Em Progresso', 'in_progress', Colors.amber),
            const SizedBox(height: 16),
            _buildKanbanVerticalSection('Em Revisão', 'review', Colors.purpleAccent),
            const SizedBox(height: 16),
            _buildKanbanVerticalSection('Concluído', 'done', _accent),
          ],
        );
      },
    );
  }

  List<dynamic> _columnTasks(String status) {
    return _filteredTasks.where((t) {
      final parent = t['parentId'];
      final isRoot = parent == null || parent.toString().isEmpty;
      return isRoot && (t['status']?.toString() ?? 'todo') == status;
    }).toList();
  }

  Widget _buildKanbanColumn(String title, String status, Color color) {
    final tasks = _columnTasks(status);
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
            child: Row(
              children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$title (${tasks.length})',
                    style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                IconButton(
                  tooltip: 'Nova nesta coluna',
                  onPressed: () => _showTaskSheet(initialStatus: status),
                  icon: Icon(Icons.add, color: color.withValues(alpha: 0.8), size: 18),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              itemCount: tasks.length,
              itemBuilder: (context, index) {
                return _buildBoardCard(Map<String, dynamic>.from(tasks[index] as Map), color);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKanbanVerticalSection(String title, String status, Color color) {
    final tasks = _columnTasks(status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text('$title (${tasks.length})', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            const Spacer(),
            IconButton(
              onPressed: () => _showTaskSheet(initialStatus: status),
              icon: Icon(Icons.add, color: color, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...tasks.map((t) => _buildBoardCard(Map<String, dynamic>.from(t as Map), color)),
      ],
    );
  }

  Widget _buildBoardCard(Map<String, dynamic> task, Color color) {
    final id = task['_id'] as String;
    final currentStatus = task['status']?.toString() ?? 'todo';
    final due = _parseDueAt(task['dueAt']);
    final overdue = _isOverdue(task);
    final prod = _productMeta(task['productId'] as String?);
    final attachmentUrl = task['attachmentUrl']?.toString();
    final subtasks = _filteredTasks.where((t) => t['parentId'] == id).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2833),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: overdue ? Colors.redAccent.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: InkWell(
        onTap: () => _openTaskDetails(task),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (prod != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (prod['color'] as Color).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            prod['name'] as String,
                            style: TextStyle(color: prod['color'] as Color, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      if (due != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (overdue ? Colors.redAccent : color).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _dueBadgeLabel(due, overdue: overdue),
                            style: TextStyle(
                              color: overdue ? Colors.redAccent : color,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.move_up, color: Colors.white54, size: 16),
                      color: const Color(0xFF1F2833),
                      tooltip: 'Mover Tarefa',
                      onSelected: (newStatus) => _updateTaskStatus(id, newStatus),
                      itemBuilder: (context) => [
                        if (currentStatus != 'todo')
                          const PopupMenuItem(value: 'todo', child: Text('A Fazer', style: TextStyle(color: Colors.white))),
                        if (currentStatus != 'in_progress')
                          const PopupMenuItem(value: 'in_progress', child: Text('Em Progresso', style: TextStyle(color: Colors.white))),
                        if (currentStatus != 'review')
                          const PopupMenuItem(value: 'review', child: Text('Em Revisão', style: TextStyle(color: Colors.white))),
                        if (currentStatus != 'done')
                          const PopupMenuItem(value: 'done', child: Text('Concluído', style: TextStyle(color: Colors.white))),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_task, color: Colors.white54, size: 16),
                      tooltip: 'Adicionar Subtarefa',
                      onPressed: () => _showTaskSheet(initialStatus: currentStatus, parentId: id),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white30, size: 16),
                      tooltip: 'Excluir Tarefa',
                      onPressed: () => _deleteTask(id),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              task['title'] ?? '',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
            if (task['description'] != null && task['description'].toString().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                task['description'],
                style: const TextStyle(color: Colors.white54, fontSize: 11),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            _attachmentThumb(attachmentUrl, height: 64),
            if (subtasks.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Divider(color: Colors.white10, height: 1),
              const SizedBox(height: 8),
              const Text('Subtarefas', style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              ...subtasks.map((subtask) {
                return Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Row(
                    children: [
                      Icon(
                        subtask['status'] == 'done' ? Icons.check_circle : Icons.circle_outlined,
                        color: subtask['status'] == 'done' ? _accent : Colors.white30,
                        size: 14,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _openTaskDetails(Map<String, dynamic>.from(subtask as Map)),
                          child: Text(
                            subtask['title'] ?? '',
                            style: TextStyle(
                              color: subtask['status'] == 'done' ? Colors.white54 : Colors.white,
                              fontSize: 12,
                              decoration: subtask['status'] == 'done' ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.white30, size: 14),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        onPressed: () => _deleteTask(subtask['_id'] as String),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
