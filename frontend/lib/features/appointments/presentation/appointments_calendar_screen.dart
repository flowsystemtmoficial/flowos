import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/auth/auth_service.dart';
import '../data/appointment_service.dart';
import '../../members/data/member_service.dart';
import '../../services/data/service_service.dart';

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

class AppointmentsCalendarScreen extends ConsumerStatefulWidget {
  final String initialView;
  const AppointmentsCalendarScreen({super.key, this.initialView = 'day'});

  @override
  ConsumerState<AppointmentsCalendarScreen> createState() =>
      _AppointmentsCalendarScreenState();
}

class _AppointmentsCalendarScreenState
    extends ConsumerState<AppointmentsCalendarScreen> {
  static const int _dayStartHour = 8;
  static const int _dayEndHour = 20;
  static const int _slotMinutes = 30;
  static const double _slotHeight = 76.0;
  static const double _timeColumnWidth = 52.0;

  late DateTime _selectedDate;
  late CalendarViewType _viewType;
  String? _selectedBarberName;
  final ScrollController _dayScrollController = ScrollController();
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
    super.dispose();
  }

  void _scrollToCurrentTime() {
    if (_viewType != CalendarViewType.day) return;
    if (!_isSameDay(_selectedDate, DateTime.now())) return;
    if (!_dayScrollController.hasClients) return;

    final now = DateTime.now();
    final minutesFromStart =
        (now.hour - _dayStartHour) * 60 + now.minute - 60;
    final offset = (minutesFromStart * _pixelsPerMinute)
        .clamp(0.0, _dayGridHeight - 200);
    _dayScrollController.animateTo(
      offset,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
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
      if (!barberNamesMatch(app['barber'] as String?, barber)) return false;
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

    final currentIsValid = _selectedBarberName != null &&
        members.any((m) => barberNamesMatch(m.name, _selectedBarberName));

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

    final currentIsValid = _selectedBarberName != null &&
        barbers.any((b) => barberNamesMatch(b, _selectedBarberName));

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

    if (_isSameDay(date, today)) return 'Hoje, $dayMonth';
    if (_isSameDay(date, today.add(const Duration(days: 1)))) {
      return 'Amanhã, $dayMonth';
    }
    if (_isSameDay(date, today.subtract(const Duration(days: 1)))) {
      return 'Ontem, $dayMonth';
    }

    return '${_getWeekday(date.weekday)}, $dayMonth';
  }

  void _shiftSelectedDay(int days) {
    final normalized = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    setState(() => _selectedDate = normalized.add(Duration(days: days)));
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrentTime());
  }

  Widget _buildCalendarBody(
    Color primaryColor,
    AsyncValue<List<Member>> membersAsync,
    AsyncValue<List<ServiceModel>> servicesAsync,
    AsyncValue<List<Appointment>> appointmentsAsync,
  ) {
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
        'Cadastre barbeiros em Membros para ver a agenda.',
      );
    }

    if (_viewType == CalendarViewType.day) {
      _ensureSelectedBarber(data.barbers);
      final barber = _selectedBarberName ?? data.barbers.first;

      return _buildSingleBarberDayTimeline(primaryColor, data, barber);
    }
    return _buildWeekMonthGrid(primaryColor, data);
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

    if (_viewType == CalendarViewType.day && dayStaff.isNotEmpty) {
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
    final label = _formatDayLabel(_selectedDate);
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
            onPressed: () => _shiftSelectedDay(-1),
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
            onPressed: () => _shiftSelectedDay(1),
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
                selectedMember!,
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
    Member selectedMember,
  ) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: selectedMember.name,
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
        selectedItemBuilder: (context) => staffMembers
            .map(
              (member) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildMemberAvatar(member, primaryColor, radius: 10),
                  const SizedBox(width: 6),
                  Text(_firstName(member.name)),
                ],
              ),
            )
            .toList(),
        items: staffMembers
            .map(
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
            )
            .toList(),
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
                      child: Stack(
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

                            return Positioned(
                              top: top + 2,
                              left: 8,
                              right: 8,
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
    if (_viewType == CalendarViewType.day) {
      return _buildDayAndBarberHeader(primaryColor, staffMembers);
    }

    final String label;
    if (_viewType == CalendarViewType.week) {
      final start = _startOfWeek;
      final end = start.add(const Duration(days: 6));
      label =
          'Semana de ${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')} a ${end.day.toString().padLeft(2, '0')}/${end.month.toString().padLeft(2, '0')}';
    } else {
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
    }

    return Container(
      height: 60,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF09090B).withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1F2937), width: 1.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, color: Colors.white),
            onPressed: () {
              setState(() {
                if (_viewType == CalendarViewType.week) {
                  _selectedDate =
                      _selectedDate.subtract(const Duration(days: 7));
                } else {
                  var newMonth = _selectedDate.month - 1;
                  var newYear = _selectedDate.year;
                  if (newMonth == 0) {
                    newMonth = 12;
                    newYear--;
                  }
                  _selectedDate = DateTime(newYear, newMonth, 1);
                }
              });
            },
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right, color: Colors.white),
            onPressed: () {
              setState(() {
                if (_viewType == CalendarViewType.week) {
                  _selectedDate = _selectedDate.add(const Duration(days: 7));
                } else {
                  var newMonth = _selectedDate.month + 1;
                  var newYear = _selectedDate.year;
                  if (newMonth == 13) {
                    newMonth = 1;
                    newYear++;
                  }
                  _selectedDate = DateTime(newYear, newMonth, 1);
                }
              });
            },
          ),
        ],
      ),
    );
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

  Widget _buildWeekMonthGrid(Color primaryColor, _CalendarData data) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        physics: const AlwaysScrollableScrollPhysics(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildBarbersColumn(primaryColor, data.barbers),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: _buildTimelineAndGrid(primaryColor, data),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarbersColumn(Color primaryColor, List<String> activeBarbers) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 110,
          height: 45,
          decoration: const BoxDecoration(
            color: Color(0x9909090B),
            border: Border(
              bottom: BorderSide(color: Color(0xFF1F2937), width: 1.5),
              right: BorderSide(color: Color(0xFF1F2937), width: 1.5),
            ),
          ),
          alignment: Alignment.center,
          child: const Text(
            'Profissionais',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        ...activeBarbers.map((barber) {
          return Container(
            width: 110,
            height: 100,
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withValues(alpha: 0.4),
              border: Border(
                right: const BorderSide(color: Color(0xFF1F2937), width: 1.5),
                bottom: BorderSide(
                  color: const Color(0xFF1F2937).withValues(alpha: 0.5),
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: primaryColor.withValues(alpha: 0.15),
                  child: Text(
                    barber.isNotEmpty ? barber[0] : '?',
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  barber,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTimelineAndGrid(Color primaryColor, _CalendarData data) {
    final activeBarbers = data.barbers;
    final displayedAppointments = data.appointments;

    final int numColumns;
    final double columnWidth;
    final List<String> headers;

    if (_viewType == CalendarViewType.week) {
      numColumns = 7;
      columnWidth = 120.0;
      final start = _startOfWeek;
      headers = List.generate(7, (index) {
        final d = start.add(Duration(days: index));
        return '${_getWeekday(d.weekday)} ${d.day.toString().padLeft(2, '0')}';
      });
    } else {
      final year = _selectedDate.year;
      final month = _selectedDate.month;
      numColumns = DateUtils.getDaysInMonth(year, month);
      columnWidth = 50.0;
      headers = List.generate(numColumns, (index) => '${index + 1}');
    }

    final totalWidth = numColumns * columnWidth;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(numColumns, (index) {
            return Container(
              width: columnWidth,
              height: 45,
              decoration: BoxDecoration(
                color: const Color(0xFF09090B).withValues(alpha: 0.6),
                border: Border(
                  bottom:
                      const BorderSide(color: Color(0xFF1F2937), width: 1.5),
                  right: BorderSide(
                    color: const Color(0xFF1F2937).withValues(alpha: 0.3),
                  ),
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                headers[index],
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          }),
        ),
        ...activeBarbers.map((barber) {
          final apps = _getAppointmentsForBarberAndPeriod(
            barber,
            displayedAppointments,
          );

          return Container(
            width: totalWidth,
            height: 100,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: const Color(0xFF1F2937).withValues(alpha: 0.5),
                ),
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Row(
                    children: List.generate(numColumns, (index) {
                      return GestureDetector(
                        onTap: () {
                          if (_viewType == CalendarViewType.week) {
                            final start = _startOfWeek;
                            final targetDate = start.add(Duration(days: index));
                            final targetDateStr =
                                targetDate.toIso8601String().split('T').first;
                            _openNewAppointment(
                              barber: barber,
                              date: targetDateStr,
                            );
                          } else {
                            final targetDateStr = DateTime(
                              _selectedDate.year,
                              _selectedDate.month,
                              index + 1,
                            ).toIso8601String().split('T').first;
                            _openNewAppointment(
                              barber: barber,
                              date: targetDateStr,
                            );
                          }
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: columnWidth,
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: const Color(0xFF1F2937)
                                    .withValues(alpha: 0.15),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                ...apps.map((app) {
                  final double left;
                  final double width;
                  final Widget card;

                  if (_viewType == CalendarViewType.week) {
                    final appDate = _getAppointmentDate(app);
                    final start = _startOfWeek;
                    final diffDays = appDate
                        .difference(
                          DateTime(start.year, start.month, start.day),
                        )
                        .inDays;
                    left = diffDays * columnWidth;
                    width = columnWidth;
                    card = _buildAppointmentBlock(app, primaryColor);
                  } else {
                    final appDate = _getAppointmentDate(app);
                    left = (appDate.day - 1) * columnWidth;
                    width = columnWidth;
                    card = _buildCompactGanttCard(app, primaryColor);
                  }

                  return Positioned(
                    left: left + 4,
                    width: width - 8,
                    top: _viewType == CalendarViewType.month ? 25 : 10,
                    height: _viewType == CalendarViewType.month ? 50 : 80,
                    child: card,
                  );
                }),
              ],
            ),
          );
        }),
      ],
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
    final isTiny = height < 46;
    final isCompact = height < 64;
    final double vertPadding = height < 55 ? 2.0 : 6.0;
    final double horizPadding = height < 55 ? 4.0 : 8.0;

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
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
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
    String subtitle,
  ) {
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
          ],
        ),
      ),
    );
  }

  void _showAppointmentDetails(Map<String, dynamic> app, Color primaryColor) {
    final duration = app['durationMinutes'] as int? ?? 30;
    showDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Dialog(
          backgroundColor: const Color(0xFF09090B).withValues(alpha: 0.85),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: Color(0xFF1F2937), width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        app['client'] as String? ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildDetailRow(
                  Icons.content_cut,
                  'Serviço',
                  app['service'] as String? ?? '',
                  primaryColor,
                ),
                const SizedBox(height: 12),
                _buildDetailRow(
                  Icons.person,
                  'Profissional',
                  app['barber'] as String? ?? '',
                  primaryColor,
                ),
                const SizedBox(height: 12),
                _buildDetailRow(
                  Icons.access_time,
                  'Horário',
                  '${app['time']} (${duration}min)',
                  primaryColor,
                ),
                const SizedBox(height: 12),
                _buildDetailRow(
                  Icons.attach_money,
                  'Valor',
                  app['price'] as String? ?? '',
                  primaryColor,
                ),
                const SizedBox(height: 12),
                _buildDetailRow(
                  Icons.info_outline,
                  'Status',
                  app['status'] as String? ?? '',
                  app['status'] == 'Confirmado'
                      ? const Color(0xFF00FFB2)
                      : const Color(0xFFFFB200),
                ),
                const SizedBox(height: 24),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Fechar',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                    if (app['id'] != null) ...[ 
                      TextButton(
                        onPressed: () async {
                          try {
                            await cancelAppointment(ref, app['id'] as String);
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Agendamento cancelado com sucesso.',
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Erro ao cancelar: $e')),
                              );
                            }
                          }
                        },
                        child: const Text(
                          'Cancelar Agendamento',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Confirmar Presença',
                        style: TextStyle(fontWeight: FontWeight.bold),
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

  Widget _buildDetailRow(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
