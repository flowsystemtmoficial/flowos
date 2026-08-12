import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';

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

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: color),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 8),
            Text(
              'Tarefas - $productName',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        centerTitle: true,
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
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: surfaceColor.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.assignment_rounded, color: color, size: 24),
                              const SizedBox(width: 10),
                              const Text(
                                'Tarefas do Produto (Kanban)',
                                style: TextStyle(
                                  color: textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Estas tarefas são exibidas no quadro Kanban global.',
                            style: TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
                          ),
                          const SizedBox(height: 24),
                          if (_productTasks.isEmpty)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 32.0),
                                child: Text(
                                  'Nenhuma tarefa cadastrada para este produto.',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                                ),
                              ),
                            )
                          else
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _productTasks.length,
                              separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
                              itemBuilder: (context, index) {
                                final task = _productTasks[index];
                                final status = task['status'] ?? 'todo';
                                final priority = task['priority'] ?? 'medium';

                                String statusText = 'A FAZER';
                                Color statusColor = Colors.blueGrey;
                                if (status == 'in_progress') {
                                  statusText = 'EM PROGRESSO';
                                  statusColor = Colors.amber;
                                } else if (status == 'review') {
                                  statusText = 'EM REVISÃO';
                                  statusColor = Colors.purpleAccent;
                                } else if (status == 'done') {
                                  statusText = 'CONCLUÍDO';
                                  statusColor = const Color(0xFF007788);
                                }

                                Color priorityColor = Colors.blueAccent;
                                if (priority == 'high') priorityColor = Colors.redAccent;
                                if (priority == 'low') priorityColor = Colors.greenAccent;

                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    task['title'] ?? '',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (task['description'] != null && task['description'].toString().isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4.0, bottom: 8.0),
                                          child: Text(
                                            task['description'],
                                            style: const TextStyle(color: textSecondary, fontSize: 12),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: statusColor.withValues(alpha: 0.2),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              statusText,
                                              style: TextStyle(
                                                color: statusColor,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Icon(Icons.flag, color: priorityColor, size: 14),
                                        ],
                                      ),
                                    ],
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      PopupMenuButton<String>(
                                        icon: const Icon(Icons.move_up, color: Colors.white54, size: 20),
                                        color: surfaceColor,
                                        tooltip: 'Mover Status',
                                        onSelected: (newStatus) => _updateTaskStatus(task['_id'], newStatus),
                                        itemBuilder: (context) => [
                                          if (status != 'todo')
                                            const PopupMenuItem(
                                              value: 'todo',
                                              child: Text('A Fazer', style: TextStyle(color: Colors.white)),
                                            ),
                                          if (status != 'in_progress')
                                            const PopupMenuItem(
                                              value: 'in_progress',
                                              child: Text('Em Progresso', style: TextStyle(color: Colors.white)),
                                            ),
                                          if (status != 'review')
                                            const PopupMenuItem(
                                              value: 'review',
                                              child: Text('Em Revisão', style: TextStyle(color: Colors.white)),
                                            ),
                                          if (status != 'done')
                                            const PopupMenuItem(
                                              value: 'done',
                                              child: Text('Concluído', style: TextStyle(color: Colors.white)),
                                            ),
                                        ],
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, color: Colors.white30, size: 20),
                                        onPressed: () => _deleteTask(task['_id']),
                                        tooltip: 'Excluir',
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}
