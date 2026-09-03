import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/admin_access.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';

class ClassesListPage extends ConsumerStatefulWidget {
  final bool isTab;
  final bool initialWeeklyView;
  final bool readOnly;
  final String detailRoute;

  const ClassesListPage({
    super.key,
    this.isTab = false,
    this.initialWeeklyView = true,
    this.readOnly = false,
    this.detailRoute = '/admin/academia/turmas/detalhe',
  });

  @override
  ConsumerState<ClassesListPage> createState() => ClassesListPageState();
}

class ClassesListPageState extends ConsumerState<ClassesListPage> {
  bool _isLoading = true;
  List<dynamic> _classes = [];
  String? _error;

  // Variáveis para o Calendário Semanal
  late bool _isWeeklyView;
  int _selectedDayIndex = DateTime.now().weekday; // 1 (Segunda) a 7 (Domingo)
  final List<String> _weekDays = [
    'Segunda',
    'Terça',
    'Quarta',
    'Quinta',
    'Sexta',
    'Sábado',
    'Domingo'
  ];

  @override
  void initState() {
    super.initState();
    _isWeeklyView = widget.initialWeeklyView;
    loadAllData();
  }

  Future<void> loadAllData() async {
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

          // Ajusta automaticamente o _selectedDayIndex se o dia atual selecionado não tiver aulas
          final activeDays = _getActiveDays();
          if (activeDays.isNotEmpty && !activeDays.contains(_selectedDayIndex)) {
            final today = DateTime.now().weekday;
            if (activeDays.contains(today)) {
              _selectedDayIndex = today;
            } else {
              _selectedDayIndex = activeDays.first;
            }
          }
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
    if (widget.readOnly) return;
    final result = await context.push<bool>('/admin/academia/turmas/formulario', extra: category);

    if (result == true) {
      unawaited(loadAllData());
    }
  }

  void _navigateToClassDetail(Map<String, dynamic> item) async {
    await context.push(widget.detailRoute, extra: item);
    if (!widget.readOnly) {
      unawaited(loadAllData());
    }
  }

