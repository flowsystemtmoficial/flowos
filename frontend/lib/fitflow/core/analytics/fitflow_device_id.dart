import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

const _kFitflowDeviceId = 'fitflow_device_id';

Future<String> getFitflowDeviceId() async {
  final prefs = await SharedPreferences.getInstance();
  var id = prefs.getString(_kFitflowDeviceId);
  if (id == null || id.isEmpty) {
    id = const Uuid().v4();
    await prefs.setString(_kFitflowDeviceId, id);
  }
  return id;
}
