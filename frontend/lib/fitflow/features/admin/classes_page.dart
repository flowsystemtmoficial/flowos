import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: FlowAppBarTitle(
          title: 'Turmas e Horários',
          icon: Icons.fitness_center_outlined,
          gradientColors: [ClientConfig.primaryColor, ClientConfig.primaryColor.withValues(alpha: 0.7)],
        ),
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
