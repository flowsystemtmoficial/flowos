import 'dart:convert';

import '../../alinhamento/data/bu_metrics_io.dart' show kBuStages;
import '../../alinhamento/data/imob_market_map.dart' show extractAiJson;
import '../../alinhamento/presentation/infra_workspace_config.dart';
import 'culture_identity.dart';

const _kMaxTexto = 2000;
const _kMaxItens = 12;

/// Identidade devolvida por uma IA externa, já normalizada para o formato dos campos.
class CultureImport {
  final Map<CultureField, String> values;
  const CultureImport(this.values);

  factory CultureImport.fromAiText(String text) {
    final json = extractAiJson(text);
    final values = <CultureField, String>{};
    for (final f in CultureField.values) {
      final raw = json[f.name];
      if (raw == null) continue;
      final String value;
      if (raw is List) {
        value = raw.map((e) => _linha(f, e)).where((e) => e.isNotEmpty).take(_kMaxItens).join('\n');
      } else if (raw is Map) {
        throw FormatException('"${f.name}" veio num formato inesperado.');
      } else {
        value = '$raw'.trim();
      }
      if (value.isEmpty) continue;
      values[f] = value.length > _kMaxTexto ? value.substring(0, _kMaxTexto) : value;
    }
    if (values.isEmpty) {
      throw const FormatException('Nenhum campo de identidade reconhecido no JSON.');
    }
    return CultureImport(values);
  }

  /// Um item de lista da IA vira uma linha (`col | col` quando o campo tem colunas).
  static String _linha(CultureField f, Object? item) {
    String limpo(Object? v) => '${v ?? ''}'.replaceAll('|', '/').replaceAll('\n', ' ').trim();
    if (item is! Map) return limpo(item);
    final cells = [for (final c in f.columns) limpo(item[c])];
    if (cells.every((c) => c.isEmpty)) return item.values.map(limpo).where((v) => v.isNotEmpty).join(' — ');
    return cells.join(' | ');
  }

  Map<String, int> counts() => {
        for (final e in values.entries) e.key.title: e.key.isList ? cultureLines(e.value).length : 1,
      };

  /// Mudanças a gravar. Sem [replace], só preenche o vazio e acrescenta itens novos.
  Map<CultureField, String> changes(String Function(CultureField) read, {required bool replace}) {
    final out = <CultureField, String>{};
    for (final e in values.entries) {
      final atual = read(e.key).trim();
      if (replace || atual.isEmpty) {
        out[e.key] = e.value;
        continue;
      }
      if (!e.key.isList) continue;
      // A primeira coluna identifica o item (ano do marco, nome do valor ou do ritual).
      String chave(String l) => l.split('|').first.trim().toLowerCase();
      final tem = {for (final l in cultureLines(atual)) chave(l)};
      final novos = cultureLines(e.value).where((l) => !tem.contains(chave(l))).toList();
      if (novos.isNotEmpty) out[e.key] = '$atual\n${novos.join('\n')}';
    }
    return out;
  }
}

/// Infraestrutura da empresa como entra no prompt (`key` vazia nas criadas à mão).
typedef CultureInfra = ({String key, String nome, String estagio});

