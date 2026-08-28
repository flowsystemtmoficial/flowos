class User {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final String? subdomain;

  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    this.subdomain,
  });

  bool get isAdmin => role == 'admin' || role == 'instructor';

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['_id'] as String? ?? json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: json['role'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String?,
      subdomain: json['subdomain'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'name': name,
      'email': email,
      'role': role,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (subdomain != null) 'subdomain': subdomain,
    };
  }
}
