import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

class Appointment {
  final String id;
  final String customerName;
  final String service;
  final String time;
  final int createdAt;

  Appointment({
    required this.id,
    required this.customerName,
    required this.service,
    required this.time,
    required this.createdAt,
  });

  factory Appointment.fromJson(Map<String, dynamic> json) {
    return Appointment(
      id: json['_id'],
      customerName: json['customerName'] ?? '',
      service: json['service'] ?? '',
      time: json['time'] ?? '',
      createdAt: (json['_creationTime'] as num?)?.toInt() ?? 0,
    );
  }
}

final appointmentsProvider = FutureProvider.autoDispose<List<Appointment>>((ref) async {
  final client = ref.watch(convexClientProvider);
  
  // Chama a query no Convex
  final response = await client.query('api:getAppointments', {});
  
  if (response == null) {
    return [];
  }
  
  final List<dynamic> rawList = response as List<dynamic>;
  return rawList.map((e) => Appointment.fromJson(e as Map<String, dynamic>)).toList();
});
