import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';

DateTime parseAppointmentDate(String? date, int createdAtMs) {
  if (date != null && date.trim().isNotEmpty) {
    final trimmed = date.trim();
    if (trimmed.length >= 10) {
      final parts = trimmed.substring(0, 10).split('-');
      if (parts.length == 3) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        final day = int.tryParse(parts[2]);
        if (year != null && month != null && day != null) {
          return DateTime(year, month, day);
        }
      }
    }
    try {
      final parsed = DateTime.parse(trimmed);
      return DateTime(parsed.year, parsed.month, parsed.day);
    } catch (_) {}
  }

  if (createdAtMs > 0) {
    final parsed = DateTime.fromMillisecondsSinceEpoch(createdAtMs);
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

String formatAppointmentDate(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

bool barberNamesMatch(String? a, String? b) {
  if (a == null || b == null) return false;
  return a.trim().toLowerCase() == b.trim().toLowerCase();
}

class Appointment {
  final String id;
  final String customerName;
  final String service;
  final String time;
  final String? barber;
  final String? date;
  final int createdAt;

  Appointment({
    required this.id,
    required this.customerName,
    required this.service,
    required this.time,
    this.barber,
    this.date,
    required this.createdAt,
  });

  factory Appointment.fromJson(Map<String, dynamic> json) {
    final createdAt = (json['_creationTime'] as num?)?.toInt() ?? 0;
    return Appointment(
      id: json['_id'],
      customerName: json['customerName'] ?? '',
      service: json['service'] ?? '',
      time: json['time'] ?? '',
      barber: json['barber'],
      date: json['date'],
      createdAt: createdAt,
    );
  }

  DateTime get localDate => parseAppointmentDate(date, createdAt);
}

final appointmentsProvider = FutureProvider<List<Appointment>>((ref) async {
  final client = ref.watch(convexClientProvider);
  final currentUser = ref.watch(currentUserProvider);
  
  // Chama a query no Convex
  final response = await client.query('api:getAppointments', {});
  
  if (response == null) {
    return [];
  }
  
  final List<dynamic> rawList = response as List<dynamic>;
  var list = rawList.map((e) => Appointment.fromJson(e as Map<String, dynamic>)).toList();
  
  if (currentUser?.role == 'barber') {
    final membersResponse = await client.query('api:getMembers', {});
    if (membersResponse != null) {
      final rawMembers = membersResponse as List<dynamic>;
      String? myName;
      for (final m in rawMembers) {
        if (m['email'] == currentUser?.email) {
          myName = m['name'];
          break;
        }
      }
      if (myName != null) {
        list = list.where((a) => a.barber == myName).toList();
      }
    }
  }
  
  return list;
});

Future<void> cancelAppointment(WidgetRef ref, String appointmentId) async {
  final client = ref.read(convexClientProvider);
  await client.mutation('api:cancelAppointment', {'id': appointmentId});
  ref.invalidate(appointmentsProvider);
}
