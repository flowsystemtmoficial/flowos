String _digitsOnly(String value) => value.replaceAll(RegExp(r'\D'), '');

bool isValidCpf(String value) {
  final cpf = _digitsOnly(value);
  if (cpf.length != 11) return false;
  if (RegExp(r'^(\d)\1{10}$').hasMatch(cpf)) return false;

  int calcDigit(List<int> numbers, int factor) {
    var sum = 0;
    for (final n in numbers) {
      sum += n * factor--;
    }
    final mod = sum % 11;
    return mod < 2 ? 0 : 11 - mod;
  }

  final nums = cpf.split('').map(int.parse).toList();
  final d1 = calcDigit(nums.sublist(0, 9), 10);
  final d2 = calcDigit(nums.sublist(0, 10), 11);
  return d1 == nums[9] && d2 == nums[10];
}

bool isValidCnpj(String value) {
  final cnpj = _digitsOnly(value);
  if (cnpj.length != 14) return false;
  if (RegExp(r'^(\d)\1{13}$').hasMatch(cnpj)) return false;

  int calcDigit(String base, List<int> weights) {
    var sum = 0;
    for (var i = 0; i < weights.length; i++) {
      sum += int.parse(base[i]) * weights[i];
    }
    final mod = sum % 11;
    return mod < 2 ? 0 : 11 - mod;
  }

  const w1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
  const w2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
  final d1 = calcDigit(cnpj.substring(0, 12), w1);
  final d2 = calcDigit(cnpj.substring(0, 12) + d1.toString(), w2);
  return cnpj.endsWith('$d1$d2');
}

bool isValidCpfOrCnpj(String value) {
  final digits = _digitsOnly(value);
  if (digits.length == 11) return isValidCpf(value);
  if (digits.length == 14) return isValidCnpj(value);
  return false;
}

String? validateCpfOrCnpj(String? value) {
  if (value == null || value.trim().isEmpty) {
    return 'CPF ou CNPJ é obrigatório.';
  }
  if (!isValidCpfOrCnpj(value)) {
    return 'Informe um CPF ou CNPJ válido.';
  }
  return null;
}
