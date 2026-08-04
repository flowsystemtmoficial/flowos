import 'package:clerk_auth/clerk_auth.dart';

void main() async {
  try {
    final clerk = await ClerkAuth.init(
      publishableKey: 'pk_test_Y2xldmVyLWFudGVsb3BlLTIzLmNsZXJrLmFjY291bnRzLmRldiQ',
    );
    await clerk.attemptSignUp(
      strategy: Strategy.password,
      username: 'gabriel',
      emailAddress: 'gabrielsantousoficial2@gmail.com',
      password: 'Gabriel.2003@',
    );
    print('First step done');
    await clerk.attemptSignUp(strategy: Strategy.emailCode);
    print('Second step done');
  } catch (e) {
    print('ERROR: $e');
  }
}
