import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/convex_client.dart';
import 'grill_pdv_provider.dart';

class Transaction {
  final String id;
  final String type;
  final double amount;
  final String description;
  final String? category;
  final DateTime date;

  Transaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.description,
    this.category,
    required this.date,
  });

  factory Transaction.fromMap(Map<String, dynamic> map) {
    return Transaction(
      id: map['_id'] as String? ?? '',
      type: map['type'] as String? ?? 'income',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      description: map['description'] as String? ?? '',
      category: map['category'] as String?,
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] as int? ?? 0),
    );
  }
}

class FinanceData {
  final double balance;
  final double totalRevenue;
  final double totalExpenses;
  final List<Transaction> recentTransactions;
  final List<double> incomeChart;
  final List<double> expenseChart;

  FinanceData({
    required this.balance,
    required this.totalRevenue,
    required this.totalExpenses,
    required this.recentTransactions,
    required this.incomeChart,
    required this.expenseChart,
  });

  factory FinanceData.fromMap(Map<String, dynamic> map) {
    final recentRaw = map['recentTransactions'] as List<dynamic>? ?? [];
    final chartRaw = map['chart'] as Map<String, dynamic>? ?? {};
    final incomeRaw = chartRaw['income'] as List<dynamic>? ?? [];
    final expensesRaw = chartRaw['expenses'] as List<dynamic>? ?? [];

    return FinanceData(
      balance: (map['balance'] as num?)?.toDouble() ?? 0.0,
      totalRevenue: (map['totalRevenue'] as num?)?.toDouble() ?? 0.0,
      totalExpenses: (map['totalExpenses'] as num?)?.toDouble() ?? 0.0,
      recentTransactions: recentRaw.map((e) => Transaction.fromMap(e as Map<String, dynamic>)).toList(),
      incomeChart: incomeRaw.map((e) => (e as num).toDouble()).toList(),
      expenseChart: expensesRaw.map((e) => (e as num).toDouble()).toList(),
    );
  }

  factory FinanceData.empty() {
    return FinanceData(
      balance: 0,
      totalRevenue: 0,
      totalExpenses: 0,
      recentTransactions: [],
      incomeChart: List.filled(7, 0.0),
      expenseChart: List.filled(7, 0.0),
    );
  }
}

class GrillFinanceNotifier extends AsyncNotifier<FinanceData> {
  @override
  Future<FinanceData> build() async {
    return await _fetchFromVps();
  }

  Future<FinanceData> _fetchFromVps() async {
    try {
      final orgSlug = await ref.read(grillOrgSlugProvider.future);
      if (orgSlug == null) return FinanceData.empty();

      final convex = ref.read(convexClientProvider);
      final result = await convex.query('grill:getFinanceData', <String, dynamic>{});
      
      if (result == null) return FinanceData.empty();
      
      return FinanceData.fromMap(result as Map<String, dynamic>);
    } catch (e) {
      return FinanceData.empty();
    }
  }

  Future<void> reload() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _fetchFromVps());
  }

  Future<void> addTransaction({
    required String type,
    required double amount,
    required String description,
    String? category,
  }) async {
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('grill:addTransaction', {
        'type': type,
        'amount': amount,
        'description': description,
        'category': category,
      });
      await reload();
    } catch (e) {
      rethrow;
    }
  }
}

final grillFinanceProvider = AsyncNotifierProvider<GrillFinanceNotifier, FinanceData>(() {
  return GrillFinanceNotifier();
});
