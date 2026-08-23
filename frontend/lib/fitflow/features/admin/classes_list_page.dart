import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class ClassesListPage extends ConsumerStatefulWidget {
  const ClassesListPage({super.key});

  @override
  ConsumerState<ClassesListPage> createState() => _ClassesListPageState();
}

class _ClassesListPageState extends ConsumerState<ClassesListPage> {
  bool _isLoading = true;
  List<dynamic> _classes = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) {
        throw Exception('Token não encontrado.');
      }

      // Fetch Classes
      final classesResult = await client.query('categories:listByToken', {
        'token': token,
      });

      if (mounted) {
        setState(() {
          _classes = classesResult ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  void _navigateToClassForm([Map<String, dynamic>? category]) async {
    final result = await context.push<bool>('/admin/academia/turmas/formulario', extra: category);

    if (result == true) {
      unawaited(_loadAllData());
    }
  }

  void _navigateToClassDetail(Map<String, dynamic> item) async {
    await context.push('/admin/academia/turmas/detalhe', extra: item);
    unawaited(_loadAllData()); // Refresh on back in case of edits
  }

  void _showClassOptions(Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF09090B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(Icons.info_outline, color: Colors.blueAccent),
                title: const Text('Ver Detalhes da Turma', style: TextStyle(color: Colors.white)),
                onTap: () {
                  context.pop();
                  _navigateToClassDetail(item);
                },
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(Icons.check_circle_outline, color: Colors.greenAccent),
                title: const Text('Fazer Chamada de Presença', style: TextStyle(color: Colors.white)),
                onTap: () {
                  context.pop();
                  context.push('/admin/academia/turmas/presenca', extra: item);
                },
              )),
              Material(color: Colors.transparent, child: ListTile(
                leading: const Icon(Icons.edit_outlined, color: Colors.orangeAccent),
                title: const Text('Editar Turma', style: TextStyle(color: Colors.white)),
                onTap: () {
                  context.pop();
                  _navigateToClassForm(item);
                },
              )),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Color(0xFF1F2937),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Lista de Turmas',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            onPressed: () => _navigateToClassForm(),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: _loadAllData,
            color: Theme.of(context).colorScheme.primary,
            backgroundColor: const Color(0xFF09090B),
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                    ),
                  )
                : _error != null
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
                          Center(
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.redAccent),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      )
                    : _buildClassesList(),
          ),
        ),
      ),
    );
  }

  Widget _buildClassesList() {
    if (_classes.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
          const Center(
            child: Text(
              'Nenhuma turma ativa encontrada',
              style: TextStyle(color: Colors.white54),
            ),
          ),
        ],
      );
    }
    return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 4 : (MediaQuery.of(context).size.width >= 800 ? 3 : (MediaQuery.of(context).size.width >= 600 ? 2 : 1)),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 110,
        ),
        itemCount: _classes.length,
        itemBuilder: (context, index) {
          final item = _classes[index];
          final name = item['name'] ?? 'Turma Sem Nome';
          final teacher = item['teacher'] ?? 'Sem Instrutor';
          final time = item['time'] ?? '--:--';
          final schedule = item['schedule'] ?? 'Dias não configurados';

          return _buildListItem(
            title: name,
            subtitle: 'Instrutor: $teacher\n$schedule',
            trailingText: time,
            imageUrl: item['instructorPhotoUrl'] as String?,
            teacherName: teacher,
            icon: Icons.fitness_center,
            onTap: () => _navigateToClassDetail(item),
            onLongPress: () => _showClassOptions(item),
          );
        },
      );
  }

  Widget _buildListItem({
    required String title,
    required String subtitle,
    required String trailingText,
    IconData? icon,
    String? imageUrl,
    String? teacherName,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    Widget leadingWidget;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      leadingWidget = CircleAvatar(
        radius: 22,
        backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
        backgroundImage: NetworkImage(imageUrl),
      );
    } else if (teacherName != null && teacherName.isNotEmpty && teacherName != 'Sem Instrutor') {
      final initial = teacherName.trim().substring(0, 1).toUpperCase();
      leadingWidget = CircleAvatar(
        radius: 22,
        backgroundColor: Theme.of(context).colorScheme.primary,
        child: Text(
          initial,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      );
    } else {
      leadingWidget = Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon ?? Icons.person_outline, color: Theme.of(context).colorScheme.primary),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF1F2937), width: 1.0),
          ),
          child: Material(color: Colors.transparent, child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            onTap: onTap,
            onLongPress: onLongPress,
            leading: leadingWidget,
            title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            isThreeLine: true,
            trailing: trailingText.isNotEmpty
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Icon(Icons.access_time, color: Colors.white38, size: 16),
                      const SizedBox(height: 4),
                      Text(trailingText, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  )
                : const Icon(Icons.chevron_right, color: Colors.white24),
          )),
        ),
      ),
    );
  }
}
