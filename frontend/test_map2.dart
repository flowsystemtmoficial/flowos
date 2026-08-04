void main() {
  final Map<String, Object?> bodyParams = {'strategy': 'email_code'};
  if (bodyParams case Map<String, dynamic> p) {
    print("MATCHED Map<String, dynamic>");
  } else {
    print("DID NOT MATCH");
  }
}