  void _showClassOptions(Map<String, dynamic> item) {
    if (widget.readOnly) {
      _navigateToClassDetail(item);
      return;
    }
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
              if (canWriteAdminModule(ref.read(authNotifierProvider).currentUser, 'classes'))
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
    if (widget.isTab) {
      return RefreshIndicator(
        onRefresh: loadAllData,
        color: ClientConfig.primaryColor,
        backgroundColor: const Color(0xFF09090B),
        child: _isLoading
            ? Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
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
                : _isWeeklyView
                    ? LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth >= 900) {
                            return _buildWeeklyGridDesktop();
                          } else {
                            return _buildWeeklyGridMobile();
                          }
                        },
                      )
                    : _buildClassesList(),
      );
    }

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
        title: Text(
          _isWeeklyView ? 'Grade Semanal' : 'Lista de Turmas',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isWeeklyView ? Icons.grid_view : Icons.calendar_view_week,
              color: Colors.white,
            ),
            tooltip: _isWeeklyView ? 'Visualização em Grid' : 'Visualização Semanal',
            onPressed: () => setState(() => _isWeeklyView = !_isWeeklyView),
          ),
          if (!widget.readOnly)
            IconButton(
              icon: const Icon(Icons.add_circle_outline, color: Colors.white, size: 24),
              onPressed: () => _navigateToClassForm(),
            ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: loadAllData,
            color: ClientConfig.primaryColor,
            backgroundColor: const Color(0xFF09090B),
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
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
                    : _isWeeklyView
                        ? LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth >= 900) {
                                return _buildWeeklyGridDesktop();
                              } else {
                                return _buildWeeklyGridMobile();
                              }
                            },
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
        padding: EdgeInsets.only(left: 16, right: 16, bottom: 16, top: widget.isTab ? 16 : 64),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: MediaQuery.of(context).size.width >= 1100 ? 4 : (MediaQuery.of(context).size.width >= 800 ? 3 : (MediaQuery.of(context).size.width >= 600 ? 2 : 1)),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 130,
        ),
        itemCount: _classes.length,
        itemBuilder: (context, index) {
          final item = _classes[index];
          final name = (item['name'] ?? 'Turma Sem Nome').toString().replaceAll(RegExp(r'\s*-\s*\d{2}:\d{2}$'), '');
          final teacher = item['teacher'] ?? 'Sem Instrutor';
          final time = item['time'] ?? '--:--';
          final schedule = item['schedule'] ?? 'Dias não configurados';

          return _buildListItem(
            title: name,
            subtitle: 'Instrutor: $teacher\n$schedule',
            trailingText: time,
            imageUrl: item['instructorPhotoUrl'] as String?,
            teacherName: teacher,
            icon: _getClassIcon(item['iconType'] as String?),
            modalities: List<String>.from(item['modalities'] ?? []),
            onTap: () => _navigateToClassDetail(item),
            onLongPress: () => _showClassOptions(item),
          );
        },
      );
  }

  IconData _getClassIcon(String? iconType) {
    switch (iconType) {
      case 'karate':
        return Icons.sports_mma;
      case 'boxing':
        return Icons.sports_kabaddi;
      case 'wrestling':
        return Icons.fitness_center;
      case 'gym':
        return Icons.sports_gymnastics;
      default:
        return Icons.fitness_center;
    }
  }

  String? _getModalityCover(List<dynamic>? modalities) {
    if (modalities == null || modalities.isEmpty) return null;
    for (final mod in modalities) {
      final normalized = mod.toString().toLowerCase().trim();
      if (normalized.contains('jiu-jitsu') || normalized.contains('jiujitsu')) {
        return 'assets/capas/fitflow/jiujitsu.jpeg';
      } else if (normalized.contains('muay thai') || normalized.contains('muaythai')) {
        return 'assets/capas/fitflow/muaythai.jpeg';
      } else if (normalized.contains('boxe')) {
        return 'assets/capas/fitflow/boxe.jpeg';
      } else if (normalized.contains('mma')) {
        return 'assets/capas/fitflow/mma.jpeg';
      } else if (normalized.contains('kickboxing') || normalized.contains('kick boxing')) {
        return 'assets/capas/kickboxing.jpeg';
      }
    }
    return null;
  }

  Widget _buildListItem({
    required String title,
    required String subtitle,
    required String trailingText,
    IconData? icon,
    String? imageUrl,
    String? teacherName,
    List<String>? modalities,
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
        child: const Icon(Icons.person_outline, color: Colors.white70),
      );
    }

    final coverAsset = _getModalityCover(modalities);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF09090B).withValues(alpha: coverAsset != null ? 0.75 : 1.0),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF1F2937), width: 1.0),
          ),
          child: Stack(
            children: [
              if (coverAsset != null)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: 0.65,
                      heightFactor: 1.0,
                      child: ShaderMask(
                        shaderCallback: (rect) {
                          return LinearGradient(
                            begin: Alignment.centerRight,
                            end: Alignment.centerLeft,
                            colors: [
                              Colors.black.withValues(alpha: 0.55),
                              Colors.transparent,
                            ],
                          ).createShader(rect);
                        },
                        blendMode: BlendMode.dstIn,
                        child: Image.asset(
                          coverAsset,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              Material(
                color: Colors.transparent,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
                  onTap: onTap,
                  onLongPress: onLongPress,
                  leading: leadingWidget,
                  title: Row(
                    children: [
                      if (icon != null) ...[
                        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 18),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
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
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // === MÉTODOS AUXILIARES E INTERFACE DA GRADE HORÁRIA SEMANAL ===

  bool _isClassOnDay(Map<String, dynamic> item, int dayIndex) {
    // dayIndex: 1 para Segunda, 2 para Terça, etc.
    final daysField = item['days'];
    if (daysField is List && daysField.isNotEmpty) {
      return daysField.contains(dayIndex);
    }
    
    // Fallback baseado na string schedule (case insensitive)
    final schedule = (item['schedule'] ?? '').toString().toLowerCase();
    if (dayIndex == 1 && (schedule.contains('seg') || schedule.contains('2ª') || schedule.contains('2a'))) return true;
    if (dayIndex == 2 && (schedule.contains('ter') || schedule.contains('3ª') || schedule.contains('3a'))) return true;
    if (dayIndex == 3 && (schedule.contains('qua') || schedule.contains('4ª') || schedule.contains('4a'))) return true;
    if (dayIndex == 4 && (schedule.contains('qui') || schedule.contains('5ª') || schedule.contains('5a'))) return true;
    if (dayIndex == 5 && (schedule.contains('sex') || schedule.contains('6ª') || schedule.contains('6a'))) return true;
    if (dayIndex == 6 && (schedule.contains('sab') || schedule.contains('sáb'))) return true;
    if (dayIndex == 7 && (schedule.contains('dom'))) return true;
    if (schedule.contains('diari') || schedule.contains('todos os dias') || (schedule.contains('segunda a sexta') && dayIndex <= 5)) return true;
    if (schedule.contains('segunda a sábado') && dayIndex <= 6) return true;
    
    return false;
  }

  List<dynamic> _getClassesForDay(int dayIndex) {
    final filtered = _classes.where((c) => _isClassOnDay(c, dayIndex)).toList();
    // Ordena por horário (time)
    filtered.sort((a, b) {
      final timeA = a['time'] ?? '00:00';
      final timeB = b['time'] ?? '00:00';
      return timeA.compareTo(timeB);
    });
    return filtered;
  }
  List<int> _getActiveDays() {
    final List<int> activeDays = [];
    for (int i = 1; i <= 7; i++) {
      if (_getClassesForDay(i).isNotEmpty) {
        activeDays.add(i);
      }
    }
    return activeDays;
  }
  Widget _buildWeeklyGridDesktop() {
    final activeDays = _getActiveDays();

    if (activeDays.isEmpty) {
      return const SizedBox(
        height: 300,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.calendar_today_outlined, size: 48, color: Colors.white24),
              SizedBox(height: 16),
              Text(
                'Nenhuma turma cadastrada para esta semana.',
                style: TextStyle(color: Colors.white38, fontSize: 15),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12, top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: activeDays.map((dayIndex) {
          final dayName = _weekDays[dayIndex - 1];
          final dayClasses = _getClassesForDay(dayIndex);
          final isToday = DateTime.now().weekday == dayIndex;

          return Container(
            width: 280,
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.015),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: isToday 
                    ? ClientConfig.primaryColor.withValues(alpha: 0.25)
                    : Colors.white.withValues(alpha: 0.05),
                width: isToday ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Day Header
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isToday 
                        ? ClientConfig.primaryColor.withValues(alpha: 0.1) 
                        : Colors.transparent,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        dayName,
                        style: TextStyle(
                          color: isToday ? ClientConfig.primaryColor : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (isToday)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: ClientConfig.primaryColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'HOJE',
                            style: TextStyle(color: Colors.black, fontSize: 8, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                ),
                // Classes List
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  itemCount: dayClasses.length,
                  itemBuilder: (context, idx) {
                    final item = dayClasses[idx];
                    return _buildCompactClassCard(item);
                  },
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildWeeklyGridMobile() {
    final dayClasses = _getClassesForDay(_selectedDayIndex);

    return Padding(
      padding: EdgeInsets.only(top: widget.isTab ? 12 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildMobileDaySelector(),
          const SizedBox(height: 12),
          Expanded(
            child: dayClasses.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 48, color: Colors.white24),
                        const SizedBox(height: 16),
                        Text(
                          'Nenhuma turma agendada para ${_weekDays[_selectedDayIndex - 1]}',
                          style: const TextStyle(color: Colors.white38, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : _buildMobileTimeline(dayClasses),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileDaySelector() {
    final activeDays = _getActiveDays();
    if (activeDays.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 72,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: activeDays.length,
        itemBuilder: (context, index) {
          final dayIndex = activeDays[index];
          final dayName = _weekDays[dayIndex - 1];
          final isSelected = _selectedDayIndex == dayIndex;
          final isToday = DateTime.now().weekday == dayIndex;
          final classesCount = _getClassesForDay(dayIndex).length;

          // Versão curta do nome (ex: Seg, Ter)
          final shortName = dayName.substring(0, 3);

          return GestureDetector(
            onTap: () => setState(() => _selectedDayIndex = dayIndex),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 60,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? LinearGradient(
                        colors: [ClientConfig.primaryColor, ClientConfig.primaryColor.withValues(alpha: 0.7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isSelected 
                    ? null 
                    : Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.1)
                      : (isToday 
                          ? ClientConfig.primaryColor.withValues(alpha: 0.3) 
                          : Colors.white.withValues(alpha: 0.05)),
                  width: 1.2,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: ClientConfig.primaryColor.withValues(alpha: 0.25),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    shortName,
                    style: TextStyle(
                      color: isSelected ? Colors.black : (isToday ? ClientConfig.primaryColor : Colors.white70),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (isToday && !isSelected)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: ClientConfig.primaryColor,
                        shape: BoxShape.circle,
                      ),
                    )
                  else
                    Text(
                      '$classesCount',
                      style: TextStyle(
                        color: isSelected ? Colors.black54 : Colors.white38,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMobileTimeline(List<dynamic> dayClasses) {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: dayClasses.length,
      itemBuilder: (context, index) {
        final item = dayClasses[index];
        final isLast = index == dayClasses.length - 1;

        final name = (item['name'] ?? 'Turma Sem Nome').toString().replaceAll(RegExp(r'\s*-\s*\d{2}:\d{2}$'), '');
        final teacher = item['teacher'] ?? 'Sem Instrutor';
        final time = item['time'] ?? '--:--';
        final schedule = item['schedule'] ?? 'Dias não configurados';
        final imageUrl = item['instructorPhotoUrl'] as String?;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Timeline line and bullet
              Column(
                children: [
                  // Bullet point
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: ClientConfig.primaryColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: ClientConfig.primaryColor.withValues(alpha: 0.5),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  // Line
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: ClientConfig.primaryColor.withValues(alpha: 0.2),
                      ),
                    )
                  else
                    const Expanded(child: SizedBox(height: 20)),
                ],
              ),
              const SizedBox(width: 16),
              // Card Content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _buildListItem(
                    title: name,
                    subtitle: 'Instrutor: $teacher\n$schedule',
                    trailingText: time,
                    imageUrl: imageUrl,
                    teacherName: teacher,
                    icon: _getClassIcon(item['iconType'] as String?),
                    modalities: List<String>.from(item['modalities'] ?? []),
                    onTap: () => _navigateToClassDetail(item),
                    onLongPress: () => _showClassOptions(item),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCompactClassCard(Map<String, dynamic> item) {
    final name = (item['name'] ?? 'Turma Sem Nome').toString().replaceAll(RegExp(r'\s*-\s*\d{2}:\d{2}$'), '');
    final teacher = item['teacher'] ?? 'Sem Instrutor';
    final time = item['time'] ?? '--:--';
    final imageUrl = item['instructorPhotoUrl'] as String?;
    final modalities = List<String>.from(item['modalities'] ?? []);
    final coverAsset = _getModalityCover(modalities);

    return Card(
      color: Colors.white.withValues(alpha: 0.02),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
      ),
      margin: const EdgeInsets.only(bottom: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            if (coverAsset != null)
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: 0.65,
                    heightFactor: 1.0,
                    child: ShaderMask(
                      shaderCallback: (rect) {
                        return LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [
                            Colors.black.withValues(alpha: 0.6),
                            Colors.transparent,
                          ],
                        ).createShader(rect);
                      },
                      blendMode: BlendMode.dstIn,
                      child: Image.asset(
                        coverAsset,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _navigateToClassDetail(item),
              onLongPress: () => _showClassOptions(item),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: ClientConfig.primaryColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            time,
                            style: TextStyle(
                              color: ClientConfig.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        if (imageUrl != null && imageUrl.isNotEmpty)
                          CircleAvatar(
                            radius: 9,
                            backgroundImage: NetworkImage(imageUrl),
                          )
                        else
                          const Icon(Icons.person_outline, size: 10, color: Colors.white38),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            teacher,
                            style: const TextStyle(color: Colors.white54, fontSize: 10),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
