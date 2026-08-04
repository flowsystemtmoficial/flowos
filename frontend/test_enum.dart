enum Strategy {
  password,
  emailCode,
  phoneCode;
}
void main() {
  print(Strategy.emailCode.toString());
  print(Strategy.emailCode.name);
}
