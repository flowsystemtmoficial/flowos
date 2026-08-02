import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';

class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  late DateTime _selectedDate;
  final List<int> _workingHours = List.generate(13, (index) => index + 8); // 8:00 às 20:00

  final List<Map<String, dynamic>> _mockAppointments = [
    {
      'client': 'João Silva',
      'service': 'Corte e Barba',
      'barber': 'Pedro',
      'time': '14:00',
      'dateOffset': 0, // 0 = hoje
      'status': 'Confirmado',
      'price': 'R\$ 65,00',
    },
    {
      'client': 'Marcos Oliveira',
      'service': 'Só Corte',
      'barber': 'Lucas',
      'time': '10:00',
      'dateOffset': 0,
      'status': 'Pendente',
      'price': 'R\$ 40,00',
    },
    {
      'client': 'Fernando Costa',
      'service': 'Pigmentação',
      'barber': 'Pedro',
      'time': '11:00',
      'dateOffset': 1, // 1 = amanhã
      'status': 'Confirmado',
      'price': 'R\$ 80,00',
    },
    {
      'client': 'Ricardo Alves',
      'service': 'Corte Infantil',
      'barber': 'Lucas',
      'time': '16:00',
      'dateOffset': 0,
      'status': 'Confirmado',
      'price': 'R\$ 35,00',
    },
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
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

  Map<String, dynamic>? _getAppointmentForTime(String time) {
    final now = DateTime.now();
    // Verifica se a _selectedDate tem o mesmo dia de hoje + offset
    try {
      return _mockAppointments.firstWhere((app) {
        final appDate = now.add(Duration(days: app['dateOffset']));
        return app['time'] == time && 
               appDate.day == _selectedDate.day && 
               appDate.month == _selectedDate.month;
      });
    } catch (e) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final appConfig = ref.watch(appConfigProvider);
    final primaryColor = appConfig.primaryColor;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const FlowAppBarTitle(title: 'Agenda do Dia', icon: Icons.calendar_today, gradientColors: [Colors.purpleAccent, Colors.deepPurple]),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none, color: Colors.white),
            onPressed: () {
              context.push('/notifications');
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 8),
            _buildDatePicker(primaryColor),
            const SizedBox(height: 16),
            _buildTimeline(primaryColor),
          ],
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
                color: isSelected ? primaryColor.withOpacity(0.15) : const Color(0xFF09090B),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? primaryColor : const Color(0xFF1F2937),
                  width: 1.5,
                ),
                boxShadow: isSelected ? [
                  BoxShadow(
                    color: primaryColor.withOpacity(0.2),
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

  Widget _buildTimeline(Color primaryColor) {
    return Expanded(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _workingHours.length,
        itemBuilder: (context, index) {
          final hour = _workingHours[index];
          final timeString = "${hour.toString().padLeft(2, '0')}:00";
          final appointment = _getAppointmentForTime(timeString);
          
          final isToday = _selectedDate.day == DateTime.now().day && _selectedDate.month == DateTime.now().month;
          final isPast = isToday && hour < DateTime.now().hour;
          
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Coluna de Hora
                SizedBox(
                  width: 55,
                  child: Column(
                    children: [
                      Text(
                        timeString,
                        style: TextStyle(
                          color: isPast ? Colors.white38 : (appointment != null ? Colors.white : Colors.white70),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Container(
                          width: 2,
                          color: const Color(0xFF1F2937).withOpacity(0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                // Ponto de Conexão
                Column(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.only(top: 2, left: 4, right: 16),
                      decoration: BoxDecoration(
                        color: appointment != null 
                            ? primaryColor 
                            : const Color(0xFF1F2937),
                        shape: BoxShape.circle,
                        boxShadow: appointment != null ? [
                          BoxShadow(
                            color: primaryColor.withOpacity(0.5),
                            blurRadius: 8,
                          )
                        ] : [],
                      ),
                    ),
                  ],
                ),
                // Card de Agendamento ou Slot Vazio
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24.0),
                    child: appointment != null
                        ? _buildAppointmentCard(appointment, primaryColor, isPast)
                        : _buildEmptySlot(primaryColor),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptySlot(Color primaryColor) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF1F2937).withOpacity(0.4),
          width: 1.5,
        ),
      ),
      alignment: Alignment.centerLeft,
      child: const Text(
        "Disponível",
        style: TextStyle(
          color: Colors.white38,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildAppointmentCard(Map<String, dynamic> appointment, Color primaryColor, bool isPast) {
    final isConfirmed = appointment['status'] == 'Confirmado';
    final statusColor = isConfirmed ? const Color(0xFF00FFB2) : const Color(0xFFFFB200);
    final opacity = isPast ? 0.4 : 1.0;

    return Opacity(
      opacity: opacity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF09090B).withOpacity(0.6),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF1F2937),
                width: 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      appointment['client']!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: statusColor.withOpacity(0.3)),
                      ),
                      child: Text(
                        appointment['status']!,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  "${appointment['service']} • ${appointment['price']}",
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 10,
                      backgroundColor: primaryColor.withOpacity(0.2),
                      child: Icon(Icons.content_cut, color: primaryColor, size: 10),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      appointment['barber']!,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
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
}
