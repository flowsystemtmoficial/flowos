import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

const _kGrillDeviceId = 'grill_device_id';

Future<String> getGrillDeviceId() async {
  final prefs = await SharedPreferences.getInstance();
  var id = prefs.getString(_kGrillDeviceId);
  if (id == null || id.isEmpty) {
    id = const Uuid().v4();
    await prefs.setString(_kGrillDeviceId, id);
  }
  return id;
}

final grillDeviceIdProvider = FutureProvider<String>((ref) async {
  return getGrillDeviceId();
});
