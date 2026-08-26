import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'classes_list_page.dart';
import 'modalities_list_page.dart';

class ClassesPage extends ConsumerStatefulWidget {
  final int initialTab;

  const ClassesPage({
    super.key,
    this.initialTab = 0,
  });

  @override
  ConsumerState<ClassesPage> createState() => _ClassesPageState();
}

class _ClassesPageState extends ConsumerState<ClassesPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _activeTabIndex = 0;

  final GlobalKey<ClassesListPageState> _weeklyTabKey = GlobalKey<ClassesListPageState>();
  final GlobalKey<ClassesListPageState> _listTabKey = GlobalKey<ClassesListPageState>();
  final GlobalKey<ModalitiesListPageState> _modalitiesTabKey = GlobalKey<ModalitiesListPageState>();

  @override
  void initState() {
    super.initState();
    _activeTabIndex = widget.initialTab;
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab,
    );
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      setState(() {
        _activeTabIndex = _tabController.index;
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _navigateToClassForm() async {
    final result = await context.push<bool>('/admin/academia/turmas/formulario');
    if (result == true) {
      _weeklyTabKey.currentState?.loadAllData();
      _listTabKey.currentState?.loadAllData();
    }
  }

  void _navigateToModalityForm() async {
    final result = await context.push<bool>('/admin/academia/turmas/modalidade/formulario');
    if (result == true) {
      _modalitiesTabKey.currentState?.loadAllData();
    }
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
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: FlowAppBarTitle(
          title: 'Turmas e Horários',
          icon: Icons.fitness_center_outlined,
          gradientColors: [ClientConfig.primaryColor, ClientConfig.primaryColor.withValues(alpha: 0.7)],
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: ClientConfig.primaryColor,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white54,
          indicatorSize: TabBarIndicatorSize.tab,
          tabs: const [
            Tab(text: 'Grade Semanal'),
            Tab(text: 'Lista de Turmas'),
            Tab(text: 'Modalidades'),
          ],
        ),
        actions: [
          if (_activeTabIndex == 0 || _activeTabIndex == 1)
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
              tooltip: 'Adicionar Turma',
              onPressed: _navigateToClassForm,
            )
          else if (_activeTabIndex == 2)
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
              tooltip: 'Adicionar Modalidade',
              onPressed: _navigateToModalityForm,
            ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          bottom: false,
          child: TabBarView(
            controller: _tabController,
            children: [
              ClassesListPage(
                key: _weeklyTabKey,
                isTab: true,
                initialWeeklyView: true,
              ),
              ClassesListPage(
                key: _listTabKey,
                isTab: true,
                initialWeeklyView: false,
              ),
              ModalitiesListPage(
                key: _modalitiesTabKey,
                isTab: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
