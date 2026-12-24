import 'dart:convert';

import 'imob_market_map.dart' show extractAiJson;

/// Veredito do Dossiê de Mercado, gravado no `details` do mercado em [kMarketDossierKey].
/// O formato é o mesmo JSON que o prompt pede para a IA devolver.
const kMarketDossierKey = 'market_dossier_json';

const kMarketVerdicts = <String, String>{'entrar': 'Entrar', 'testar': 'Testar antes', 'nao_entrar': 'Não entrar'};

String _s(Object? v) => v == null ? '' : '$v'.trim();
List<String> _ls(Object? v) => [
      for (final e in (v is List ? v : const []))
        if (e is! Map && e is! List && _s(e).isNotEmpty) _s(e),
    ];

String _verdict(Object? v) {
  final s = _s(v).toLowerCase().replaceAll('ã', 'a').replaceAll(' ', '_');
  return kMarketVerdicts.containsKey(s) ? s : '';
}

class MarketDossier {
  final String veredito, porQue, atualizadoEm;
  final List<String> riscos, aValidar, proximosPassos;

  const MarketDossier({
    this.veredito = '',
    this.porQue = '',
    this.riscos = const [],
    this.aValidar = const [],
    this.proximosPassos = const [],
    this.atualizadoEm = '',
  });

  factory MarketDossier.fromJson(Map<String, dynamic> j) => MarketDossier(
        veredito: _verdict(j['veredito']),
        porQue: _s(j['por_que']),
        riscos: _ls(j['riscos']),
        aValidar: _ls(j['a_validar']),
        proximosPassos: _ls(j['proximos_passos']),
        atualizadoEm: _s(j['atualizado_em']),
      );

  factory MarketDossier.fromDetails(Map<String, dynamic> details) {
    Object? raw = details[kMarketDossierKey];
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        raw = jsonDecode(raw);
      } on FormatException {
        raw = null;
      }
    }
    return raw is Map ? MarketDossier.fromJson(Map<String, dynamic>.from(raw)) : const MarketDossier();
  }

  Map<String, dynamic> toJson() => {
        'veredito': veredito,
        'por_que': porQue,
        'riscos': riscos,
        'a_validar': aValidar,
        'proximos_passos': proximosPassos,
        'atualizado_em': atualizadoEm,
      };

  /// Campo de `details` a gravar (mescle por cima do `details` atual antes de salvar).
  Map<String, dynamic> toDetailsFields() => {kMarketDossierKey: jsonEncode(toJson())};

  MarketDossier dated(String date) => MarketDossier(
        veredito: veredito,
        porQue: porQue,
        riscos: riscos,
        aValidar: aValidar,
        proximosPassos: proximosPassos,
        atualizadoEm: date,
      );

  String get verdictLabel => kMarketVerdicts[veredito] ?? '';

  bool get isEmpty => veredito.isEmpty && porQue.isEmpty && riscos.isEmpty && aValidar.isEmpty && proximosPassos.isEmpty;

  Map<String, int> get counts => {
        'Veredito': veredito.isEmpty ? 0 : 1,
        'Por quê': porQue.isEmpty ? 0 : 1,
        'Riscos': riscos.length,
        'A validar': aValidar.length,
        'Próximos passos': proximosPassos.length,
      };

  static MarketDossier fromAiText(String text) {
    final dossier = MarketDossier.fromJson(extractAiJson(text));
    if (dossier.veredito.isEmpty) {
      throw const FormatException('O JSON não trouxe o "veredito" (entrar, testar ou nao_entrar).');
    }
    return dossier;
  }
}

/// Prompt para a IA externa julgar o mercado. [dossier] é o documento sem o veredito.
String buildMarketVerdictPrompt({required String infraName, required String dossier}) {
  final example = const JsonEncoder.withIndent('  ').convert({
    'veredito': 'entrar | testar | nao_entrar',
    'por_que': 'Os motivos da decisão em 3 a 5 frases, citando números do dossiê.',
    'riscos': ['o que pode dar errado'],
    'a_validar': ['afirmação ou número que precisa ser confirmado em campo, e como confirmar'],
    'proximos_passos': ['ação concreta, na ordem em que deve ser feita'],
  });
  return '''
Você é um sócio de investimentos cético. Decida se vale a pena atacar este mercado com o $infraName, usando o dossiê abaixo.

REGRAS
- Use só o que está no dossiê. O que faltar vira item de "a_validar", não suposição.
- Se os números forem estimativa sem fonte, ou não houver conversa real com cliente, o veredito máximo é "testar".
- De 3 a 6 riscos, de 3 a 8 itens a validar e de 3 a 5 próximos passos que caibam em 30 dias.
- Português do Brasil, direto e específico.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, exatamente neste formato:

$example

DOSSIÊ
$dossier
''';
}
