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

  factory CaixaModel.fromJson(Map<String, dynamic> json) {
    return CaixaModel(
      id: json['id'] as String,
      organizationSlug: json['organization_slug'] as String,
      status: json['status'] as String,
      openedBy: json['opened_by'] as String?,
      openedAt: json['opened_at'] != null ? DateTime.parse(json['opened_at'] as String) : null,
      closedAt: json['closed_at'] != null ? DateTime.parse(json['closed_at'] as String) : null,
      initialBalance: double.tryParse(json['initial_balance']?.toString() ?? '0') ?? 0,
      currentBalance: double.tryParse(json['current_balance']?.toString() ?? '0') ?? 0,
    );
  }
}
