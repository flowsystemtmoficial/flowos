import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../../core/config/app_config.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/auth/auth_service.dart';
import '../data/appointment_service.dart';
import '../../members/data/member_service.dart';
import '../../services/data/service_service.dart';
import '../../../core/auth/business_localization.dart';

enum CalendarViewType { day, week, month }

class _CalendarData {
  final List<String> barbers;
  final List<Map<String, dynamic>> appointments;
  final Map<String, String> servicePrices;
  final Map<String, int> serviceDurations;

  const _CalendarData({
    required this.barbers,
    required this.appointments,
    required this.servicePrices,
    required this.serviceDurations,
  });
}

class _AppLayoutPosition {
  final int columnIndex;
  final int overlapCount;
  const _AppLayoutPosition({required this.columnIndex, required this.overlapCount});
}

class AppointmentsCalendarScreen extends ConsumerStatefulWidget {
  final String initialView;
  const AppointmentsCalendarScreen({super.key, this.initialView = 'day'});

  @override
  ConsumerState<AppointmentsCalendarScreen> createState() =>
      _AppointmentsCalendarScreenState();
}

class _AppointmentsCalendarScreenState
    extends ConsumerState<AppointmentsCalendarScreen> {
  static const int _dayStartHour = 9;
  static const int _dayEndHour = 20;
  static const int _slotMinutes = 30;
  static const double _slotHeight = 76.0;
  static const double _timeColumnWidth = 52.0;

  late DateTime _selectedDate;
  late CalendarViewType _viewType;
  String? _selectedBarberName;
  final ScrollController _dayScrollController = ScrollController();
  final ScrollController _weekScrollController = ScrollController();
  bool _hasActivatedOnce = false;

  double get _pixelsPerMinute => _slotHeight / _slotMinutes;

  int get _totalDayMinutes => (_dayEndHour - _dayStartHour) * 60;

  double get _dayGridHeight => _totalDayMinutes * _pixelsPerMinute;

  String get _screenTitle => switch (_viewType) {
        CalendarViewType.day => 'Visão Diária',
        CalendarViewType.week => 'Visão Semanal',
        CalendarViewType.month => 'Visão Mensal',
      };

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _selectedBarberName = 'Todos';
    _viewType = switch (widget.initialView) {
      'week' => CalendarViewType.week,
      'month' => CalendarViewType.month,
      _ => CalendarViewType.day,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.invalidate(appointmentsProvider);
        _scrollToCurrentTime();
      }
    });
  }

  @override
  void activate() {
    super.activate();
    if (_hasActivatedOnce) {
      ref.invalidate(appointmentsProvider);
    }
    _hasActivatedOnce = true;
  }

  @override
  void dispose() {
    _dayScrollController.dispose();
    _weekScrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrentTime() {
    final now = DateTime.now();
    final minutesFromStart =
        (now.hour - _dayStartHour) * 60 + now.minute - 60;
    final offset = (minutesFromStart * _pixelsPerMinute)
        .clamp(0.0, _dayGridHeight - 200);

    if (_viewType == CalendarViewType.day) {
      if (!_isSameDay(_selectedDate, now)) return;
      if (!_dayScrollController.hasClients) return;
      _dayScrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    } else if (_viewType == CalendarViewType.week) {
      final start = _startOfWeek;
      final end = start.add(const Duration(days: 6));
      final todayNormalized = DateTime(now.year, now.month, now.day);
      final startCompare = DateTime(start.year, start.month, start.day);
      final endCompare = DateTime(end.year, end.month, end.day);
      
      final isCurrentWeek = (todayNormalized.isAfter(startCompare) || _isSameDay(todayNormalized, startCompare)) &&
          (todayNormalized.isBefore(endCompare) || _isSameDay(todayNormalized, endCompare));
          
      if (!isCurrentWeek) return;
      if (!_weekScrollController.hasClients) return;
      _weekScrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    }
  }

  String _getWeekday(int weekday) {
    return switch (weekday) {
      1 => 'SEG',
      2 => 'TER',
      3 => 'QUA',
      4 => 'QUI',
      5 => 'SEX',
      6 => 'SAB',
      7 => 'DOM',
      _ => '',
    };
  }

  DateTime _getAppointmentDate(Map<String, dynamic> app) {
    if (app['date'] is DateTime) return app['date'] as DateTime;
    if (app['date'] is String) {
      return parseAppointmentDate(app['date'] as String, 0);
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day)
        .add(Duration(days: app['dateOffset'] ?? 0));
  }

  void _openNewAppointment({
    required String barber,
    required String date,
    String? time,
  }) {
    context.push(
      Uri(
        path: '/dashboard/new',
        queryParameters: {
          'barber': barber,
          'date': date,
          if (time != null) 'time': time,
        },
      ).toString(),
    );
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  DateTime get _startOfWeek =>
      _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));

  int _parseTimeToMinutes(String time) {
    final parts = time.split(':');
    final hour = int.tryParse(parts.first) ?? _dayStartHour;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return hour * 60 + minute;
  }

  int _appointmentDuration(Map<String, dynamic> app, Map<String, int> durations) {
    final fromService = durations[app['service'] as String? ?? ''];
    if (fromService != null && fromService > 0) return fromService;
    return app['durationMinutes'] as int? ?? 30;
  }

  int _appointmentEndMinutes(Map<String, dynamic> app, Map<String, int> durations) {
    return _parseTimeToMinutes(app['time'] as String? ?? '08:00') +
        _appointmentDuration(app, durations);
  }

  Set<String> _conflictingIds(
    List<Map<String, dynamic>> apps,
    Map<String, int> durations,
  ) {
    final sorted = List<Map<String, dynamic>>.from(apps)
      ..sort(
        (a, b) => _parseTimeToMinutes(a['time'] as String? ?? '00:00')
            .compareTo(_parseTimeToMinutes(b['time'] as String? ?? '00:00')),
      );

    final conflicts = <String>{};
    for (var i = 0; i < sorted.length; i++) {
      final current = sorted[i];
      final currentId = current['id'] as String?;
      if (currentId == null) continue;

      final end = _appointmentEndMinutes(current, durations);

      for (var j = i + 1; j < sorted.length; j++) {
        final next = sorted[j];
        final nextId = next['id'] as String?;
        if (nextId == null) continue;

        final nextStart =
            _parseTimeToMinutes(next['time'] as String? ?? '00:00');
        if (nextStart < end) {
          conflicts.add(currentId);
          conflicts.add(nextId);
        } else {
          break;
        }
      }
    }
    return conflicts;
  }

  Map<String, _AppLayoutPosition> _calculateAppLayoutPositions(
    List<Map<String, dynamic>> apps,
    Map<String, int> serviceDurations,
  ) {
    final sortedApps = List<Map<String, dynamic>>.from(apps)
      ..sort((a, b) => _parseTimeToMinutes(a['time'] as String? ?? '00:00')
          .compareTo(_parseTimeToMinutes(b['time'] as String? ?? '00:00')));

    final appPositions = <String, _AppLayoutPosition>{};
    final activeApps = <Map<String, dynamic>>[];
    
    for (final app in sortedApps) {
      final start = _parseTimeToMinutes(app['time'] as String? ?? '08:00');
      
      activeApps.removeWhere((active) {
        final activeStart = _parseTimeToMinutes(active['time'] as String? ?? '08:00');
        final activeDuration = _appointmentDuration(active, serviceDurations);
        return activeStart + activeDuration <= start;
      });
      
      final occupiedColumns = activeApps.map((active) => appPositions[active['id']]?.columnIndex ?? 0).toSet();
      int colIndex = 0;
      while (occupiedColumns.contains(colIndex)) {
        colIndex++;
      }
      
      activeApps.add(app);
      appPositions[app['id'] as String? ?? ''] = _AppLayoutPosition(
        columnIndex: colIndex,
        overlapCount: 1,
      );
    }
    
    for (final app in sortedApps) {
      final start = _parseTimeToMinutes(app['time'] as String? ?? '08:00');
      final duration = _appointmentDuration(app, serviceDurations);
      final end = start + duration;
      final appId = app['id'] as String? ?? '';
      
      final overlapping = sortedApps.where((other) {
        final otherStart = _parseTimeToMinutes(other['time'] as String? ?? '08:00');
        final otherDuration = _appointmentDuration(other, serviceDurations);
        final otherEnd = otherStart + otherDuration;
        
        return otherStart < end && start < otherEnd;
      }).toList();
      
      int maxColIndex = 0;
      for (final other in overlapping) {
        final otherId = other['id'] as String? ?? '';
        final otherColIndex = appPositions[otherId]?.columnIndex ?? 0;
        if (otherColIndex > maxColIndex) {
          maxColIndex = otherColIndex;
        }
      }
      
      final pos = appPositions[appId];
      if (pos != null) {
        appPositions[appId] = _AppLayoutPosition(
          columnIndex: pos.columnIndex,
          overlapCount: maxColIndex + 1,
        );
      }
    }
    
    return appPositions;
  }

  double _topFromTime(String time) {
    final minutesFromStart =
        _parseTimeToMinutes(time) - _dayStartHour * 60;
    return minutesFromStart * _pixelsPerMinute;
  }

  double _heightFromDuration(int durationMinutes) {
    return durationMinutes * _pixelsPerMinute;
  }

  String _formatTimeLabel(int totalMinutes) {
    final hour = totalMinutes ~/ 60;
    final minute = totalMinutes % 60;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  List<Map<String, dynamic>> _getAppointmentsForBarberAndPeriod(
    String barber,
    List<Map<String, dynamic>> appointmentsList,
  ) {
    return appointmentsList.where((app) {
      if (barber != 'Todos' && !barberNamesMatch(app['barber'] as String?, barber)) return false;
      final appDate = _getAppointmentDate(app);

      return switch (_viewType) {
        CalendarViewType.day => _isSameDay(appDate, _selectedDate),
        CalendarViewType.week => () {
            final start = _startOfWeek;
            final end = start.add(const Duration(days: 6));
            final target =
                DateTime(appDate.year, appDate.month, appDate.day);
            final startCompare =
                DateTime(start.year, start.month, start.day);
            final endCompare = DateTime(end.year, end.month, end.day);
            return (target.isAfter(startCompare) ||
                    _isSameDay(target, startCompare)) &&
                (target.isBefore(endCompare) ||
                    _isSameDay(target, endCompare));
          }(),
        CalendarViewType.month =>
          appDate.month == _selectedDate.month &&
              appDate.year == _selectedDate.year,
      };
    }).toList();
  }

  bool _isStaffMember(Member member) {
    const staffRoles = {
      'barbeiro',
      'barber',
      'admin',
      'barber_admin',
      'employee',
      'manager',
    };
    return staffRoles.contains(member.role.toLowerCase().trim());
  }

  _CalendarData _buildCalendarData({
    required List<Member> members,
    required List<ServiceModel> services,
    required List<Appointment> appointments,
  }) {
    final barbers = members
        .where(_isStaffMember)
        .map((m) => m.name)
        .where((name) => name.isNotEmpty)
        .toList();

    final servicePrices = <String, String>{};
    final serviceDurations = <String, int>{};
    final servicePhotos = <String, String?>{};
    for (final s in services) {
      servicePrices[s.name] = s.formattedPrice;
      if (s.durationMinutes != null && s.durationMinutes! > 0) {
        serviceDurations[s.name] = s.durationMinutes!;
      }
      servicePhotos[s.name] = s.photoUrl;
    }

    for (final a in appointments) {
      final barberName = a.barber;
      if (barberName != null &&
          barberName.isNotEmpty &&
          !barbers.contains(barberName)) {
        barbers.add(barberName);
      }
    }

    final displayedAppointments = <Map<String, dynamic>>[];
    for (final a in appointments) {
      final appDate = a.localDate;
      
      int duration = 30;
      String price = 'R\$ 0,00';
      String? photo;
      
      if (a.service.contains(' + ')) {
        final parts = a.service.split(' + ');
        int totalDur = 0;
        int totalCents = 0;
        for (final p in parts) {
          final trimmed = p.trim();
          totalDur += serviceDurations[trimmed] ?? 30;
          
          final sObj = services.firstWhere(
            (s) => s.name.toLowerCase() == trimmed.toLowerCase(), 
            orElse: () => ServiceModel(id: '', name: '', priceCents: 0, active: false, createdAt: 0)
          );
          if (sObj.id.isNotEmpty) {
            totalCents += sObj.priceCents;
            if (photo == null && sObj.photoUrl != null) {
              photo = sObj.photoUrl;
            }
          }
        }
        duration = totalDur;
        price = 'R\$ ${(totalCents / 100.0).toStringAsFixed(2).replaceAll('.', ',')}';
      } else {
        duration = serviceDurations[a.service] ?? 30;
        price = servicePrices[a.service] ?? 'R\$ 50,00';
        photo = servicePhotos[a.service];
      }

      displayedAppointments.add({
        'id': a.id,
        'client': a.customerName,
        'service': a.service,
        'barber': a.barber ??
            (barbers.isNotEmpty ? barbers.first : 'Desconhecido'),
        'time': a.time,
        'date': appDate,
        'status': 'Confirmado',
        'price': price,
        'durationMinutes': duration,
        'photoUrl': photo,
      });
    }

    return _CalendarData(
      barbers: barbers,
      appointments: displayedAppointments,
      servicePrices: servicePrices,
      serviceDurations: serviceDurations,
    );
  }

  List<Member> _extractStaffMembers(List<Member> members) {
    return members.where(_isStaffMember).where((m) => m.name.isNotEmpty).toList();
  }

  String _firstName(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isNotEmpty ? parts.first : name;
  }

  Widget _buildMemberAvatar(
    Member member,
    Color primaryColor, {
    double radius = 11,
  }) {
    final photoUrl = member.photoUrl;
    if (photoUrl != null && photoUrl.isNotEmpty) {
      if (photoUrl.startsWith('data:image')) {
        return CircleAvatar(
          radius: radius,
          backgroundImage: MemoryImage(
            base64Decode(photoUrl.split(',').last),
          ),
        );
      }
      return CircleAvatar(
        radius: radius,
        backgroundImage: NetworkImage(normalizeUrl(photoUrl)),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: primaryColor.withValues(alpha: 0.15),
      child: Text(
        member.name.isNotEmpty ? member.name[0] : '?',
        style: TextStyle(
          color: primaryColor,
          fontWeight: FontWeight.bold,
          fontSize: radius * 0.85,
        ),
      ),
    );
  }

  void _ensureSelectedBarberFromMembers(List<Member> members) {
    if (members.isEmpty) return;

    final currentIsValid = _selectedBarberName == 'Todos' || (_selectedBarberName != null &&
        members.any((m) => barberNamesMatch(m.name, _selectedBarberName)));

    if (!currentIsValid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final currentUser = ref.read(currentUserProvider);
          final myMember = members.firstWhere(
            (m) => m.email != null && currentUser?.email != null && m.email!.trim().toLowerCase() == currentUser!.email.trim().toLowerCase(),
            orElse: () => members.first,
          );
          setState(() => _selectedBarberName = myMember.name);
        }
      });
    }
  }

  void _ensureSelectedBarber(List<String> barbers) {
    if (barbers.isEmpty) return;

    final currentIsValid = _selectedBarberName == 'Todos' || (_selectedBarberName != null &&
        barbers.any((b) => barberNamesMatch(b, _selectedBarberName)));

    if (!currentIsValid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final currentUser = ref.read(currentUserProvider);
          final membersAsync = ref.read(membersProvider);
          String defaultBarber = barbers.first;
          if (membersAsync.hasValue) {
            final myMember = membersAsync.value!.firstWhere(
              (m) => m.email != null && currentUser?.email != null && m.email!.trim().toLowerCase() == currentUser!.email.trim().toLowerCase(),
              orElse: () => membersAsync.value!.first,
            );
            if (barbers.any((b) => barberNamesMatch(b, myMember.name))) {
              defaultBarber = myMember.name;
            }
          }
          setState(() => _selectedBarberName = defaultBarber);
        }
      });
    }
  }

  String _formatDayLabel(DateTime date) {
    const months = [
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];

    final today = DateTime.now();
    final dayMonth =
        '${date.day} de ${months[date.month - 1]}';

    if (_isSameDay(date, today)) return '$dayMonth';
    if (_isSameDay(date, today.add(const Duration(days: 1)))) {
      return 'Amanhã, $dayMonth';
    }
    if (_isSameDay(date, today.subtract(const Duration(days: 1)))) {
      return 'Ontem, $dayMonth';
    }

    return '${_getWeekday(date.weekday)}, $dayMonth';
  }

  void _shiftSelectedDay(int delta) {
    if (_viewType == CalendarViewType.month) {
      setState(() {
        var newMonth = _selectedDate.month + delta;
        var newYear = _selectedDate.year;
        if (newMonth > 12) {
          newMonth = 1;
          newYear++;
        } else if (newMonth < 1) {
          newMonth = 12;
          newYear--;
        }
        _selectedDate = DateTime(newYear, newMonth, 1);
      });
    } else {
      final normalized = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
      );
      setState(() => _selectedDate = normalized.add(Duration(days: delta)));
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentTime());
    }
  }

  Widget _buildCalendarBody(
    Color primaryColor,
    AsyncValue<List<Member>> membersAsync,
    AsyncValue<List<ServiceModel>> servicesAsync,
    AsyncValue<List<Appointment>> appointmentsAsync,
  ) {
    final loc = ref.read(businessLocalizationProvider);
    if (membersAsync.isLoading ||
        servicesAsync.isLoading ||
        appointmentsAsync.isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (membersAsync.hasError) {
      return _buildEmptyState(
        primaryColor,
        'Erro ao carregar equipe',
        'Não foi possível listar os profissionais.',
      );
    }

    if (servicesAsync.hasError) {
      return _buildEmptyState(
        primaryColor,
        'Erro ao carregar serviços',
        'Tente novamente em instantes.',
      );
    }

    if (appointmentsAsync.hasError) {
      return _buildEmptyState(
        primaryColor,
        'Erro ao carregar agendamentos',
        'Tente novamente em instantes.',
      );
    }

    final data = _buildCalendarData(
      members: membersAsync.value ?? [],
      services: servicesAsync.value ?? [],
      appointments: appointmentsAsync.value ?? [],
    );

    if (data.barbers.isEmpty) {
      return _buildEmptyState(
        primaryColor,
        'Nenhum profissional',
        'Cadastre ${loc.barbersText.toLowerCase()} em Membros para ver a agenda.',
        onAction: () => context.push('/barbers/new'),
        actionLabel: loc.newBarberText,
      );
    }

    if (_viewType == CalendarViewType.day) {
      _ensureSelectedBarber(data.barbers);
      final barber = _selectedBarberName ?? data.barbers.first;

      return _buildSingleBarberDayTimeline(primaryColor, data, barber);
    } else if (_viewType == CalendarViewType.week) {
      _ensureSelectedBarber(data.barbers);
      final barber = _selectedBarberName ?? data.barbers.first;

      return _buildWeeklyTimeline(primaryColor, data, barber);
    }
    return _buildMonthGrid(primaryColor, data);
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    final membersAsync = ref.watch(membersProvider);
    final servicesAsync = ref.watch(servicesProvider);
    final appointmentsAsync = ref.watch(appointmentsProvider);

    final dayStaff = membersAsync.maybeWhen(
      data: _extractStaffMembers,
      orElse: () => <Member>[],
    );

    if ((_viewType == CalendarViewType.day || _viewType == CalendarViewType.week) && dayStaff.isNotEmpty) {
      _ensureSelectedBarberFromMembers(dayStaff);
    }

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: _screenTitle,
          icon: Icons.calendar_month,
          automaticallyImplyLeading: true,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: () => context.push('/dashboard/new'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, color: Colors.black, size: 16),
                      SizedBox(width: 4),
                      Text(
                        'Novo',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              _buildPeriodNavigator(primaryColor, staffMembers: dayStaff),
              const SizedBox(height: 16),
              Expanded(
                child: _buildCalendarBody(
                  primaryColor,
                  membersAsync,
                  servicesAsync,
                  appointmentsAsync,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDayAndBarberHeader(Color primaryColor, List<Member> staffMembers) {
    final String label;
    if (_viewType == CalendarViewType.week) {
      final start = _startOfWeek;
      final end = start.add(const Duration(days: 6));
      label =
          '${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')} a ${end.day.toString().padLeft(2, '0')}/${end.month.toString().padLeft(2, '0')}';
    } else if (_viewType == CalendarViewType.month) {
      const months = [
        'Janeiro',
        'Fevereiro',
        'Março',
        'Abril',
        'Maio',
        'Junho',
        'Julho',
        'Agosto',
        'Setembro',
        'Outubro',
        'Novembro',
        'Dezembro',
      ];
      label = '${months[_selectedDate.month - 1]} de ${_selectedDate.year}';
    } else {
      label = _formatDayLabel(_selectedDate);
    }
    
    final Member? selectedMember = staffMembers.isEmpty
        ? null
        : staffMembers.firstWhere(
            (m) => barberNamesMatch(m.name, _selectedBarberName),
            orElse: () => staffMembers.first,
          );

    return Container(
      height: 56,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF09090B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1F2937), width: 1.5),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, color: Colors.white),
            onPressed: () => _shiftSelectedDay(_viewType == CalendarViewType.week ? -7 : -1),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right, color: Colors.white),
            onPressed: () => _shiftSelectedDay(_viewType == CalendarViewType.week ? 7 : 1),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          ),
          if (staffMembers.isNotEmpty) ...[
            Container(
              width: 1,
              height: 28,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              color: const Color(0xFF1F2937),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _buildBarberDropdown(
                primaryColor,
                staffMembers,
                _selectedBarberName,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBarberDropdown(
    Color primaryColor,
    List<Member> staffMembers,
    String? selectedBarberName,
  ) {
    final dropdownValue = selectedBarberName ?? 'Todos';

    final List<DropdownMenuItem<String>> items = [
      DropdownMenuItem<String>(
        value: 'Todos',
        child: Row(
          children: [
            CircleAvatar(
              radius: 11,
              backgroundColor: primaryColor.withValues(alpha: 0.15),
              child: Icon(Icons.people, color: primaryColor, size: 12),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Todos',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      ...staffMembers.map(
        (member) => DropdownMenuItem<String>(
          value: member.name,
          child: Row(
            children: [
              _buildMemberAvatar(member, primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _firstName(member.name),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    ];

    final List<Widget> Function(BuildContext) selectedItemBuilder = (context) {
      return [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 10,
              backgroundColor: primaryColor.withValues(alpha: 0.15),
              child: Icon(Icons.people, color: primaryColor, size: 10),
            ),
            const SizedBox(width: 6),
            const Text('Todos'),
          ],
        ),
        ...staffMembers.map(
          (member) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMemberAvatar(member, primaryColor, radius: 10),
              const SizedBox(width: 6),
              Text(_firstName(member.name)),
            ],
          ),
        ),
      ];
    };

    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: dropdownValue,
        isExpanded: false,
        isDense: true,
        dropdownColor: const Color(0xFF16161C),
        borderRadius: BorderRadius.circular(12),
        icon: Icon(Icons.expand_more, color: primaryColor, size: 18),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        selectedItemBuilder: selectedItemBuilder,
        items: items,
        onChanged: (value) {
          if (value != null) setState(() => _selectedBarberName = value);
        },
      ),
    );
  }

  Widget _buildSingleBarberDayTimeline(
    Color primaryColor,
    _CalendarData data,
    String barber,
  ) {
    final apps =
        _getAppointmentsForBarberAndPeriod(barber, data.appointments);
    final conflicts = _conflictingIds(apps, data.serviceDurations);
    final dateStr = formatAppointmentDate(_selectedDate);
    final isToday = _isSameDay(_selectedDate, DateTime.now());

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF1F2937)),
            ),
            child: SingleChildScrollView(
              controller: _dayScrollController,
              physics: const BouncingScrollPhysics(),
              child: SizedBox(
                height: _dayGridHeight,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTimeLabelsColumn(),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, stackConstraints) {
                          final double totalWidth = stackConstraints.maxWidth;
                          final appPositions = _calculateAppLayoutPositions(apps, data.serviceDurations);

                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Column(
                                children: List.generate(
                                  _totalDayMinutes ~/ _slotMinutes,
                                  (index) {
                                    final slotMinutes =
                                        _dayStartHour * 60 + index * _slotMinutes;
                                    final timeStr =
                                        _formatTimeLabel(slotMinutes);
                                    return GestureDetector(
                                      onTap: () => _openNewAppointment(
                                        barber: barber,
                                        time: timeStr,
                                        date: dateStr,
                                      ),
                                      behavior: HitTestBehavior.opaque,
                                      child: Container(
                                        height: _slotHeight,
                                        decoration: BoxDecoration(
                                          color: index.isEven
                                              ? Colors.white
                                                  .withValues(alpha: 0.015)
                                              : Colors.transparent,
                                          border: Border(
                                            bottom: BorderSide(
                                              color: const Color(0xFF1F2937)
                                                  .withValues(alpha: 0.35),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              ...apps.map((app) {
                                final duration = _appointmentDuration(
                                  app,
                                  data.serviceDurations,
                                );
                                final top = _topFromTime(
                                  app['time'] as String? ?? '08:00',
                                );
                                final height = _heightFromDuration(duration);
                                final hasConflict =
                                    conflicts.contains(app['id']);

                                if (top + height <= 0 || top >= _dayGridHeight) {
                                  return const SizedBox.shrink();
                                }

                                final pos = appPositions[app['id']];
                                final colIdx = pos?.columnIndex ?? 0;
                                final overlap = pos?.overlapCount ?? 1;

                                final double cardWidth = (totalWidth - 16) / overlap;
                                final double leftOffset = 8 + (colIdx * cardWidth);

                                return Positioned(
                                  top: top + 2,
                                  left: leftOffset,
                                  width: cardWidth,
                                  height: (height - 4)
                                      .clamp(28.0, _dayGridHeight - top),
                                  child: _buildAppointmentBlock(
                                    app,
                                    primaryColor,
                                    hasConflict: hasConflict,
                                    blockHeight: (height - 4)
                                        .clamp(28.0, _dayGridHeight - top),
                                  ),
                                );
                              }),
                              if (isToday) _buildNowIndicator(primaryColor),
                            ],
                          );
                        }
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodNavigator(
    Color primaryColor, {
    List<Member> staffMembers = const [],
  }) {
    return _buildDayAndBarberHeader(primaryColor, staffMembers);
  }

  Widget _buildTimeLabelsColumn() {
    final slots = _totalDayMinutes ~/ _slotMinutes;
    return SizedBox(
      width: _timeColumnWidth,
      child: Column(
        children: List.generate(slots + 1, (index) {
          final totalMinutes = _dayStartHour * 60 + index * _slotMinutes;
          final showLabel = index % 2 == 0;
          return SizedBox(
            height: index < slots ? _slotHeight : 0,
            child: showLabel
                ? Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2, right: 6),
                      child: Text(
                        _formatTimeLabel(totalMinutes),
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : null,
          );
        }),
      ),
    );
  }

  Widget _buildNowIndicator(Color primaryColor) {
    final now = DateTime.now();
    if (now.hour < _dayStartHour || now.hour >= _dayEndHour) {
      return const SizedBox.shrink();
    }

    final top = _topFromTime('${now.hour}:${now.minute}');
    return Positioned(
      top: top,
      left: 0,
      right: 0,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: primaryColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withValues(alpha: 0.6),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              height: 2,
              color: primaryColor.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyTimeline(
    Color primaryColor,
    _CalendarData data,
    String barber,
  ) {
    final start = _startOfWeek;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF1F2937)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final double availableWidth = constraints.maxWidth;
                final double minWidthNeeded = _timeColumnWidth + (7 * 180.0);
                final double columnWidth = (kIsWeb && availableWidth > minWidthNeeded)
                    ? (availableWidth - _timeColumnWidth) / 7
                    : 180.0;

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: SizedBox(
                    width: _timeColumnWidth + (7 * columnWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const SizedBox(width: _timeColumnWidth),
                            ...List.generate(7, (index) {
                              final dayDate = start.add(Duration(days: index));
                              final isDayToday = _isSameDay(dayDate, DateTime.now());
                              return Container(
                                width: columnWidth,
                                height: 45,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF09090B).withValues(alpha: 0.6),
                                  border: Border(
                                    bottom: const BorderSide(color: Color(0xFF1F2937), width: 1.5),
                                    right: BorderSide(
                                      color: const Color(0xFF1F2937).withValues(alpha: 0.3),
                                    ),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${_getWeekday(dayDate.weekday)} ${dayDate.day.toString().padLeft(2, '0')}',
                                  style: TextStyle(
                                    color: isDayToday ? primaryColor : Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            controller: _weekScrollController,
                            physics: const BouncingScrollPhysics(),
                            child: SizedBox(
                              height: _dayGridHeight,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildTimeLabelsColumn(),
                                  ...List.generate(7, (dayIndex) {
                                    final dayDate = start.add(Duration(days: dayIndex));
                                    final dateStr = formatAppointmentDate(dayDate);
                                    final isDayToday = _isSameDay(dayDate, DateTime.now());
                                    
                                    final List<Map<String, dynamic>> dayApps = data.appointments.where((app) {
                                      if (barber != 'Todos' && !barberNamesMatch(app['barber'] as String?, barber)) return false;
                                      final appDate = _getAppointmentDate(app);
                                      return _isSameDay(appDate, dayDate);
                                    }).toList();

                                    final conflicts = _conflictingIds(dayApps, data.serviceDurations);
                                    final appPositions = _calculateAppLayoutPositions(dayApps, data.serviceDurations);

                                    return Container(
                                      width: columnWidth,
                                      height: _dayGridHeight,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          right: BorderSide(
                                            color: const Color(0xFF1F2937).withValues(alpha: 0.3),
                                          ),
                                        ),
                                      ),
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Column(
                                            children: List.generate(
                                              _totalDayMinutes ~/ _slotMinutes,
                                              (slotIndex) {
                                                final slotMinutes = _dayStartHour * 60 + slotIndex * _slotMinutes;
                                                final timeStr = _formatTimeLabel(slotMinutes);
                                                return GestureDetector(
                                                  onTap: () => _openNewAppointment(
                                                    barber: barber,
                                                    time: timeStr,
                                                    date: dateStr,
                                                  ),
                                                  behavior: HitTestBehavior.opaque,
                                                  child: Container(
                                                    height: _slotHeight,
                                                    decoration: BoxDecoration(
                                                      color: slotIndex.isEven
                                                          ? Colors.white.withValues(alpha: 0.015)
                                                          : Colors.transparent,
                                                      border: Border(
                                                        bottom: BorderSide(
                                                          color: const Color(0xFF1F2937).withValues(alpha: 0.2),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                          ...dayApps.map((app) {
                                            final duration = _appointmentDuration(app, data.serviceDurations);
                                            final top = _topFromTime(app['time'] as String? ?? '08:00');
                                            final height = _heightFromDuration(duration);
                                            final hasConflict = conflicts.contains(app['id']);

                                            if (top + height <= 0 || top >= _dayGridHeight) {
                                              return const SizedBox.shrink();
                                            }

                                            final pos = appPositions[app['id']];
                                            final colIdx = pos?.columnIndex ?? 0;
                                            final overlap = pos?.overlapCount ?? 1;

                                            final double cardWidth = (columnWidth - 8) / overlap;
                                            final double leftOffset = 4 + (colIdx * cardWidth);

                                            return Positioned(
                                              top: top + 2,
                                              left: leftOffset,
                                              width: cardWidth,
                                              height: (height - 4).clamp(28.0, _dayGridHeight - top),
                                              child: _buildAppointmentBlock(
                                                app,
                                                primaryColor,
                                                hasConflict: hasConflict,
                                                blockHeight: (height - 4).clamp(28.0, _dayGridHeight - top),
                                              ),
                                            );
                                          }),
                                          if (isDayToday) _buildNowIndicator(primaryColor),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMonthGrid(Color primaryColor, _CalendarData data) {
    final List<DateTime> daysInMonthGrid = _generateDaysForMonthGrid(_selectedDate);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF1F2937)),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                _buildWeekDaysHeader(),
                const SizedBox(height: 8),
                Expanded(
                  child: GridView.builder(
                    physics: const BouncingScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                      childAspectRatio: 0.85,
                    ),
                    itemCount: daysInMonthGrid.length,
                    itemBuilder: (context, index) {
                      final dayDate = daysInMonthGrid[index];
                      final isCurrentMonth = dayDate.month == _selectedDate.month;
                      final isToday = _isSameDay(dayDate, DateTime.now());

                      final dayApps = data.appointments.where((app) {
                        if (_selectedBarberName != 'Todos' &&
                            !barberNamesMatch(app['barber'] as String?, _selectedBarberName)) {
                          return false;
                        }
                        final appDate = _getAppointmentDate(app);
                        return _isSameDay(appDate, dayDate);
                      }).toList();

                      return GestureDetector(
                        onTap: () => _showDayAppointmentsBottomSheet(dayDate, dayApps, primaryColor),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isToday
                                ? primaryColor.withValues(alpha: 0.08)
                                : const Color(0xFF16161C).withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isToday
                                  ? primaryColor.withValues(alpha: 0.5)
                                  : Colors.white.withValues(alpha: isCurrentMonth ? 0.05 : 0.01),
                              width: isToday ? 1.5 : 1.0,
                            ),
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                top: 6,
                                left: 8,
                                child: Text(
                                  dayDate.day.toString(),
                                  style: TextStyle(
                                    color: isCurrentMonth
                                        ? (isToday ? primaryColor : Colors.white)
                                        : Colors.white24,
                                    fontSize: 12,
                                    fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (dayApps.isNotEmpty)
                                Positioned(
                                  bottom: 8,
                                  left: 0,
                                  right: 0,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: primaryColor,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: primaryColor.withValues(alpha: 0.5),
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${dayApps.length}',
                                        style: TextStyle(
                                          color: primaryColor.withValues(alpha: 0.85),
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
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

  Widget _buildWeekDaysHeader() {
    final weekdays = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    return Row(
      children: weekdays.map((label) {
        return Expanded(
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white38,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  List<DateTime> _generateDaysForMonthGrid(DateTime monthDate) {
    final firstDay = DateTime(monthDate.year, monthDate.month, 1);
    final int daysBefore = firstDay.weekday % 7;
    final startDate = firstDay.subtract(Duration(days: daysBefore));
    return List.generate(42, (index) => startDate.add(Duration(days: index)));
  }

  void _showDayAppointmentsBottomSheet(
    DateTime dayDate,
    List<Map<String, dynamic>> dayApps,
    Color primaryColor,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF16161C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20.0, 20.0, 20.0, 10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Agendamentos - ${dayDate.day.toString().padLeft(2, '0')}/${dayDate.month.toString().padLeft(2, '0')}',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (dayApps.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32.0),
                      child: Column(
                        children: [
                          const Icon(Icons.event_busy, color: Colors.white24, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            'Nenhum agendamento para este dia.',
                            style: GoogleFonts.inter(
                              color: Colors.white38,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: dayApps.length,
                      itemBuilder: (context, index) {
                        final app = dayApps[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          color: const Color(0xFF22222B),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            onTap: () {
                              Navigator.pop(context);
                              _showAppointmentDetails(app, primaryColor);
                            },
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: primaryColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.access_time, color: primaryColor, size: 20),
                            ),
                            title: Text(
                              app['client'] as String? ?? 'Sem Nome',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              '${app['time']} · ${app['service']} (${app['barber']})',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              color: Colors.white30,
                              size: 14,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      setState(() {
                        _selectedDate = dayDate;
                        _viewType = CalendarViewType.day;
                      });
                    },
                    child: const Text(
                      'Ver na Timeline Diária',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppointmentBlock(
    Map<String, dynamic> app,
    Color primaryColor, {
    bool hasConflict = false,
    double? blockHeight,
  }) {
    final isConfirmed = app['status'] == 'Confirmado';
    final statusColor = hasConflict
        ? Colors.redAccent
        : (isConfirmed ? const Color(0xFF00FFB2) : const Color(0xFFFFB200));
    final height = blockHeight ?? 80.0;
    final isTiny = height < 48;
    final isCompact = height < 80;
    final double vertPadding = height < 80 ? 2.0 : 6.0;
    final double horizPadding = height < 80 ? 4.0 : 8.0;

    return GestureDetector(
      onTap: () => _showAppointmentDetails(app, primaryColor),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFF1E1E26).withValues(alpha: 0.85),
                  const Color(0xFF121217).withValues(alpha: 0.75),
                ],
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: hasConflict 
                    ? Colors.redAccent.withValues(alpha: 0.5) 
                    : Colors.white.withValues(alpha: 0.08),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: statusColor.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Imagem de capa do serviço com fade para a esquerda
                if (app['photoUrl'] != null && (app['photoUrl'] as String).isNotEmpty)
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: 0.45,
                        child: ShaderMask(
                          shaderCallback: (rect) {
                            return LinearGradient(
                              begin: Alignment.centerRight,
                              end: Alignment.centerLeft,
                              colors: [
                                Colors.black.withValues(alpha: 0.35),
                                Colors.transparent,
                              ],
                            ).createShader(rect);
                          },
                          blendMode: BlendMode.dstIn,
                          child: (app['photoUrl'] as String).startsWith('assets/')
                              ? Image.asset(app['photoUrl'] as String, fit: BoxFit.cover)
                              : Image.network(
                                  normalizeUrl(app['photoUrl'] as String),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const SizedBox.shrink(),
                                ),
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    // Barra vertical indicadora de status
                    Container(
                      width: 3.5,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(10),
                          bottomLeft: Radius.circular(10),
                        ),
                      ),
                    ),
                    // Conteúdo do bloco
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: horizPadding,
                          vertical: vertPadding,
                        ),
                        child: isTiny
                            ? Text(
                                '${app['client']} · ${app['service']}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              )
                            : ListView(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                padding: EdgeInsets.zero,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          app['client'] as String? ?? '',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: isCompact ? 10 : 12,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: -0.2,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      if (hasConflict)
                                        const Icon(
                                          Icons.warning_amber_rounded,
                                          color: Colors.redAccent,
                                          size: 11,
                                        )
                                      else
                                        Container(
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            color: statusColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.content_cut,
                                        size: isCompact ? 9 : 10,
                                        color: primaryColor.withValues(alpha: 0.85),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          app['service'] as String? ?? '',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: isCompact ? 9 : 10,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (!isCompact) ...[
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.person,
                                          size: isCompact ? 9 : 10,
                                          color: Colors.white54,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            app['barber'] as String? ?? '',
                                            style: TextStyle(
                                              color: Colors.white54,
                                              fontSize: isCompact ? 9 : 10,
                                              fontWeight: FontWeight.w500,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            app['price'] as String? ?? '',
                                            style: TextStyle(
                                              color: primaryColor,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          app['time'] as String? ?? '',
                                          style: const TextStyle(
                                            color: Colors.white38,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactGanttCard(
    Map<String, dynamic> app,
    Color primaryColor,
  ) {
    final isConfirmed = app['status'] == 'Confirmado';
    final statusColor =
        isConfirmed ? const Color(0xFF00FFB2) : const Color(0xFFFFB200);

    return GestureDetector(
      onTap: () => _showAppointmentDetails(app, primaryColor),
      child: Tooltip(
        message: '${app['client']} - ${app['service']}',
        child: Container(
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.2),
            shape: BoxShape.circle,
            border: Border.all(color: statusColor, width: 1.5),
          ),
          child: Center(
            child: Text(
              (app['client'] as String? ?? '?')[0],
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    Color primaryColor,
    String title,
    String subtitle, {
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy, color: primaryColor.withValues(alpha: 0.6), size: 48),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: 20),
              GestureDetector(
                onTap: onAction,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00F0FF), Color(0xFF7B2FFF)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add, color: Colors.black, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        actionLabel,
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAppointmentDetails(Map<String, dynamic> app, Color primaryColor) {
    context.push('/appointments/details', extra: app);
  }
}
