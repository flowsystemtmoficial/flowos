import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

class Member {
  final String id;
  final String name;
  final String? email;
  final String? phone;
  final String role;
  final int createdAt;

  Member({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    required this.role,
    required this.createdAt,
  });

  factory Member.fromJson(Map<String, dynamic> json) {
    return Member(
      id: json['_id'],
      name: json['name'] ?? '',
      email: json['email'],
      phone: json['phone'],
      role: json['role'] ?? 'client',
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

final membersProvider = FutureProvider.autoDispose<List<Member>>((ref) async {
  final client = ref.watch(convexClientProvider);
  
  final response = await client.query('api:getMembers', {});
  
  if (response == null) {
    return [];
  }
  
  final List<dynamic> rawList = response as List<dynamic>;
  return rawList.map((e) => Member.fromJson(e as Map<String, dynamic>)).toList();
});
