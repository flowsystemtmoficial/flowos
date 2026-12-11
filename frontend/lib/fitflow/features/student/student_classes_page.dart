import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../admin/classes_list_page.dart';

class StudentClassesPage extends ConsumerWidget {
  const StudentClassesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: FlowAppBarTitle(
          title: 'Turmas e Horários',
          icon: Icons.calendar_view_week_outlined,
          gradientColors: [
            ClientConfig.primaryColor,
            ClientConfig.primaryColor.withValues(alpha: 0.7),
          ],
        ),
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: ClassesListPage(
            isTab: true,
            readOnly: true,
            detailRoute: '/aluno/painel/turmas/detalhe',
          ),
        ),
      ),
    );
  }
}
