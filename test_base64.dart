import 'dart:convert';
void main() {
  final key = "pk_test_Y2xldmVyLWFudGVsb3BlLTIzLmNsZXJrLmFjY291bnRzLmRldiQ";
  try {
    final b64 = key.replaceFirst('pk_test_', '').replaceFirst('pk_live_', '');
    print("b64: $b64");
    final decoded = utf8.decode(base64.decode(b64));
    print("decoded: $decoded");
    print("result: ${decoded.split('\$').first}");
  } catch (e) {
    print("error: $e");
  }
}
