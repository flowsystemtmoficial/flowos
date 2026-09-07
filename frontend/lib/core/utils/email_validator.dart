/// Validação de formato de e-mail (não verificação 2FA / OTP).
final RegExp _emailPattern = RegExp(
  r'^[\w\-.+]+@([\w\-]+\.)+[\w\-]{2,}$',
);

bool isValidEmail(String value) {
  final email = value.trim();
  if (email.isEmpty || email.length > 254) return false;
  return _emailPattern.hasMatch(email);
}

/// Validador para [TextFormField]. Se [required] for false, vazio é aceito.
String? validateEmail(
  String? value, {
  bool required = true,
  String emptyMessage = 'Informe o e-mail',
  String invalidMessage = 'E-mail inválido',
}) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) {
    return required ? emptyMessage : null;
  }
  if (!isValidEmail(email)) return invalidMessage;
  return null;
}

/// Login que aceita username OU e-mail: só valida formato se houver `@`.
String? validateLoginIdentifier(
  String? value, {
  String emptyMessage = 'Informe usuário ou e-mail',
  String invalidEmailMessage = 'E-mail inválido',
}) {
  final raw = value?.trim() ?? '';
  if (raw.isEmpty) return emptyMessage;
  if (raw.contains('@') && !isValidEmail(raw)) return invalidEmailMessage;
  return null;
}
