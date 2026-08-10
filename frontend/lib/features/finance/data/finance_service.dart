import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';

class TransactionModel {
  final String id;
  final String title;
  final String type; // 'income' ou 'expense'
  final int amountCents;
  final int date;
  final String? memberId;
  final String? category;
  final String? referenceMonth;
  final int? paymentDate;
  final String? observations;
  final int createdAt;

  TransactionModel({
    required this.id,
    required this.title,
    required this.type,
    required this.amountCents,
    required this.date,
    this.memberId,
    this.category,
    this.referenceMonth,
    this.paymentDate,
    this.observations,
    required this.createdAt,
  });

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    return TransactionModel(
      id: json['_id'],
      title: json['title'] ?? '',
      type: json['type'] ?? 'income',
      amountCents: (json['amountCents'] as num?)?.toInt() ?? 0,
      date: (json['date'] as num?)?.toInt() ?? 0,
      memberId: json['memberId'],
      category: json['category'],
      referenceMonth: json['referenceMonth'],
      paymentDate: (json['paymentDate'] as num?)?.toInt(),
      observations: json['observations'],
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }

  double get amount => amountCents / 100.0;
  
  String get formattedAmount {
    return 'R\$ ${amount.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  bool get isIncome => type == 'income';
}

class FinanceSummary {
  final double totalIncome;
  final double totalExpense;
  final double? previousWeekBalance; // Apenas aplicável no modo Semanal
  final List<TransactionModel> transactions;
  final List<MapEntry<String, double>> topExpenses; // Principais despesas

  FinanceSummary({
    required this.totalIncome,
    required this.totalExpense,
    this.previousWeekBalance,
    required this.transactions,
    required this.topExpenses,
  });

  double get balance => totalIncome - totalExpense;

  String get formattedBalance => 'R\$ ${balance.toStringAsFixed(2).replaceAll('.', ',')}';
  String get formattedIncome => 'R\$ ${totalIncome.toStringAsFixed(2).replaceAll('.', ',')}';
  String get formattedExpense => 'R\$ ${totalExpense.toStringAsFixed(2).replaceAll('.', ',')}';
  String? get formattedPreviousWeekBalance => previousWeekBalance != null ? 'R\$ ${previousWeekBalance!.toStringAsFixed(2).replaceAll('.', ',')}' : null;
}

// Controls the selected period on the Finance Dashboard
// 'daily', 'weekly', 'monthly'
final financePeriodProvider = StateProvider<String>((ref) => 'monthly');

final transactionsProvider = FutureProvider.autoDispose<List<TransactionModel>>((ref) async {
  ref.keepAlive();
  final client = ref.watch(convexClientProvider);
  final currentUser = ref.watch(currentUserProvider);
  
  final response = await client.query('api:getTransactions', {});
  
  if (response == null) {
    return [];
  }
  
  final List<dynamic> rawList = response as List<dynamic>;
  var list = rawList.map((e) => TransactionModel.fromJson(e as Map<String, dynamic>)).toList();
  
  if (currentUser?.role == 'barber') {
    final membersResponse = await client.query('api:getMembers', {});
    if (membersResponse != null) {
      final rawMembers = membersResponse as List<dynamic>;
      String? myId;
      for (final m in rawMembers) {
        if (m['email'] == currentUser?.email) {
          myId = m['_id'];
          break;
        }
      }
      if (myId != null) {
        list = list.where((t) => t.memberId == myId).toList();
      }
    }
  }
  
  return list;
});

final financeSummaryProvider = FutureProvider.autoDispose<FinanceSummary>((ref) async {
  ref.keepAlive();
  final transactions = await ref.watch(transactionsProvider.future);
  final period = ref.watch(financePeriodProvider);
  
  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);
  final startOfWeek = startOfDay.subtract(Duration(days: now.weekday - 1));
  final startOfMonth = DateTime(now.year, now.month, 1);
  final startOfPreviousWeek = startOfWeek.subtract(const Duration(days: 7));
  
  List<TransactionModel> filteredTransactions = [];
  double income = 0;
  double expense = 0;
  
  double prevWeekIncome = 0;
  double prevWeekExpense = 0;
  
  // Calculate current period transactions
  for (var t in transactions) {
    final tDate = DateTime.fromMillisecondsSinceEpoch(t.date);
    
    bool include = false;
    if (period == 'daily' && tDate.isAfter(startOfDay)) {
      include = true;
    } else if (period == 'weekly' && tDate.isAfter(startOfWeek)) {
      include = true;
    } else if (period == 'monthly' && tDate.isAfter(startOfMonth)) {
      include = true;
    }
    
    if (include) {
      filteredTransactions.add(t);
      if (t.isIncome) {
        income += t.amount;
      } else {
        expense += t.amount;
      }
    }
    
    // If weekly, calculate previous week stats
    if (period == 'weekly') {
      if (tDate.isAfter(startOfPreviousWeek) && tDate.isBefore(startOfWeek)) {
        if (t.isIncome) {
          prevWeekIncome += t.amount;
        } else {
          prevWeekExpense += t.amount;
        }
      }
    }
  }
  
  filteredTransactions.sort((a, b) => b.date.compareTo(a.date));
  
  // Top Expenses calculation
  Map<String, double> expensesByCategory = {};
  for (var t in filteredTransactions.where((t) => !t.isIncome)) {
    final cat = t.category ?? t.title;
    expensesByCategory[cat] = (expensesByCategory[cat] ?? 0) + t.amount;
  }
  
  var topExpensesEntries = expensesByCategory.entries.toList();
  topExpensesEntries.sort((a, b) => b.value.compareTo(a.value));
  
  return FinanceSummary(
    totalIncome: income,
    totalExpense: expense,
    previousWeekBalance: period == 'weekly' ? (prevWeekIncome - prevWeekExpense) : null,
    transactions: filteredTransactions,
    topExpenses: topExpensesEntries.take(5).toList(),
  );
});
