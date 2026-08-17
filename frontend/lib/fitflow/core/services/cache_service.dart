import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';

class CacheService {
  static const String _boxName = 'fightflow_cache';
  
  static Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(_boxName);
  }

  static Future<void> set(String key, dynamic value) async {
    final box = Hive.box(_boxName);
    await box.put(key, jsonEncode(value));
  }

  static dynamic get(String key) {
    final box = Hive.box(_boxName);
    final data = box.get(key);
    if (data == null) return null;
    return jsonDecode(data);
  }

  static Future<void> clear() async {
    final box = Hive.box(_boxName);
    await box.clear();
  }
}
