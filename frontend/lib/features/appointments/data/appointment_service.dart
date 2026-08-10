import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';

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
    return Appointment(
      id: json['_id'],
      customerName: json['customerName'] ?? '',
      service: json['service'] ?? '',
      time: json['time'] ?? '',
      barber: json['barber'],
      date: json['date'],
      createdAt: (json['_creationTime'] as num?)?.toInt() ?? 0,
    );
  }
}

final appointmentsProvider = FutureProvider.autoDispose<List<Appointment>>((ref) async {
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
