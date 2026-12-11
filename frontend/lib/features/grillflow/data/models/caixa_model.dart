import '../../core/grill_date_utils.dart';

class CaixaModel {
  final String id;
  final String organizationSlug;
  final String status;
  final String? openedBy;
  final DateTime? openedAt;
  final DateTime? closedAt;
  final double initialBalance;
  final double currentBalance;

  CaixaModel({
    required this.id,
    required this.organizationSlug,
    required this.status,
    this.openedBy,
    this.openedAt,
    this.closedAt,
    this.initialBalance = 0,
    this.currentBalance = 0,
  });

  double get vendasTurno => currentBalance - initialBalance;

  factory CaixaModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'] ?? json['_id'];
    return CaixaModel(
      id: id?.toString() ?? '',
      organizationSlug: (json['organization_slug'] ?? json['organizationSlug'] ?? '') as String,
      status: (json['status'] as String?) ?? 'fechado',
      openedBy: (json['opened_by'] ?? json['openedBy'])?.toString(),
      openedAt: parseGrillServerDate(json['opened_at'] ?? json['openedAt']),
      closedAt: parseGrillServerDate(json['closed_at'] ?? json['closedAt']),
      initialBalance: double.tryParse((json['initial_balance'] ?? json['initialBalance'])?.toString() ?? '0') ?? 0,
      currentBalance: double.tryParse((json['current_balance'] ?? json['currentBalance'])?.toString() ?? '0') ?? 0,
    );
  }
}
