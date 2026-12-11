import 'dart:convert';

class SubscriptionInfo {
  const SubscriptionInfo({
    required this.subscriptionId,
    required this.planName,
    required this.status,
    required this.expiresAt,
    required this.maxConnections,
    required this.activeConnections,
  });

  final String subscriptionId;
  final String planName;
  final String status;
  final String expiresAt;
  final int maxConnections;
  final int activeConnections;

  Map<String, dynamic> toJson() => {
        'subscriptionId': subscriptionId,
        'planName': planName,
        'status': status,
        'expiresAt': expiresAt,
        'maxConnections': maxConnections,
        'activeConnections': activeConnections,
      };

  factory SubscriptionInfo.fromJson(Map<String, dynamic> json) {
    return SubscriptionInfo(
      subscriptionId: json['subscriptionId'] as String? ?? 'DEMO-0001',
      planName: json['planName'] as String? ?? 'Plano Demonstração',
      status: json['status'] as String? ?? 'Ativa (Demo)',
      expiresAt: json['expiresAt'] as String? ?? '31/12/2026',
      maxConnections: (json['maxConnections'] as num?)?.toInt() ?? 2,
      activeConnections: (json['activeConnections'] as num?)?.toInt() ?? 1,
    );
  }
}

class UserSession {
  const UserSession({
    required this.userId,
    required this.displayName,
    required this.username,
    required this.sessionToken,
    required this.isDemo,
    required this.subscription,
  });

  final String userId;
  final String displayName;
  final String username;
  final String sessionToken;
  final bool isDemo;
  final SubscriptionInfo subscription;

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'displayName': displayName,
        'username': username,
        'sessionToken': sessionToken,
        'isDemo': isDemo,
        'subscription': subscription.toJson(),
      };

  String toJsonString() => jsonEncode(toJson());

  factory UserSession.fromJson(Map<String, dynamic> json) {
    return UserSession(
      userId: json['userId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'Usuário ConectaPlay',
      username: json['username'] as String? ?? '',
      sessionToken: json['sessionToken'] as String? ?? '',
      isDemo: json['isDemo'] as bool? ?? true,
      subscription: SubscriptionInfo.fromJson(
        (json['subscription'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      ),
    );
  }

  static UserSession? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final session = UserSession.fromJson(decoded);
      if (session.userId.isEmpty || session.sessionToken.isEmpty) return null;
      return session;
    } catch (_) {
      return null;
    }
  }
}
