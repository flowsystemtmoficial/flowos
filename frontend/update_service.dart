import 'dart:io';
void main() {
  var file = File('/home/dass/Desktop/flowOS/frontend/lib/features/services/presentation/new_service_screen.dart');
  var content = file.readAsStringSync();
  print(content.length);
}