/// Prompt para a IA externa preencher toda a identidade e devolver o JSON do "Importar".
/// Sem nome de empresa, pede também sugestões de nome com base em [infras].
String buildCulturePrompt(String Function(CultureField) read, {List<CultureInfra> infras = const []}) {
  final nome = read(CultureField.companyName).trim();
  final semNome = nome.isEmpty;
  final lista = infras.isNotEmpty
      ? infras
      : [for (final c in InfraWorkspaceConfig.generated) (key: c.key, nome: c.label, estagio: '')];
  final exemplo = const JsonEncoder.withIndent('  ').convert({
    for (final f in CultureField.values)
      if (f != CultureField.companyName || semNome)
        f.name: switch (f) {
          CultureField.milestones => [
              for (final a in [1, 3, 5]) {'years': a, 'goal': 'meta', 'metric': 'como medir'}
            ],
          CultureField.coreValues => [
              {'name': 'Valor', 'behavior': 'atitude que se vê no dia a dia'}
            ],
          CultureField.rituals => [
              {'name': 'Ritual', 'frequency': 'semanal', 'description': 'como funciona'}
            ],
          _ => f.isList ? [f.hint] : f.hint,
        },
  });

  final sb = StringBuffer()
    ..writeln('Atue como meu estrategista de cultura e posicionamento. Vamos escrever a identidade da ${semNome ? 'minha empresa, que ainda não tem nome' : 'empresa "$nome"'}.')
    ..writeln('Quero um documento que oriente decisões de verdade: específico, direto e sem frases genéricas que serviriam para qualquer empresa.')
    ..writeln()
    ..writeln('=== O QUE A EMPRESA OFERECE (INFRAESTRUTURAS) ===');
  for (final i in lista) {
    final c = InfraWorkspaceConfig.byKey(i.key);
    final estagio = [for (final s in kBuStages) if (s.$1 == i.estagio) s.$2].join();
    sb.writeln('• ${i.nome}${estagio.isEmpty ? '' : ' (estágio: $estagio)'}');
    if (c == null) continue;
    sb
      ..writeln('  Mercado: ${c.sector.sectorLine}')
      ..writeln('  Produto: ${c.sector.productDoes}');
    final prods = c.odisseiaProducts.map((p) => p.$2).join(', ');
    if (prods.isNotEmpty) sb.writeln('  Aplicações: $prods');
  }

  if (semNome) {
    sb
      ..writeln()
      ..writeln('=== NOME DA EMPRESA (COMECE POR AQUI) ===')
      ..writeln('Sugira 5 nomes para a empresa-mãe, considerando todas as infraestruturas acima. O nome precisa cobrir o conjunto, sem prender a um único setor, e continuar servindo quando entrarem novas infraestruturas.')
      ..writeln('Para cada nome, diga por que combina, como se pronuncia em português e qual o risco. Recomende um e espere eu escolher antes de escrever o resto.')
      ..writeln('Não afirme que um nome está livre: me lembre de conferir o INPI e o domínio.');
  }

  sb
    ..writeln()
    ..writeln('=== O QUE JÁ ESTÁ ESCRITO ===');
  var algum = false;
  for (final f in CultureField.values) {
    final v = read(f).trim();
    if (f == CultureField.companyName || v.isEmpty) continue;
    algum = true;
    sb
      ..writeln('[${f.title}]')
      ..writeln(v);
  }
  if (!algum) sb.writeln('Nada ainda.');

  sb
    ..writeln()
    ..writeln('=== COMO ME AJUDAR ===')
    ..writeln('1. Antes de perguntar, procure a resposta no que está acima. Pergunte só o que faltar e mudar o resultado: no máximo 5 perguntas, cada uma já com a sua sugestão de resposta, para eu só confirmar.')
    ..writeln('2. Preserve a essência do que já escrevi; melhore a redação e complete o que falta.')
    ..writeln('3. Não invente números, clientes nem conquistas. Metas que dependam de dado que você não tem viram pergunta.')
    ..writeln('4. Textos curtos em português do Brasil: 4 a 6 valores, 3 a 5 diferenciais, 3 a 6 limites, 3 a 5 critérios de decisão, 2 a 4 rituais e um marco para 1, 3 e 5 anos.')
    ..writeln()
    ..writeln('=== FORMATO DA RESPOSTA (IMPORTANTE) ===')
    ..writeln('Quando eu aprovar, responda SOMENTE com um objeto JSON válido (pode estar num bloco ```json), com exatamente estas chaves, para eu colar em "Importar resposta" no app:')
    ..writeln(exemplo);
  return sb.toString();
}
