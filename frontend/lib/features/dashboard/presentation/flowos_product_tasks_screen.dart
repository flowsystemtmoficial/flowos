import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_app_bar_title.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductTasksScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSProductTasksScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSProductTasksScreen> createState() => _FlowOSProductTasksScreenState();
}

class _FlowOSProductTasksScreenState extends ConsumerState<FlowOSProductTasksScreen> {
  List<dynamic> _productTasks = [];
  bool _isLoadingTasks = false;
  String? _taskErrorMessage;

  @override
  void initState() {
    super.initState();
    _fetchProductTasks();
  }

  Future<void> _fetchProductTasks() async {
    setState(() {
      _isLoadingTasks = true;
      _taskErrorMessage = null;
    });

    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:list', {'productId': widget.productId});
      if (mounted) {
        setState(() {
          _productTasks = List<dynamic>.from(result ?? []).where((t) => t['productId'] == widget.productId).toList();
          _isLoadingTasks = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _taskErrorMessage = e.toString();
          _isLoadingTasks = false;
        });
      }
    }
  }

  Future<void> _updateTaskStatus(String id, String newStatus) async {
    setState(() {
      final idx = _productTasks.indexWhere((t) => t['_id'] == id);
      if (idx != -1) {
        _productTasks[idx]['status'] = newStatus;
      }
    });
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:updateStatus', {
        'id': id,
        'status': newStatus,
      });
      _fetchProductTasks();
    } catch (e) {
      _fetchProductTasks();
    }
  }

  Future<void> _deleteTask(String id) async {
    setState(() => _isLoadingTasks = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:remove', {'id': id});
      _fetchProductTasks();
    } catch (e) {
      setState(() => _isLoadingTasks = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String productName = widget.productData?['name'] ?? 'Produto';
    final Color color = widget.productData?['color'] ?? Colors.blueAccent;
    final IconData icon = widget.productData?['icon'] ?? Icons.apps;

    final todoTasks = _productTasks.where((t) => t['status'] == 'todo').toList();
    final inProgressTasks = _productTasks.where((t) => t['status'] == 'in_progress').toList();
    final reviewTasks = _productTasks.where((t) => t['status'] == 'review').toList();
    final doneTasks = _productTasks.where((t) => t['status'] == 'done').toList();

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: color),
        title: FlowAppBarTitle(
          title: 'Tarefas - $productName',
          icon: icon,
          gradientColors: [color, color.withValues(alpha: 0.6)],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.add_circle, color: color),
            onPressed: () async {
              final result = await context.push<bool>(
                '/admin/products/${widget.productId}/tasks/new',
                extra: widget.productData,
              );
              if (result == true) {
                _fetchProductTasks();
              }
            },
            tooltip: 'Nova Tarefa',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: _isLoadingTasks
            ? const Center(child: CircularProgressIndicator(color: Colors.white))
            : _taskErrorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'Erro: $_taskErrorMessage',
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: surfaceColor.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.assignment_rounded, color: color, size: 24),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Tarefas do Produto (Kanban)',
                                        style: TextStyle(
                                          color: textPrimary,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Organize as entregas arrastando os cartões ou usando o menu rápido de ações.',
                                        style: TextStyle(color: textSecondary, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: _productTasks.isEmpty
                              ? Center(
                                  child: Text(
                                    'Nenhuma tarefa cadastrada para este produto.',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                                  ),
                                )
                              : SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  physics: const BouncingScrollPhysics(),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      _buildKanbanColumn(
                                        title: 'A Fazer',
                                        status: 'todo',
                                        tasks: todoTasks,
                                        headerColor: Colors.blueGrey,
                                        accentColor: color,
                                      ),
                                      _buildKanbanColumn(
                                        title: 'Em Progresso',
                                        status: 'in_progress',
                                        tasks: inProgressTasks,
                                        headerColor: Colors.amber,
                                        accentColor: color,
                                      ),
                                      _buildKanbanColumn(
                                        title: 'Em Revisão',
                                        status: 'review',
                                        tasks: reviewTasks,
                                        headerColor: Colors.purpleAccent,
                                        accentColor: color,
                                      ),
                                      _buildKanbanColumn(
                                        title: 'Concluído',
                                        status: 'done',
                                        tasks: doneTasks,
                                        headerColor: const Color(0xFF007788),
                                        accentColor: color,
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _buildKanbanColumn({
    required String title,
    required String status,
    required List<dynamic> tasks,
    required Color headerColor,
    required Color accentColor,
  }) {
    return Container(
      width: 300,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.03)),
      ),
      child: DragTarget<String>(
        onWillAcceptWithDetails: (details) {
          final taskId = details.data;
          final task = _productTasks.firstWhere((t) => t['_id'] == taskId, orElse: () => null);
          return task != null && task['status'] != status;
        },
        onAcceptWithDetails: (details) {
          final taskId = details.data;
          _updateTaskStatus(taskId, status);
        },
        builder: (context, candidateData, rejectedData) {
          final isOver = candidateData.isNotEmpty;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: isOver ? headerColor.withValues(alpha: 0.08) : Colors.transparent,
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: headerColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${tasks.length}',
                        style: const TextStyle(
                          color: textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (status == 'todo')
                      IconButton(
                        icon: Icon(Icons.add, size: 16, color: accentColor),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () async {
                          final result = await context.push<bool>(
                            '/admin/products/${widget.productId}/tasks/new',
                            extra: widget.productData,
                          );
                          if (result == true) {
                            _fetchProductTasks();
                          }
                        },
                        tooltip: 'Adicionar Tarefa',
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: tasks.isEmpty
                      ? Center(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.04),
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.drag_indicator, color: Colors.white24, size: 20),
                                SizedBox(height: 8),
                                Text(
                                  'Solte tarefas aqui',
                                  style: TextStyle(color: Colors.white24, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: tasks.length,
                          itemBuilder: (context, index) {
                            return _buildTaskCard(tasks[index], accentColor);
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTaskCard(dynamic task, Color accentColor) {
    final taskId = task['_id'] ?? '';
    final title = task['title'] ?? '';
    final description = task['description'] ?? '';
    final status = task['status'] ?? 'todo';
    final priority = task['priority'] ?? 'medium';

    Color priorityColor = Colors.blueAccent;
    String priorityText = 'Média';
    if (priority == 'high') {
      priorityColor = Colors.redAccent;
      priorityText = 'Alta';
    } else if (priority == 'low') {
      priorityColor = Colors.greenAccent;
      priorityText = 'Baixa';
    }

    final cardWidget = Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white30, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                color: surfaceColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                onSelected: (action) {
                  if (action == 'delete') {
                    _deleteTask(taskId);
                  } else {
                    _updateTaskStatus(taskId, action);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    enabled: false,
                    child: Text('Mover para:', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  if (status != 'todo')
                    const PopupMenuItem(
                      value: 'todo',
                      child: Text('A Fazer', style: TextStyle(color: Colors.white, fontSize: 13)),
                    ),
                  if (status != 'in_progress')
                    const PopupMenuItem(
                      value: 'in_progress',
                      child: Text('Em Progresso', style: TextStyle(color: Colors.white, fontSize: 13)),
                    ),
                  if (status != 'review')
                    const PopupMenuItem(
                      value: 'review',
                      child: Text('Em Revisão', style: TextStyle(color: Colors.white, fontSize: 13)),
                    ),
                  if (status != 'done')
                    const PopupMenuItem(
                      value: 'done',
                      child: Text('Concluído', style: TextStyle(color: Colors.white, fontSize: 13)),
                    ),
                  const PopupMenuDivider(height: 1),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, color: Colors.redAccent, size: 16),
                        SizedBox(width: 8),
                        Text('Excluir', style: TextStyle(color: Colors.redAccent, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              description,
              style: const TextStyle(color: textSecondary, fontSize: 12),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.flag_rounded, color: priorityColor, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      priorityText,
                      style: TextStyle(
                        color: priorityColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return LongPressDraggable<String>(
      data: taskId,
      delay: const Duration(milliseconds: 150),
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: 280,
          child: cardWidget,
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.2,
        child: cardWidget,
      ),
      child: GestureDetector(
        onTap: () async {
          final id = taskId.toString();
          if (id.isEmpty) return;
          await context.push(
            '/admin/tasks/$id',
            extra: Map<String, dynamic>.from(task as Map),
          );
          if (mounted) await _fetchProductTasks();
        },
        child: cardWidget,
      ),
    );
  }
}
