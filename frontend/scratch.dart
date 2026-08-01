import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final url = Uri.parse('https://correct-jay-75.clerk.accounts.dev/v1/client/sign_ups?_clerk_js_version=4.70.0');
  final response = await http.post(
    url,
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
      'Authorization': 'Bearer pk_test_Y29ycmVjdC1qYXktNzUuY2xlcmsuYWNjb3VudHMuZGV2JA',
    },
    body: {
      'email_address': 'tester7777777@gmail.com',
      'password': 'S3cr3tPasswordXqZ99!!',
    },
  );
  
  print('Status: ${response.statusCode}');
  print('Body: ${response.body}');
  print('RAW COOKIE: ${response.headers['set-cookie']}');
}
