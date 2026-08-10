import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/theme/flow_background.dart';

class FlowOSKanbanScreen extends ConsumerStatefulWidget {
  const FlowOSKanbanScreen({super.key});

  @override
  ConsumerState<FlowOSKanbanScreen> createState() => _FlowOSKanbanScreenState();
}

class _FlowOSKanbanScreenState extends ConsumerState<FlowOSKanbanScreen> {
  List<dynamic> _tasks = [];
  bool _isLoading = true;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _fetchTasks();
  }

  Future<void> _fetchTasks() async {
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:list', {});
      if (mounted) {
        setState(() {
          _tasks = List<dynamic>.from(result ?? []);
          _isLoading = false;
          _errorMsg = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _updateTaskStatus(String id, String newStatus) async {
    // Atualiza localmente primeiro para resposta instantânea na UI
    setState(() {
      final idx = _tasks.indexWhere((t) => t['_id'] == id);
      if (idx != -1 && idx >= 0) {
        _tasks[idx]['status'] = newStatus;
      }
    });

    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:updateStatus', {
        'id': id,
        'status': newStatus,
      });
      _fetchTasks(); // Sincroniza
    } catch (e) {
      print('Erro ao atualizar status da tarefa: $e');
      _fetchTasks(); // Reverte em caso de erro
    }
  }

  Future<void> _createTask(String title, String description, String status, String priority, {String? parentId}) async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:create', {
        'title': title,
        'description': description,
        'status': status,
        'priority': priority,
        if (parentId != null) 'parentId': parentId,
      });
      _fetchTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao criar tarefa: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteTask(String id) async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:remove', {'id': id});
      _fetchTasks();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir tarefa: $e'), backgroundColor: Colors.redAccent),
        );
      }
      setState(() => _isLoading = false);
    }
  }

  void _showCreateTaskDialog(String initialStatus, {String? parentId}) {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    String priority = 'medium';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1F2833),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('NOVA TAREFA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Título da Tarefa',
                    labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                    filled: true,
                    fillColor: const Color(0xFF0B0C10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descController,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Descrição / Detalhes',
                    labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                    filled: true,
                    fillColor: const Color(0xFF0B0C10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Prioridade:', style: TextStyle(color: Colors.white70)),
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
                        if (val != null) {
                          setDialogState(() => priority = val);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCELAR', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () {
                final title = titleController.text.trim();
                if (title.isEmpty) return;
                _createTask(title, descController.text.trim(), initialStatus, priority, parentId: parentId);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF007788)),
              child: const Text('CRIAR', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const accentColor = Color(0xFF007788);

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
      appBar: const FlowHeader(
        title: 'KANBAN DE TAREFAS',
        icon: Icons.assignment_rounded,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: accentColor))
            : _errorMsg != null
                ? Center(child: Text('Erro: $_errorMsg', style: const TextStyle(color: Colors.redAccent)))
                : Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        // Cabeçalho descritivo
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Arraste e solte os cards para atualizar o status das tarefas em tempo real.',
                            style: TextStyle(color: Colors.white54, fontSize: 13),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Tabuleiro Kanban
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth > 900;
                              if (isWide) {
                                // Modo Horizontal para Web/Desktop
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(child: _buildKanbanColumn('A Fazer', 'todo', Colors.blueGrey)),
                                    const SizedBox(width: 12),
                                    Expanded(child: _buildKanbanColumn('Em Progresso', 'in_progress', Colors.amber)),
                                    const SizedBox(width: 12),
                                    Expanded(child: _buildKanbanColumn('Em Revisão', 'review', Colors.purpleAccent)),
                                    const SizedBox(width: 12),
                                    Expanded(child: _buildKanbanColumn('Concluído', 'done', accentColor)),
                                  ],
                                );
                              } else {
                                // Modo Lista Vertical para Mobile
                                return ListView(
                                  children: [
                                    _buildKanbanVerticalSection('A Fazer', 'todo', Colors.blueGrey),
                                    const SizedBox(height: 16),
                                    _buildKanbanVerticalSection('Em Progresso', 'in_progress', Colors.amber),
                                    const SizedBox(height: 16),
                                    _buildKanbanVerticalSection('Em Revisão', 'review', Colors.purpleAccent),
                                    const SizedBox(height: 16),
                                    _buildKanbanVerticalSection('Concluído', 'done', accentColor),
                                  ],
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    ),
  );
}

  Widget _buildKanbanColumn(String title, String status, Color color) {
    final columnTasks = _tasks.where((t) => t['status'] == status && t['parent_id'] == null).toList();

    return DragTarget<String>(
      onWillAcceptWithDetails: (data) => true,
      onAcceptWithDetails: (details) => _updateTaskStatus(details.data, status),
      builder: (context, candidateData, rejectedData) {
        final isOver = candidateData.isNotEmpty;
        return Container(
          decoration: BoxDecoration(
            color: isOver ? const Color(0xFF1F2833).withValues(alpha: 0.8) : const Color(0xFF1F2833).withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isOver ? color : Colors.white.withValues(alpha: 0.05),
              width: isOver ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Título da Coluna
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          title,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.add, color: Colors.white54, size: 20),
                      onPressed: () => _showCreateTaskDialog(status),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white10, height: 1),

              // Lista de Tarefas
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: columnTasks.length,
                  itemBuilder: (context, index) {
                    final task = columnTasks[index];
                    return _buildTaskCard(task, color);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildKanbanVerticalSection(String title, String status, Color color) {
    final columnTasks = _tasks.where((t) => t['status'] == status && t['parent_id'] == null).toList();
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1F2833).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ExpansionTile(
        title: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              '$title (${columnTasks.length})',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.add, color: Colors.white54, size: 20),
          onPressed: () => _showCreateTaskDialog(status),
        ),
        childrenPadding: const EdgeInsets.all(8),
        children: columnTasks.map((task) => _buildTaskCard(task, color)).toList(),
      ),
    );
  }

  Widget _buildTaskCard(dynamic task, Color color) {
    final String id = task['_id'];
    final String priority = task['priority'] ?? 'medium';
    final String currentStatus = task['status'] ?? 'todo';

    // Subtarefas associadas
    final subtasks = _tasks.where((t) => t['parent_id'] == id).toList();

    Color priorityColor;
    String priorityText;
    if (priority == 'high') {
      priorityColor = Colors.redAccent;
      priorityText = 'ALTA';
    } else if (priority == 'low') {
      priorityColor = Colors.greenAccent;
      priorityText = 'BAIXA';
    } else {
      priorityColor = Colors.blueAccent;
      priorityText = 'MÉDIA';
    }

    final cardChild = Card(
      color: const Color(0xFF0B0C10),
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Badge de Prioridade
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: priorityColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: priorityColor.withValues(alpha: 0.3), width: 0.8),
                  ),
                  child: Text(
                    priorityText,
                    style: TextStyle(color: priorityColor, fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
                // Botões de Ação
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Mover Status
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
                    // Criar Subtarefa
                    IconButton(
                      icon: const Icon(Icons.add_task, color: Colors.white54, size: 16),
                      tooltip: 'Adicionar Subtarefa',
                      onPressed: () => _showCreateTaskDialog(currentStatus, parentId: id),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                    // Deletar Tarefa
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
            // Lista de Subtarefas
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
                        color: subtask['status'] == 'done' ? const Color(0xFF007788) : Colors.white30,
                        size: 14,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          subtask['title'] ?? '',
                          style: TextStyle(
                            color: subtask['status'] == 'done' ? Colors.white54 : Colors.white,
                            fontSize: 12,
                            decoration: subtask['status'] == 'done' ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.white30, size: 14),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        onPressed: () => _deleteTask(subtask['_id']),
                      ),
                      IconButton(
                        icon: const Icon(Icons.check, color: Colors.white30, size: 14),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                        tooltip: 'Alternar Status',
                        onPressed: () => _updateTaskStatus(subtask['_id'], subtask['status'] == 'done' ? 'todo' : 'done'),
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

    // Draggable card
    return LongPressDraggable<String>(
      data: id,
      feedback: SizedBox(
        width: 200,
        child: Material(
          type: MaterialType.transparency,
          child: Opacity(
            opacity: 0.9,
            child: cardChild,
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: cardChild,
      ),
      child: cardChild,
    );
  }
}
