const businessFoundationFields = [
  'market',
  'niche',
  'pains',
  'mechanism',
  'offer_definition',
];
const businessFoundationLabels = [
  'Mercado',
  'Nicho',
  'Dores',
  'Mecanismo',
  'Oferta',
];

class BizFoundation {
  final Map<String, String> values;
  BizFoundation.fromJson(Map<String, dynamic> json)
    : values = {
        for (final field in businessFoundationFields)
          field: (json[field] ?? '').toString(),
      };

  String get market => values['market'] ?? '';
  String get niche => values['niche'] ?? '';
  String get pains => values['pains'] ?? '';
  String get mechanism => values['mechanism'] ?? '';
  String get offerDefinition => values['offer_definition'] ?? '';

  bool get complete => businessFoundationFields.every(
    (field) => values[field]!.trim().isNotEmpty,
  );
}
