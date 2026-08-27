import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'classes_list_page.dart';

class ClassesPage extends ConsumerStatefulWidget {
  final int initialTab;

  const ClassesPage({
    super.key,
    this.initialTab = 0,
  });

  @override
  ConsumerState<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends ConsumerState<ClassesPage> {
  final GlobalKey<ClassesListPageState> _classesTabKey = GlobalKey<ClassesListPageState>();

  void _navigateToClassForm() async {
    final result = await context.push<bool>('/admin/academia/turmas/formulario');
    if (result == true) {
      _classesTabKey.currentState?.loadAllData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: FlowAppBarTitle(
          title: 'Turmas e Horários',
          icon: Icons.fitness_center_outlined,
          gradientColors: [ClientConfig.primaryColor, ClientConfig.primaryColor.withValues(alpha: 0.7)],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
            tooltip: 'Adicionar Turma',
            onPressed: _navigateToClassForm,
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: ClassesListPage(
            key: _classesTabKey,
            isTab: true,
            initialWeeklyView: true,
          ),
        ),
      ),
    );
  }
}
