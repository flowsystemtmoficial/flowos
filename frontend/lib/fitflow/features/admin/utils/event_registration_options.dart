const eventRegistrationBelts = [
  'Branca',
  'Cinza',
  'Amarela',
  'Azul',
  'Roxa',
  'Marrom',
  'Preta',
];

const eventRegistrationModalities = [
  'GI',
  'NO-GI',
  'GI + NO-GI',
  'KIDS',
  'MASTER',
  'ABSOLUTO',
];

List<String> eventRegistrationSelectOptions(List<String> options, String? current) {
  final value = current?.trim() ?? '';
  if (value.isEmpty || options.contains(value)) return options;
  return [value, ...options];
}
