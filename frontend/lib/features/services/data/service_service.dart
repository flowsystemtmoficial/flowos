import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';

class ServiceModel {
  final String id;
  final String name;
  final String? description;
  final int priceCents;
  final int? durationMinutes;
  final bool active;
  final String? categoryId;
  final List<String>? assignedBarbers;
  final String? photoUrl;
  final int createdAt;

  ServiceModel({
    required this.id,
    required this.name,
    this.description,
    required this.priceCents,
    this.durationMinutes,
    required this.active,
    this.categoryId,
    this.assignedBarbers,
    this.photoUrl,
    required this.createdAt,
  });

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    return ServiceModel(
      id: json['_id'],
      name: json['name'] ?? '',
      description: json['description'],
      priceCents: (json['priceCents'] as num?)?.toInt() ?? 0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt(),
      active: json['active'] ?? true,
      categoryId: json['categoryId'],
      assignedBarbers: (json['assignedBarbers'] as List<dynamic>?)?.map((e) => e.toString()).toList(),
      photoUrl: json['photoUrl'],
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }

  String get formattedPrice {
    final double value = priceCents / 100.0;
    return 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';
  }
}

final servicesProvider = FutureProvider.autoDispose<List<ServiceModel>>((ref) async {
  final client = ref.watch(convexClientProvider);
  
  final response = await client.query('api:getServices', {});
  
  if (response == null) {
    return [];
  }
  
  final List<dynamic> rawList = response as List<dynamic>;
  return rawList.map((e) => ServiceModel.fromJson(e as Map<String, dynamic>)).toList();
});

class CategoryModel {
  final String id;
  final String name;

  CategoryModel({required this.id, required this.name});

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['_id'],
      name: json['name'] ?? '',
    );
  }
}

final categoriesProvider = FutureProvider.autoDispose<List<CategoryModel>>((ref) async {
  final client = ref.watch(convexClientProvider);
  final response = await client.query('api:getCategories', {});
  
  if (response == null) {
    return [];
  }
  
  final List<dynamic> rawList = response as List<dynamic>;
  return rawList.map((e) => CategoryModel.fromJson(e as Map<String, dynamic>)).toList();
});
