import 'dart:convert';

import 'imob_market_map.dart' show extractAiJson;

/// Prompt e importação do cartão "Sobre o app". Os nomes dos campos são os de `alinhamento:saveAppPerfil`.

const _textos = {
  'descricao': 'O que é o app',
  'origem': 'Origem do sistema',
  'fornecedor': 'Fornecedor',
  'status': 'Status',
  'proximoPasso': 'Próximo passo',
  'precoSituacao': 'Situação do preço',
  'publicoDetalhe': 'Detalhe do cliente-alvo',
  'diferencial': 'Diferencial',
};
const _precos = {'precoImplantacao': 'Implantação', 'precoMensal': 'Mensalidade'};
const _listas = {'publicos': 'Clientes-alvo', 'concorrentes': 'Concorrentes'};
const _opcoes = {
  'origem': ['proprio', 'revenda', 'configuro'],
  'status': ['ideia', 'construcao', 'piloto', 'venda', 'operacao', 'pausado'],
  'precoSituacao': ['cobro', 'pretendo'],
};

/// Lê a resposta da IA. Devolve só os campos que vieram preenchidos e válidos.
Map<String, dynamic> parseAppPerfil(String text) {
  final json = extractAiJson(text);
  final out = <String, dynamic>{};
  for (final k in _textos.keys) {
    final v = '${json[k] ?? ''}'.trim();
    if (v.isEmpty) continue;
    final validos = _opcoes[k];
    if (validos != null && !validos.contains(v)) {
      throw FormatException('"$k" precisa ser um destes: ${validos.join(', ')}.');
    }
    out[k] = v;
  }
  for (final k in _precos.keys) {
    final v = json[k];
    if (v == null || '$v'.trim().isEmpty) continue;
    if (v is! num || v < 0) throw FormatException('"$k" precisa ser um número (ex.: 150 ou 99.9), sem "R\$".');
    out[k] = v;
  }
  for (final k in _listas.keys) {
    final v = json[k];
    if (v == null) continue;
    if (v is! List) throw FormatException('"$k" precisa ser uma lista.');
    final itens = [for (final e in v) if ('$e'.trim().isNotEmpty) '$e'.trim()].take(10).toList();
    if (itens.isNotEmpty) out[k] = itens;
  }
  if (out.isEmpty) throw const FormatException('O JSON não tem nenhum campo do app. Confira se a IA seguiu o formato do prompt.');
  return out;
}

Map<String, int> contarAppPerfil(Map<String, dynamic> v) => {
      for (final e in {..._textos, ..._precos}.entries)
        if (v.containsKey(e.key)) e.value: 1,
      for (final e in _listas.entries)
        if (v.containsKey(e.key)) e.value: (v[e.key] as List).length,
    };

/// `substituir`: o que veio preenchido troca o que existe. Senão, só preenche o vazio e acrescenta itens novos.
Map<String, dynamic> mesclarAppPerfil(Map<String, dynamic> atual, Map<String, dynamic> novo, {required bool substituir}) {
  final out = {...atual};
  for (final e in novo.entries) {
    final antes = atual[e.key];
    if (substituir || antes == null || antes == '') {
      out[e.key] = e.value;
    } else if (_listas.containsKey(e.key)) {
      final lista = [for (final i in antes as List) '$i'];
      final ja = {for (final i in lista) i.toLowerCase()};
      out[e.key] = [...lista, for (final i in e.value as List) if (!ja.contains('$i'.toLowerCase())) '$i'].take(10).toList();
    }
  }
  return out;
}

/// [dados] = dados reais do sistema sobre a infra; [atual] = o que o cartão já tem.
String buildAppPerfilPrompt({required String nome, required Map<String, dynamic> atual, String dados = ''}) {
  final exemplo = const JsonEncoder.withIndent('  ').convert({
    'descricao': 'O que é o app, para quem e que problema resolve (até 1000 caracteres)',
    'origem': _opcoes['origem']!.join(' | '),
    'fornecedor': 'Sistema de terceiros usado (vazio se for próprio)',
    'status': _opcoes['status']!.join(' | '),
    'proximoPasso': 'O que falta ou o próximo passo (até 300 caracteres)',
    'precoSituacao': _opcoes['precoSituacao']!.join(' | '),
    'precoImplantacao': 0,
    'precoMensal': 0,
    'publicos': ['Perfil de cliente-alvo'],
    'publicoDetalhe': 'Porte, região e perfil',
    'concorrentes': ['Nome, preço, ponto fraco'],
    'diferencial': 'Por que o cliente escolheria o nosso',
  });
  final preenchido = {
    for (final e in atual.entries)
      if (e.value != null && e.value != '' && !(e.value is List && (e.value as List).isEmpty)) e.key: e.value,
  };

  final sb = StringBuffer()
    ..writeln('Atue como meu estrategista de produto. Quero definir a ficha do produto "$nome": o que é, origem, status, preço, cliente-alvo e concorrentes.')
    ..writeln()
    ..writeln('=== O QUE JÁ ESTÁ PREENCHIDO ===')
    ..writeln(preenchido.isEmpty ? 'Nada ainda.' : jsonEncode(preenchido));
  if (dados.isNotEmpty) {
    sb
      ..writeln()
      ..writeln('=== DADOS REAIS DO SISTEMA ===')
      ..writeln(dados);
  }
  sb
    ..writeln()
    ..writeln('=== COMO QUERO QUE VOCÊ ME AJUDE ===')
    ..writeln('1. Use os dados acima antes de perguntar. Se faltar algo que só eu sei (origem do sistema, status, preço), faça no máximo 5 perguntas, cada uma com a sua sugestão.')
    ..writeln('2. Pesquise concorrentes reais e seus preços, se tiver busca na web. Não invente nomes nem valores; diga quando for estimativa.')
    ..writeln('3. Sugira preço de implantação e mensalidade e explique em poucas linhas. Se for sugestão, use "precoSituacao": "pretendo".')
    ..writeln()
    ..writeln('=== FORMATO DA RESPOSTA (IMPORTANTE) ===')
    ..writeln('Quando eu disser que está aprovado, responda SOMENTE com um objeto JSON válido (pode estar num bloco ```json), neste formato, para eu colar em "Importar" no app:')
    ..writeln(exemplo)
    ..writeln('Regras: onde há "a | b", escolha um só valor, exatamente como escrito; preços são números sem "R\$"; textos curtos em português; omita o que não souber.');
  return sb.toString();
}
