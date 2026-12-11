import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/auth/fga_permissions.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import 'providers/pomodoro_provider.dart';

enum _DueFilter { all, withDue, overdue, thisWeek }

class FlowOSKanbanScreen extends ConsumerStatefulWidget {
  const FlowOSKanbanScreen({super.key});

  @override
  ConsumerState<FlowOSKanbanScreen> createState() => _FlowOSKanbanScreenState();
}

class _FlowOSKanbanScreenState extends ConsumerState<FlowOSKanbanScreen>
    with WidgetsBindingObserver {
  static const _accent = Color(0xFF007788);
  static const _pollInterval = Duration(seconds: 4);

  List<dynamic> _tasks = [];
  bool _isLoading = true;
  String? _errorMsg;
  StreamSubscription<dynamic>? _tasksWatch;

  String? _selectedProductId;
  String _priorityFilter = 'all';
  _DueFilter _dueFilter = _DueFilter.all;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _selectedIds = {};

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
    WidgetsBinding.instance.addObserver(this);
    _startTasksWatch();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tasksWatch?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fetchTasks(silent: true);
    }
  }

  void _startTasksWatch() {
    _tasksWatch?.cancel();
    final convex = ref.read(convexClientProvider);
    _tasksWatch = convex
        .watchQuery('gt_tasks:list', {}, interval: _pollInterval)
        .listen((result) {
      if (!mounted) return;
      setState(() {
        _tasks = List<dynamic>.from((result as List?) ?? []);
        _isLoading = false;
        _errorMsg = null;
        _pruneStaleSelection();
      });
    });
  }

  void _pruneStaleSelection() {
    final validIds = _tasks.map((t) => t['_id']?.toString()).whereType<String>().toSet();
    _selectedIds.removeWhere((id) => !validIds.contains(id));
  }

  Future<void> _fetchTasks({bool silent = false}) async {
    if (!silent && _tasks.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMsg = null;
      });
    }
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:list', {});
      if (!mounted) return;
      setState(() {
        _tasks = List<dynamic>.from((result as List?) ?? []);
        _isLoading = false;
        _errorMsg = null;
        _pruneStaleSelection();
      });
    } catch (e) {
      if (!mounted) return;
      if (_tasks.isEmpty) {
        setState(() {
          _errorMsg = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _updateTaskStatus(String id, String status, {bool skipRefresh = false}) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:updateStatus', {'id': id, 'status': status});
      if (!skipRefresh) await _fetchTasks(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar status: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _markSelectedAsDone() async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    setState(() => _selectedIds.clear());
    for (final id in ids) {
      await _updateTaskStatus(id, 'done', skipRefresh: true);
    }
    await _fetchTasks(silent: true);
  }

  Future<void> _deleteTask(String id) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:remove', {'id': id});
      await _fetchTasks(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir tarefa: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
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
      await _fetchTasks(silent: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar tarefa: $e'), backgroundColor: Colors.redAccent),
        );
      }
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

  Future<void> _openTaskDetails(Map<String, dynamic> task) async {
    final id = task['_id']?.toString();
    if (id == null || id.isEmpty) return;
    await context.push('/admin/tasks/$id', extra: task);
    if (mounted) await _fetchTasks(silent: true);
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
    String status = task?['status']?.toString() ?? initialStatus;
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
                child: const Text(
                  'Anexe um print (opcional)',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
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
                          : (parentId != null ? 'NOVA SUBTAREFA' : 'NOVA TAREFA'),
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
                      autofocus: true,
                      style: const TextStyle(color: Colors.white),
                      decoration: _fieldDecoration('Título (ex: bug login FitFlow)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descController,
                      maxLines: 3,
                      style: const TextStyle(color: Colors.white),
                      decoration: _fieldDecoration('Descrição / Detalhes').copyWith(
                        suffixIcon: IconButton(
                          tooltip: 'Copiar descrição',
                          onPressed: () {
                            final text = descController.text;
                            if (text.trim().isEmpty) return;
                            Clipboard.setData(ClipboardData(text: text));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Descrição copiada.'), duration: Duration(seconds: 1)),
                            );
                          },
                          icon: const Icon(Icons.copy_outlined, color: Colors.white54, size: 18),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(child: Text('Status', style: TextStyle(color: Colors.white70))),
                        DropdownButton<String>(
                          value: status,
                          dropdownColor: const Color(0xFF1F2833),
                          style: const TextStyle(color: Colors.white),
                          items: const [
                            DropdownMenuItem(value: 'todo', child: Text('A Fazer')),
                            DropdownMenuItem(value: 'proxima', child: Text('Próxima')),
                            DropdownMenuItem(value: 'in_progress', child: Text('Em Progresso')),
                            DropdownMenuItem(value: 'review', child: Text('Em Revisão')),
                            DropdownMenuItem(value: 'done', child: Text('Concluído')),
                          ],
                          onChanged: (val) {
                            if (val != null) setSheetState(() => status = val);
                          },
                        ),
                      ],
                    ),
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

    if (result == 'delete' && task != null) {
      await _deleteTask(task['_id'] as String);
      titleController.dispose();
      descController.dispose();
      return;
    }

    if (result == 'save') {
      final taskId = task?['_id'] as String?;
      await _saveTask(
        taskId: taskId,
        title: titleController.text.trim(),
        description: descController.text.trim(),
        status: status,
        priority: priority,
        productId: dialogProductId,
        dueAt: dueAt,
        parentId: parentId,
        clearDue: clearDue && dueAt == null,
        attachmentUrl: clearAttachment ? null : existingAttachmentUrl,
        clearAttachment: clearAttachment,
      );
      if (taskId != null && status != (task?['status']?.toString() ?? initialStatus)) {
        await _updateTaskStatus(taskId, status);
      }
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

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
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
                          _buildCounters(),
                          const SizedBox(height: 10),
                          _buildFilterDropdowns(),
                          const SizedBox(height: 12),
                          if (_selectedIds.isNotEmpty) ...[
                            _buildSelectionBar(),
                            const SizedBox(height: 10),
                          ],
                          Expanded(child: _buildFocusView()),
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
        session.linkedTasks.isEmpty;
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
                    '${session.phaseLabel} · ${session.mmss} · ${session.sessionLabel}',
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

  Widget _buildFilterDropdowns() {
    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
          filled: true,
          fillColor: const Color(0xFF0B0C10),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        );

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: TextField(
            controller: _searchCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: deco('Buscar tarefa...').copyWith(
              prefixIcon: const Icon(Icons.search, color: Colors.white38, size: 18),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String?>(
            value: _selectedProductId,
            isExpanded: true,
            dropdownColor: const Color(0xFF1F2833),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: deco('Produto'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Todos')),
              ..._products.map(
                (p) => DropdownMenuItem<String?>(
                  value: p['id'] as String,
                  child: Text(p['name'] as String, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: (v) => setState(() => _selectedProductId = v),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            value: _priorityFilter,
            isExpanded: true,
            dropdownColor: const Color(0xFF1F2833),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: deco('Prioridade'),
            items: const [
              DropdownMenuItem(value: 'all', child: Text('Todas')),
              DropdownMenuItem(value: 'high', child: Text('Alta')),
              DropdownMenuItem(value: 'medium', child: Text('Média')),
              DropdownMenuItem(value: 'low', child: Text('Baixa')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _priorityFilter = v);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<_DueFilter>(
            value: _dueFilter,
            isExpanded: true,
            dropdownColor: const Color(0xFF1F2833),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: deco('Prazo'),
            items: const [
              DropdownMenuItem(value: _DueFilter.all, child: Text('Todos')),
              DropdownMenuItem(value: _DueFilter.withDue, child: Text('Com prazo')),
              DropdownMenuItem(value: _DueFilter.overdue, child: Text('Atrasadas')),
              DropdownMenuItem(value: _DueFilter.thisWeek, child: Text('Esta semana')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _dueFilter = v);
            },
          ),
        ),
      ],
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
        _counterChip('Próxima', countStatus('proxima'), Colors.lightBlueAccent),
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

    final ids = tasks
        .map((t) => (t as Map<String, dynamic>)['_id']?.toString())
        .whereType<String>()
        .toList();
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: MediaQuery.of(context).size.width - 32),
            child: DataTable(
              showCheckboxColumn: true,
              dividerThickness: 0,
              headingRowColor: WidgetStateProperty.all(Colors.white.withValues(alpha: 0.03)),
              dataRowColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return _accent.withValues(alpha: 0.12);
                }
                return Colors.transparent;
              }),
              columnSpacing: 28,
              horizontalMargin: 16,
              headingTextStyle: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
              onSelectAll: (val) {
                setState(() {
                  if (val == true) {
                    _selectedIds.addAll(ids);
                  } else {
                    _selectedIds.removeWhere(ids.contains);
                  }
                });
              },
              checkboxHorizontalMargin: 12,
              columns: const [
                DataColumn(label: Text('Tarefa')),
                DataColumn(label: Text('Produto')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Prioridade')),
                DataColumn(label: Text('Prazo')),
              ],
              rows: tasks.map((t) => _buildTaskRow(t as Map<String, dynamic>)).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'proxima':
        return Colors.lightBlueAccent;
      case 'in_progress':
        return Colors.amber;
      case 'review':
        return Colors.purpleAccent;
      case 'done':
        return _accent;
      default:
        return Colors.blueGrey;
    }
  }

  Widget _statusPicker(String id, String status) {
    const statuses = ['todo', 'proxima', 'in_progress', 'review', 'done'];
    return PopupMenuButton<String>(
      tooltip: 'Alterar status',
      padding: EdgeInsets.zero,
      color: const Color(0xFF1F2833),
      onSelected: (value) {
        if (value != status && id.isNotEmpty) _updateTaskStatus(id, value);
      },
      itemBuilder: (context) => statuses
          .map(
            (s) => PopupMenuItem<String>(
              value: s,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: _statusColor(s), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(_statusLabel(s), style: const TextStyle(color: Colors.white, fontSize: 13)),
                ],
              ),
            ),
          )
          .toList(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _badge(_statusLabel(status).toUpperCase(), _statusColor(status)),
          const Icon(Icons.arrow_drop_down, color: Colors.white38, size: 16),
        ],
      ),
    );
  }

  DataRow _buildTaskRow(Map<String, dynamic> task) {
    final id = task['_id']?.toString() ?? '';
    final selected = _selectedIds.contains(id);
    final due = _parseDueAt(task['dueAt']);
    final overdue = _isOverdue(task);
    final priority = task['priority']?.toString() ?? 'medium';
    final status = task['status']?.toString() ?? 'todo';
    final prod = _productMeta(task['productId'] as String?);
    final priorityColor = priority == 'high'
        ? Colors.redAccent
        : priority == 'low'
            ? Colors.greenAccent
            : Colors.blueAccent;

    return DataRow(
      selected: selected,
      onSelectChanged: id.isEmpty
          ? null
          : (val) {
              setState(() {
                if (val == true) {
                  _selectedIds.add(id);
                } else {
                  _selectedIds.remove(id);
                }
              });
            },
      cells: [
        DataCell(
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              task['title']?.toString() ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          onTap: () => _openTaskDetails(task),
        ),
        DataCell(
          prod == null ? const SizedBox.shrink() : _badge((prod['name'] as String).toUpperCase(), prod['color'] as Color),
        ),
        DataCell(_statusPicker(id, status)),
        DataCell(_badge(
          priority == 'high' ? 'ALTA' : priority == 'low' ? 'BAIXA' : 'MÉDIA',
          priorityColor,
        )),
        DataCell(
          due == null
              ? const Text('—', style: TextStyle(color: Colors.white38, fontSize: 12))
              : Text(
                  _dueBadgeLabel(due, overdue: overdue),
                  style: TextStyle(
                    color: overdue ? Colors.redAccent : Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSelectionBar() {
    final count = _selectedIds.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _accent.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: _accent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$count tarefa${count == 1 ? '' : 's'} selecionada${count == 1 ? '' : 's'}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          TextButton.icon(
            onPressed: _markSelectedAsDone,
            icon: const Icon(Icons.done_all, color: _accent, size: 18),
            label: const Text('Marcar como concluída', style: TextStyle(color: _accent)),
          ),
          const SizedBox(width: 4),
          TextButton(
            onPressed: () => setState(() => _selectedIds.clear()),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }
}
