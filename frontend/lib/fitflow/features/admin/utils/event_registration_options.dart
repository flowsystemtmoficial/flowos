const eventRegistrationBelts = [
  'Branca',
  'Cinza',
  'Amarela',
  'Laranja',
  'Verde',
  'Azul',
  'Roxa',
  'Marrom',
  'Preta',
];

const eventRegistrationModalities = [
  'GI',
  'NO-GI',
  'GI + NO-GI',
  'GI + ABSOLUTO',
  'NO-GI + ABSOLUTO',
  'GI + NO-GI + ABSOLUTO',
  'KIDS',
  'MASTER',
  'ABSOLUTO',
];

const eventRegistrationGenders = [
  'Masculino',
  'Feminino',
];

List<String> eventRegistrationSelectOptions(List<String> options, String? current) {
  final value = current?.trim() ?? '';
  if (value.isEmpty || options.contains(value)) return options;
  return [value, ...options];
}

class _WeightClass {
  final String label;
  final double max;
  const _WeightClass(this.label, this.max);
}

const _weightClassesAdultoMasculino = [
  _WeightClass('Galo', 57.5),
  _WeightClass('Pluma', 64),
  _WeightClass('Pena', 70),
  _WeightClass('Leve', 76),
  _WeightClass('Médio', 82.3),
  _WeightClass('Meio-Pesado', 88.3),
  _WeightClass('Pesado', 94.3),
  _WeightClass('Super-Pesado', 100.5),
  _WeightClass('Pesadíssimo', double.infinity),
];

const _weightClassesAdultoFeminino = [
  _WeightClass('Galo', 48.5),
  _WeightClass('Pluma', 53.5),
  _WeightClass('Pena', 58.5),
  _WeightClass('Leve', 64),
  _WeightClass('Médio', 69),
  _WeightClass('Meio-Pesado', 74),
  _WeightClass('Pesado', 79.3),
  _WeightClass('Super-Pesado', double.infinity),
];

const _weightClassesJuvenilMasculino = [
  _WeightClass('Galo', 53.5),
  _WeightClass('Pluma', 58.5),
  _WeightClass('Pena', 64),
  _WeightClass('Leve', 69),
  _WeightClass('Médio', 74),
  _WeightClass('Meio-Pesado', 79.3),
  _WeightClass('Pesado', 84.3),
  _WeightClass('Super-Pesado', 89.3),
  _WeightClass('Pesadíssimo', double.infinity),
];

const _weightClassesJuvenilFeminino = [
  _WeightClass('Galo', 44.3),
  _WeightClass('Pluma', 49.3),
  _WeightClass('Pena', 52.5),
  _WeightClass('Leve', 56.5),
  _WeightClass('Médio', 60.5),
  _WeightClass('Meio-Pesado', 65),
  _WeightClass('Pesado', 69),
  _WeightClass('Super-Pesado', double.infinity),
];

/// Idade em anos completos na data de referência (assume Adulto/Masters se
/// a data de nascimento não estiver preenchida).
int? _ageInYears(String? birthDateIso, DateTime reference) {
  if (birthDateIso == null || birthDateIso.trim().isEmpty) return null;
  final birth = DateTime.tryParse(birthDateIso.trim());
  if (birth == null) return null;
  var age = reference.year - birth.year;
  if (reference.month < birth.month ||
      (reference.month == birth.month && reference.day < birth.day)) {
    age -= 1;
  }
  return age;
}

/// Resolve a categoria de peso do jiu-jitsu (Galo, Pluma, Pena, ...) a partir
/// do peso, sexo e data de nascimento do atleta, usando a tabela oficial
/// (Juvenil/Adulto+Masters x Masculino/Feminino). Retorna null se o peso
/// estiver vazio ou inválido.
String? resolveJiuJitsuWeightCategory({
  required String? weight,
  required String? gender,
  required String? birthDateIso,
  DateTime? referenceDate,
}) {
  final raw = (weight ?? '').trim();
  if (raw.isEmpty) return null;
  final kg = double.tryParse(raw.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), ''));
  if (kg == null) return null;

  final age = _ageInYears(birthDateIso, referenceDate ?? DateTime.now());
  final isJuvenil = age != null && age < 18;
  final isFeminino = (gender ?? '').trim().toLowerCase().startsWith('f');

  final table = isJuvenil
      ? (isFeminino ? _weightClassesJuvenilFeminino : _weightClassesJuvenilMasculino)
      : (isFeminino ? _weightClassesAdultoFeminino : _weightClassesAdultoMasculino);

  for (final cls in table) {
    if (kg <= cls.max) return cls.label;
  }
  return table.last.label;
}
