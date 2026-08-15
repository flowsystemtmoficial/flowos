import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/theme/flow_background.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductTestEnvironmentScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSProductTestEnvironmentScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSProductTestEnvironmentScreen> createState() => _FlowOSProductTestEnvironmentScreenState();
}

class _FlowOSProductTestEnvironmentScreenState extends ConsumerState<FlowOSProductTestEnvironmentScreen> {
  List<dynamic> _versions = [];
  Map<String, dynamic>? _selectedVersion;
  List<dynamic> _tasks = [];

  bool _isLoadingVersions = false;
  bool _isLoadingTasks = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchVersions();
  }

  Future<void> _fetchVersions() async {
    setState(() {
      _isLoadingVersions = true;
      _errorMessage = null;
    });

    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_versions:list', {'productId': widget.productId});
      
      if (mounted) {
        setState(() {
          _versions = List<dynamic>.from(result ?? []);
          _isLoadingVersions = false;

          // Se tiver versões e nenhuma selecionada, seleciona a primeira
          if (_versions.isNotEmpty && _selectedVersion == null) {
            _selectVersion(_versions.first);
          } else if (_versions.isNotEmpty) {
            // Atualiza os dados da versão atualmente selecionada se ela ainda existir
            final updatedVersion = _versions.firstWhere(
              (v) => v['_id'] == _selectedVersion?['_id'],
              orElse: () => _versions.first,
            );
            _selectVersion(updatedVersion);
          } else {
            _selectedVersion = null;
            _tasks = [];
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Erro ao buscar versões: $e';
          _isLoadingVersions = false;
        });
      }
    }
  }

  Future<void> _selectVersion(Map<String, dynamic> version) async {
    setState(() {
      _selectedVersion = version;
      _isLoadingTasks = true;
    });

    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('gt_tasks:list', {'versionId': version['_id']});
      
      if (mounted) {
        setState(() {
          _tasks = List<dynamic>.from(result ?? []);
          _isLoadingTasks = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingTasks = false;
        });
      }
    }
  }

  Future<void> _createVersion(String versionName, String releaseTitle, String releaseNotes, String status) async {
    setState(() => _isLoadingVersions = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_versions:create', {
        'productId': widget.productId,
        'versionName': versionName,
        'releaseTitle': releaseTitle,
        'releaseNotes': releaseNotes,
        'status': status,
      });
      _fetchVersions();
    } catch (e) {
      setState(() => _isLoadingVersions = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao criar versão: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _deleteVersion(String versionId) async {
    setState(() => _isLoadingVersions = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_versions:remove', {'id': versionId});
      setState(() {
        _selectedVersion = null;
      });
      _fetchVersions();
    } catch (e) {
      setState(() => _isLoadingVersions = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir versão: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _updateTaskStatus(String id, String newStatus) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:updateStatus', {
        'id': id,
        'status': newStatus,
      });
      if (_selectedVersion != null) {
        _selectVersion(_selectedVersion!);
      }
    } catch (e) {
      // Ignorar ou tratar
    }
  }

  Future<void> _deleteTask(String id) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('gt_tasks:remove', {'id': id});
      if (_selectedVersion != null) {
        _selectVersion(_selectedVersion!);
      }
    } catch (e) {
      // Ignorar ou tratar
    }
  }

  void _showCreateVersionDialog(Color themeColor) {
    final nameController = TextEditingController();
    final titleController = TextEditingController();
    final notesController = TextEditingController();
    String status = 'planning';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: AlertDialog(
                backgroundColor: const Color(0xFF16161C).withValues(alpha: 0.95),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
                title: Row(
                  children: [
                    Icon(Icons.new_releases, color: themeColor),
                    const SizedBox(width: 12),
                    Text(
                      'Nova Versão',
                      style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Campo: Versão
                      Text('Tag da Versão', style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameController,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Ex: v1.0.0',
                          hintStyle: const TextStyle(color: Colors.white30),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Campo: Título
                      Text('Título do Lançamento', style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: titleController,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'Ex: Ajustes de GPS e Alertas',
                          hintStyle: const TextStyle(color: Colors.white30),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Campo: Notas
                      Text('Notas de Versão / Descrição', style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: notesController,
                        maxLines: 4,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'O que mudou nessa versão...',
                          hintStyle: const TextStyle(color: Colors.white30),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Status Dropdown
                      Text('Status da Versão', style: GoogleFonts.inter(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButton<String>(
                          value: status,
                          dropdownColor: const Color(0xFF16161C),
                          underline: const SizedBox(),
                          isExpanded: true,
                          style: const TextStyle(color: Colors.white),
                          items: const [
                            DropdownMenuItem(value: 'planning', child: Text('Planejamento')),
                            DropdownMenuItem(value: 'testing', child: Text('Em Testes')),
                            DropdownMenuItem(value: 'released', child: Text('Lançada')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() => status = val);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('CANCELAR', style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final name = nameController.text.trim();
                      final title = titleController.text.trim();
                      if (name.isNotEmpty && title.isNotEmpty) {
                        _createVersion(name, title, notesController.text.trim(), status);
                        Navigator.pop(context);
                      }
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: themeColor),
                    child: const Text('SALVAR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'released':
        return Colors.greenAccent;
      case 'testing':
        return Colors.orangeAccent;
      default:
        return Colors.blueAccent;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'released':
        return 'Lançada';
      case 'testing':
        return 'Em Testes';
      default:
        return 'Planejamento';
    }
  }

  @override
  Widget build(BuildContext context) {
    final String productName = widget.productData?['name'] ?? 'Produto';
    final Color themeColor = widget.productData?['color'] ?? Colors.blueAccent;
    final IconData icon = widget.productData?['icon'] ?? Icons.apps;

    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isWideScreen = screenWidth >= 900;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: themeColor),
          title: FlowAppBarTitle(
            title: 'Ambiente de Teste - $productName',
            icon: icon,
            gradientColors: [themeColor, themeColor.withValues(alpha: 0.6)],
          ),
          actions: [
            IconButton(
              icon: Icon(Icons.add_circle, color: themeColor),
              onPressed: () => _showCreateVersionDialog(themeColor),
              tooltip: 'Nova Versão',
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: _isLoadingVersions
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : _errorMessage != null
                  ? Center(child: Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent)))
                  : isWideScreen
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Painel Lateral Esquerdo: Lista de Versões
                            SizedBox(
                              width: 320,
                              child: _buildVersionsListPanel(themeColor),
                            ),
                            VerticalDivider(color: Colors.white.withValues(alpha: 0.08), width: 1),
                            // Painel Direito: Detalhes e Bugs da Versão Selecionada
                            Expanded(
                              child: _buildVersionDetailPanel(themeColor),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            // Topo Horizontal: Seletor de Versões para Mobile
                            SizedBox(
                              height: 100,
                              child: _buildVersionsHorizontalSelector(themeColor),
                            ),
                            Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
                            // Resto da Tela: Detalhes e Bugs da Versão Selecionada
                            Expanded(
                              child: _buildVersionDetailPanel(themeColor),
                            ),
                          ],
                        ),
        ),
      ),
    );
  }

  // Widget: Painel Lateral com Lista de Versões (Web / Telas Grandes)
  Widget _buildVersionsListPanel(Color themeColor) {
    if (_versions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Nenhuma versão cadastrada.',
            style: GoogleFonts.inter(color: Colors.white30, fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _versions.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final version = _versions[index];
        final isSelected = _selectedVersion?['_id'] == version['_id'];

        return InkWell(
          onTap: () => _selectVersion(version),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isSelected ? themeColor.withValues(alpha: 0.15) : const Color(0xFF16161C).withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? themeColor : Colors.white.withValues(alpha: 0.05),
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      version['versionName'] ?? '',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getStatusColor(version['status']).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _getStatusText(version['status']),
                        style: GoogleFonts.inter(
                          color: _getStatusColor(version['status']),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  version['releaseTitle'] ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Widget: Seletor Horizontal de Versões (Mobile)
  Widget _buildVersionsHorizontalSelector(Color themeColor) {
    if (_versions.isEmpty) {
      return Center(
        child: Text(
          'Sem versões cadastradas.',
          style: GoogleFonts.inter(color: Colors.white30, fontSize: 14),
        ),
      );
    }

    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _versions.length,
      separatorBuilder: (context, index) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        final version = _versions[index];
        final isSelected = _selectedVersion?['_id'] == version['_id'];

        return InkWell(
          onTap: () => _selectVersion(version),
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected ? themeColor.withValues(alpha: 0.15) : const Color(0xFF16161C).withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? themeColor : Colors.white.withValues(alpha: 0.05),
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  version['versionName'] ?? '',
                  style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _getStatusColor(version['status']),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _getStatusText(version['status']),
                      style: GoogleFonts.inter(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Widget: Painel de Detalhes e Bugs
  Widget _buildVersionDetailPanel(Color themeColor) {
    if (_selectedVersion == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.science_outlined, size: 64, color: Colors.white.withValues(alpha: 0.15)),
            const SizedBox(height: 16),
            Text(
              'Selecione uma versão',
              style: GoogleFonts.inter(color: Colors.white30, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Crie ou selecione uma versão do app para começar o rastreamento.',
              style: GoogleFonts.inter(color: Colors.white24, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final version = _selectedVersion!;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        // Card de Informações da Versão (Glassmorphism)
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          version['versionName'] ?? '',
                          style: GoogleFonts.inter(color: themeColor, fontSize: 24, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          version['releaseTitle'] ?? '',
                          style: GoogleFonts.inter(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        onPressed: () {
                          // Confirmar exclusão
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              backgroundColor: const Color(0xFF16161C),
                              title: const Text('Excluir Versão', style: TextStyle(color: Colors.white)),
                              content: const Text(
                                'Tem certeza que deseja excluir esta versão? As tarefas vinculadas serão desassociadas.',
                                style: TextStyle(color: Colors.white70),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('CANCELAR', style: TextStyle(color: Colors.white30)),
                                ),
                                ElevatedButton(
                                  onPressed: () {
                                    _deleteVersion(version['_id']);
                                    Navigator.pop(context);
                                  },
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                                  child: const Text('EXCLUIR', style: TextStyle(color: Colors.white)),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10),
              const SizedBox(height: 12),
              Text(
                'NOTAS DE VERSÃO',
                style: GoogleFonts.inter(color: themeColor, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.5),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.03)),
                ),
                child: Text(
                  (version['releaseNotes'] != null && version['releaseNotes'].toString().trim().isNotEmpty)
                      ? version['releaseNotes']
                      : 'Sem notas descritivas para esta versão.',
                  style: GoogleFonts.inter(color: Colors.white70, fontSize: 14, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),

        // Cabeçalho da Seção de Bugs / Tarefas
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BUGS & TAREFAS DA VERSÃO',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Bugs e pendências de desenvolvimento para esta versão.',
                  style: GoogleFonts.inter(color: Colors.white30, fontSize: 12),
                ),
              ],
            ),
            ElevatedButton.icon(
              onPressed: () async {
                final result = await context.push<bool>(
                  '/admin/products/${widget.productId}/tasks/new?versionId=${version['_id']}',
                  extra: widget.productData,
                );
                if (result == true) {
                  _selectVersion(version);
                }
              },
              icon: const Icon(Icons.bug_report, size: 18),
              label: Text('REGISTRAR BUG', style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: themeColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Listagem de Tarefas
        _isLoadingTasks
            ? const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: Colors.white)))
            : _tasks.isEmpty
                ? Container(
                    padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF16161C).withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                    ),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(Icons.assignment_turned_in_outlined, size: 36, color: Colors.white.withValues(alpha: 0.15)),
                          const SizedBox(height: 12),
                          Text(
                            'Nenhum bug ou tarefa para esta versão!',
                            style: GoogleFonts.inter(color: Colors.white30, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _tasks.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final task = _tasks[index];
                      return _buildTaskCard(task, themeColor);
                    },
                  ),
      ],
    );
  }

  // Card individual de tarefa/bug
  Widget _buildTaskCard(Map<String, dynamic> task, Color themeColor) {
    Color priorityColor = Colors.greenAccent;
    String priorityText = 'Baixa';
    if (task['priority'] == 'high') {
      priorityColor = Colors.redAccent;
      priorityText = 'Alta';
    } else if (task['priority'] == 'medium') {
      priorityColor = Colors.blueAccent;
      priorityText = 'Média';
    }

    String statusText = 'A Fazer';
    IconData statusIcon = Icons.circle_outlined;
    Color statusColor = Colors.white54;
    if (task['status'] == 'in_progress') {
      statusText = 'Em Progresso';
      statusIcon = Icons.play_circle_fill_outlined;
      statusColor = Colors.orangeAccent;
    } else if (task['status'] == 'review') {
      statusText = 'Em Revisão';
      statusIcon = Icons.rate_review_outlined;
      statusColor = Colors.purpleAccent;
    } else if (task['status'] == 'done') {
      statusText = 'Concluído';
      statusIcon = Icons.check_circle_outline;
      statusColor = Colors.greenAccent;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C).withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Badge de prioridade
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: priorityColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  priorityText,
                  style: TextStyle(color: priorityColor, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
              // Menu de ações rápidas
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white30, size: 18),
                color: const Color(0xFF16161C),
                onSelected: (action) {
                  if (action == 'delete') {
                    _deleteTask(task['_id']);
                  } else {
                    _updateTaskStatus(task['_id'], action);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'todo', child: Text('A Fazer', style: TextStyle(color: Colors.white))),
                  const PopupMenuItem(value: 'in_progress', child: Text('Em Progresso', style: TextStyle(color: Colors.white))),
                  const PopupMenuItem(value: 'review', child: Text('Em Revisão', style: TextStyle(color: Colors.white))),
                  const PopupMenuItem(value: 'done', child: Text('Concluir', style: TextStyle(color: Colors.white))),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Excluir', style: TextStyle(color: Colors.redAccent)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            task['title'] ?? '',
            style: GoogleFonts.inter(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (task['description'] != null && task['description'].toString().trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              task['description'],
              style: GoogleFonts.inter(color: Colors.white54, fontSize: 13, height: 1.3),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(color: Colors.white10),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(statusIcon, color: statusColor, size: 16),
              const SizedBox(width: 6),
              Text(
                statusText,
                style: GoogleFonts.inter(color: statusColor, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
