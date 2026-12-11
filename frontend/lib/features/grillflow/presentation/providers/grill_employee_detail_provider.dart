import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/convex_client.dart';

final grillEmployeeDetailProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, employeeId) async {
  final convex = ref.read(convexClientProvider);
  final result = await convex.query('grill:getEmployeeDetail', {'id': employeeId});
  return Map<String, dynamic>.from(result as Map);
});
