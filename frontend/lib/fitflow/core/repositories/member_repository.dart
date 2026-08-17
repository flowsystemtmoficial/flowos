import '../network/convex_client.dart';
import 'package:intl/intl.dart';

class MemberRepository {
  final ConvexClient client;

  MemberRepository({required this.client});

  Future<Map<String, dynamic>> getMe({required String token}) async {
    final data = await client.query('members:getMe', {
      'token': token,
    });
    return data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getDashboardStats({
    required String token,
  }) async {
    final now = DateTime.now();
    final referenceMonth = DateFormat('yyyy-MM').format(now);

    final stats = await client.query('members:getDashboardStats', {
      'token': token,
      'referenceMonth': referenceMonth,
    });

    return stats as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getFinancialReport({
    required String token,
    required String referenceMonth,
    int historyMonths = 6,
  }) async {
    final data = await client.query('payments:getFinancialReport', {
      'token': token,
      'referenceMonth': referenceMonth,
      'historyMonths': historyMonths,
    });
    return data as Map<String, dynamic>;
  }

  // Future<List<User>> getMembers() async { ... }
  // Future<User> getMemberDetail(String id) async { ... }
}
