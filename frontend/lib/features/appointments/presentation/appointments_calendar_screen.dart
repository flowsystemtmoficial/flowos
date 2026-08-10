import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/widgets/flow_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/flow_background.dart';

import '../../../../core/config/app_config.dart';
import '../data/appointment_service.dart';
import '../../members/data/member_service.dart';
import '../../services/data/service_service.dart';

enum CalendarViewType { day, week, month }

class AppointmentsCalendarScreen extends ConsumerStatefulWidget {
  final String initialView;
  const AppointmentsCalendarScreen({super.key, this.initialView = 'day'});

  @override
  ConsumerState<AppointmentsCalendarScreen> createState() => _AppointmentsCalendarScreenState();
}

class _AppointmentsCalendarScreenState extends ConsumerState<AppointmentsCalendarScreen> {
  late DateTime _selectedDate;
  late CalendarViewType _viewType;


  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    if (widget.initialView == 'week') {
      _viewType = CalendarViewType.week;
    } else if (widget.initialView == 'month') {
      _viewType = CalendarViewType.month;
    } else {
      _viewType = CalendarViewType.day;
    }
  }

  String _getWeekday(int weekday) {
    switch (weekday) {
      case 1: return "SEG";
      case 2: return "TER";
      case 3: return "QUA";
      case 4: return "QUI";
      case 5: return "SEX";
      case 6: return "SAB";
      case 7: return "DOM";
      default: return "";
    }
  }

  DateTime _getAppointmentDate(Map<String, dynamic> app) {
    if (app['date'] is DateTime) {
      return app['date'] as DateTime;
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(Duration(days: app['dateOffset'] ?? 0));
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.day == date2.day && date1.month == date2.month && date1.year == date2.year;
  }

  DateTime get _startOfWeek {
    return _selectedDate.subtract(Duration(days: _selectedDate.weekday - 1));
  }

  List<Map<String, dynamic>> _getAppointmentsForBarberAndPeriod(String barber, List<Map<String, dynamic>> appointmentsList) {
    return appointmentsList.where((app) {
      if (app['barber'] != barber) return false;
      
      final appDate = _getAppointmentDate(app);
      
      if (_viewType == CalendarViewType.day) {
        return _isSameDay(appDate, _selectedDate);
      } else if (_viewType == CalendarViewType.week) {
        final start = _startOfWeek;
        final end = start.add(const Duration(days: 6));
        final targetDate = DateTime(appDate.year, appDate.month, appDate.day);
        final startCompare = DateTime(start.year, start.month, start.day);
        final endCompare = DateTime(end.year, end.month, end.day);
        
        return (targetDate.isAfter(startCompare) || _isSameDay(targetDate, startCompare)) &&
               (targetDate.isBefore(endCompare) || _isSameDay(targetDate, endCompare));
      } else {
        return appDate.month == _selectedDate.month && appDate.year == _selectedDate.year;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    final membersAsync = ref.watch(membersProvider);
    final servicesAsync = ref.watch(servicesProvider);
    final appointmentsAsync = ref.watch(appointmentsProvider);

    final List<String> activeBarbers = [];
    membersAsync.whenData((members) {
      final barbersList = members
          .where((m) => m.role.toLowerCase() == 'barbeiro' || m.role.toLowerCase() == 'admin' || m.role.toLowerCase() == 'barber_admin')
          .map((m) => m.name)
          .toList();
      if (barbersList.isNotEmpty) {
        activeBarbers.addAll(barbersList);
      }
    });


    final List<Map<String, dynamic>> displayedAppointments = [];
    final Map<String, String> servicePrices = {};
    
    servicesAsync.whenData((services) {
      for (var s in services) {
        final double val = s.priceCents / 100.0;
        servicePrices[s.name] = 'R\$ ${val.toStringAsFixed(2).replaceAll('.', ',')}';
      }
    });

    appointmentsAsync.when(
      data: (appointments) {
        if (appointments.isNotEmpty) {
          displayedAppointments.addAll(appointments.map((a) {
            DateTime appDate;
            try {
              appDate = a.date != null ? DateTime.parse(a.date!) : DateTime.fromMillisecondsSinceEpoch(a.createdAt);
            } catch (_) {
              appDate = DateTime.now();
            }
            final price = servicePrices[a.service] ?? 'R\$ 50,00';
            return {
              'id': a.id,
              'client': a.customerName,
              'service': a.service,
              'barber': a.barber ?? (activeBarbers.isNotEmpty ? activeBarbers.first : 'Desconhecido'),
              'time': a.time,
              'date': appDate,
              'status': 'Confirmado',
              'price': price,
            };
          }));
        }
      },
      loading: () {},
      error: (_, _) {},
    );

    return FlowBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: "Calendário da Equipe",
        icon: Icons.calendar_month,
        automaticallyImplyLeading: true, // Adiciona o botão de voltar no calendário
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildPeriodNavigator(primaryColor),
            const SizedBox(height: 16),
            _buildGanttChart(primaryColor, activeBarbers, displayedAppointments),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildDatePicker(Color primaryColor) {
    return SizedBox(
      height: 85,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 30, // Próximos 30 dias
        itemBuilder: (context, index) {
          final date = DateTime.now().add(Duration(days: index));
          final isSelected = date.day == _selectedDate.day && date.month == _selectedDate.month;
          final weekday = _getWeekday(date.weekday);
          final day = date.day.toString();
          
          return GestureDetector(
            onTap: () => setState(() => _selectedDate = date),
            child: Container(
              width: 65,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: isSelected ? primaryColor.withValues(alpha: 0.15) : const Color(0xFF09090B),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? primaryColor : const Color(0xFF1F2937),
                  width: 1.5,
                ),
                boxShadow: isSelected ? [
                  BoxShadow(
                    color: primaryColor.withValues(alpha: 0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ] : [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    weekday,
                    style: TextStyle(
                      color: isSelected ? primaryColor : Colors.white54,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    day,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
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

  Widget _buildPeriodNavigator(Color primaryColor) {
    if (_viewType == CalendarViewType.day) {
      return _buildDatePicker(primaryColor);
    }
    
    final String label;
    if (_viewType == CalendarViewType.week) {
      final start = _startOfWeek;
      final end = start.add(const Duration(days: 6));
      label = "Semana de ${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')} a ${end.day.toString().padLeft(2, '0')}/${end.month.toString().padLeft(2, '0')}";
    } else {
      final months = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"];
      label = "${months[_selectedDate.month - 1]} de ${_selectedDate.year}";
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
                  _selectedDate = _selectedDate.subtract(const Duration(days: 7));
                } else {
                  int newMonth = _selectedDate.month - 1;
                  int newYear = _selectedDate.year;
                  if (newMonth == 0) {
                    newMonth = 12;
                    newYear--;
                  }
                  _selectedDate = DateTime(newYear, newMonth, 1);
                }
              });
            },
          ),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right, color: Colors.white),
            onPressed: () {
              setState(() {
                if (_viewType == CalendarViewType.week) {
                  _selectedDate = _selectedDate.add(const Duration(days: 7));
                } else {
                  int newMonth = _selectedDate.month + 1;
                  int newYear = _selectedDate.year;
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

  Widget _buildGanttChart(Color primaryColor, List<String> activeBarbers, List<Map<String, dynamic>> displayedAppointments) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16.0),
        child: SingleChildScrollView(
          scrollDirection: Axis.vertical,
          physics: const AlwaysScrollableScrollPhysics(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBarbersColumn(primaryColor, activeBarbers),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: _buildTimelineAndGrid(primaryColor, activeBarbers, displayedAppointments),
                ),
              ),
            ],
          ),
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
          decoration: BoxDecoration(
            color: const Color(0xFF09090B).withValues(alpha: 0.6),
            border: Border(
              bottom: const BorderSide(color: Color(0xFF1F2937), width: 1.5),
              right: const BorderSide(color: Color(0xFF1F2937), width: 1.5),
            ),
          ),
          alignment: Alignment.center,
          child: const Text(
            "Profissionais",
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
                bottom: BorderSide(color: const Color(0xFF1F2937).withValues(alpha: 0.5), width: 1),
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
                    style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 16),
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

  Widget _buildTimelineAndGrid(Color primaryColor, List<String> activeBarbers, List<Map<String, dynamic>> displayedAppointments) {
    final int numColumns;
    final double columnWidth;
    final List<String> headers;
    
    if (_viewType == CalendarViewType.day) {
      numColumns = 13; // 8:00 às 20:00
      columnWidth = 100.0;
      headers = List.generate(13, (index) => "${(index + 8).toString().padLeft(2, '0')}:00");
    } else if (_viewType == CalendarViewType.week) {
      numColumns = 7;
      columnWidth = 120.0;
      final start = _startOfWeek;
      headers = List.generate(7, (index) {
        final d = start.add(Duration(days: index));
        return "${_getWeekday(d.weekday)} ${d.day.toString().padLeft(2, '0')}";
      });
    } else {
      final year = _selectedDate.year;
      final month = _selectedDate.month;
      numColumns = DateUtils.getDaysInMonth(year, month);
      columnWidth = 50.0;
      headers = List.generate(numColumns, (index) => "${index + 1}");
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
                  bottom: const BorderSide(color: Color(0xFF1F2937), width: 1.5),
                  right: BorderSide(color: const Color(0xFF1F2937).withValues(alpha: 0.3), width: 1),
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
          final apps = _getAppointmentsForBarberAndPeriod(barber, displayedAppointments);
          
          return Container(
            width: totalWidth,
            height: 100,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: const Color(0xFF1F2937).withValues(alpha: 0.5), width: 1),
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Row(
                    children: List.generate(numColumns, (index) {
                      return GestureDetector(
                        onTap: () {
                          final dateStr = _selectedDate.toIso8601String().split('T')[0];
                          if (_viewType == CalendarViewType.day) {
                            final timeStr = headers[index];
                            context.push(
                              '/dashboard/new?barber=$barber&time=$timeStr&date=$dateStr',
                            );
                          } else if (_viewType == CalendarViewType.week) {
                            final start = _startOfWeek;
                            final targetDate = start.add(Duration(days: index));
                            final targetDateStr = targetDate.toIso8601String().split('T')[0];
                            context.push(
                              '/dashboard/new?barber=$barber&date=$targetDateStr',
                            );
                          } else {
                            final targetDateStr = DateTime(_selectedDate.year, _selectedDate.month, index + 1).toIso8601String().split('T')[0];
                            context.push(
                              '/dashboard/new?barber=$barber&date=$targetDateStr',
                            );
                          }
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: columnWidth,
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: const Color(0xFF1F2937).withValues(alpha: 0.15),
                                width: 1,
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
                  
                  if (_viewType == CalendarViewType.day) {
                    final parts = app['time'].split(':');
                    final hour = int.tryParse(parts[0]) ?? 8;
                    left = (hour - 8) * columnWidth;
                    width = columnWidth;
                    card = _buildGanttCard(app, primaryColor);
                  } else if (_viewType == CalendarViewType.week) {
                    final appDate = _getAppointmentDate(app);
                    final start = _startOfWeek;
                    final diffDays = appDate.difference(DateTime(start.year, start.month, start.day)).inDays;
                    left = diffDays * columnWidth;
                    width = columnWidth;
                    card = _buildGanttCard(app, primaryColor);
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

  Widget _buildGanttCard(Map<String, dynamic> app, Color primaryColor) {
    final isConfirmed = app['status'] == 'Confirmado';
    final statusColor = isConfirmed ? const Color(0xFF00FFB2) : const Color(0xFFFFB200);
    
    return GestureDetector(
      onTap: () => _showAppointmentDetails(app, primaryColor),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF09090B).withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: statusColor.withValues(alpha: 0.4),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: statusColor.withValues(alpha: 0.08),
              blurRadius: 6,
              spreadRadius: 1,
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    app['client']!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              app['service']!,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              app['price']!,
              style: TextStyle(
                color: primaryColor,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactGanttCard(Map<String, dynamic> app, Color primaryColor) {
    final isConfirmed = app['status'] == 'Confirmado';
    final statusColor = isConfirmed ? const Color(0xFF00FFB2) : const Color(0xFFFFB200);
    
    return GestureDetector(
      onTap: () => _showAppointmentDetails(app, primaryColor),
      child: Tooltip(
        message: "${app['client']} - ${app['service']}",
        child: Container(
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.2),
            shape: BoxShape.circle,
            border: Border.all(
              color: statusColor,
              width: 1.5,
            ),
          ),
          child: Center(
            child: Text(
              app['client']![0],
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

  void _showAppointmentDetails(Map<String, dynamic> app, Color primaryColor) {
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
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      app['client']!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildDetailRow(Icons.content_cut, "Serviço", app['service']!, primaryColor),
                const SizedBox(height: 12),
                _buildDetailRow(Icons.person, "Profissional", app['barber']!, primaryColor),
                const SizedBox(height: 12),
                _buildDetailRow(Icons.access_time, "Horário", app['time']!, primaryColor),
                const SizedBox(height: 12),
                _buildDetailRow(Icons.attach_money, "Valor", app['price']!, primaryColor),
                const SizedBox(height: 12),
                _buildDetailRow(
                  Icons.info_outline, 
                  "Status", 
                  app['status']!, 
                  app['status'] == 'Confirmado' ? const Color(0xFF00FFB2) : const Color(0xFFFFB200)
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text("Fechar", style: TextStyle(color: Colors.white70)),
                    ),
                    const SizedBox(width: 12),
                    if (app['id'] != null) ...[
                      TextButton(
                        onPressed: () async {
                          try {
                            await cancelAppointment(ref, app['id']);
                            if (context.mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Agendamento cancelado com sucesso.')),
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
                        child: const Text("Cancelar Agendamento", style: TextStyle(color: Colors.redAccent)),
                      ),
                      const SizedBox(width: 12),
                    ],
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: const Text("Confirmar Presença", style: TextStyle(fontWeight: FontWeight.bold)),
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

  Widget _buildDetailRow(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11)),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
          ],
        ),
      ],
    );
  }
}
