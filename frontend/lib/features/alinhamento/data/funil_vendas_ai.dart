import 'dart:convert';

import 'funil_vendas.dart';
import 'infra_sector.dart';

/// Etapas devolvidas por uma IA externa para "Importar resposta".
class FunilImport {
  final String descricao;
  final List<FunilEtapa> etapas;
  const FunilImport(this.descricao, this.etapas);

  factory FunilImport.fromAiText(String text) {
    final ini = text.indexOf('{'), fim = text.lastIndexOf('}');
    if (ini < 0 || fim <= ini) throw const FormatException('Não achei o JSON na resposta.');
    final Object? json;
    try {
      json = jsonDecode(text.substring(ini, fim + 1));
    } catch (_) {
      throw const FormatException('O JSON veio incompleto ou inválido.');
    }
    if (json is! Map || json['etapas'] is! List) throw const FormatException('Faltou a lista "etapas".');
    final etapas = <FunilEtapa>[];
    for (final e in json['etapas'] as List) {
      if (e is! Map || '${e['nome'] ?? ''}'.trim().isEmpty) continue;
      etapas.add(FunilEtapa(
        nome: '${e['nome']}'.trim(),
        medida: '${e['medida'] ?? ''}'.trim(),
        taxa: e['taxa'] is num ? (e['taxa'] as num).toDouble().clamp(0, 100) : null,
        dias: e['dias'] is num ? (e['dias'] as num).toInt().clamp(-365, 365) : 0,
        venda: e['venda'] == true,
        lead: e['lead'] == true,
        checklist: [
          if (e['checklist'] is List)
            for (final c in e['checklist'] as List)
              if ('$c'.trim().isNotEmpty) FunilItem('$c'.trim()),
        ],
        notas: '${e['copy'] ?? e['notas'] ?? ''}'.trim(),
      ));
    }
    if (etapas.isEmpty) throw const FormatException('Nenhuma etapa com nome.');
    return FunilImport('${json['descricao'] ?? ''}'.trim(), etapas.take(30).toList());
  }

  Map<String, int> contagem() => {
        'Etapas': etapas.length,
        'Itens de checklist': etapas.fold(0, (n, e) => n + e.checklist.length),
        'Textos': etapas.where((e) => e.notas.isNotEmpty).length,
      };
}

/// Aplica a importação. [substituir] troca as etapas (mantendo o que já foi medido e feito nas de
/// mesmo nome); sem isso só preenche o que está vazio e acrescenta etapas e itens novos.
void aplicarImportacao(Funil f, FunilImport imp, {required bool substituir}) {
  String chave(String s) => s.toLowerCase().trim();
  if (imp.descricao.isNotEmpty && (substituir || f.descricao.isEmpty)) f.descricao = imp.descricao;
  final atuais = {for (final e in f.etapas) chave(e.nome): e};
  if (substituir) {
    for (final n in imp.etapas) {
      final a = atuais[chave(n.nome)];
      if (a == null) continue;
      n
        ..id = a.id
        ..real = a.real
        ..link = a.link
        ..fixa = a.fixa
        ..tarefa = a.tarefa;
      for (final c in n.checklist) {
        c.ok = a.checklist.any((x) => x.ok && chave(x.t) == chave(c.t));
      }
    }
    f.etapas = imp.etapas;
    return;
  }
  for (final n in imp.etapas) {
    final a = atuais[chave(n.nome)];
    if (a == null) {
      // Só o que já existia decide onde fica a venda.
      f.etapas.add(n..venda = false);
      continue;
    }
    if (a.medida.isEmpty) a.medida = n.medida;
    if (a.notas.isEmpty) a.notas = n.notas;
    a.taxa ??= n.taxa;
    final tem = {for (final c in a.checklist) chave(c.t)};
    a.checklist.addAll(n.checklist.where((c) => !tem.contains(chave(c.t))));
  }
}

/// Prompt para a IA externa montar ou refinar o funil. A região entra em `showImobPrompt`.
String promptFunil(Funil f, {String? infraNome, InfraSector? setor}) {
  final estrategia = estrategiaPorKey(f.estrategia);
  return (StringBuffer()
        ..writeln('Atue como estrategista de marketing de resposta direta e vendas no Brasil.')
        ..writeln('Melhore o funil de vendas abaixo: seja específico, escreva a copy de cada etapa e aponte o que falta.')
        ..writeln()
        ..writeln('FUNIL: ${f.nome}')
        ..writeln('Estratégia: ${estrategia == null ? 'personalizada' : '${estrategia.nome}. ${estrategia.descricao}'}')
        ..writeln(infraNome == null
            ? 'Sem infraestrutura definida.'
            : 'Produto: $infraNome${setor == null ? '' : ' (setor: ${setor.sectorBr}; cliente: ${setor.customer})'}.')
        ..writeln(f.descricao.isEmpty ? 'Contexto: não descrito.' : 'Contexto: ${f.descricao}')
        ..writeln('Meta: ${f.vendas.round()} vendas, ticket R\$ ${f.ticket}, investimento R\$ ${f.investimento}.')
        ..writeln(f.dataD.isEmpty ? '' : 'Dia D: ${f.dataD}.')
        ..writeln(f.funcionou.isEmpty ? '' : 'No ciclo anterior funcionou: ${f.funcionou}')
        ..writeln(f.mudar.isEmpty ? '' : 'Precisa mudar: ${f.mudar}')
        ..writeln()
        ..writeln('ETAPAS ATUAIS (na ordem do caminho do cliente):')
        ..writeln([
          for (final (i, e) in f.etapas.indexed)
            '${i + 1}. ${e.nome} | conta: ${e.medida} | taxa esperada: ${e.taxa ?? '—'}% | D${e.dias >= 0 ? '+' : ''}${e.dias}'
                '${f.conversaoReal(i) == null ? '' : ' | conversão real: ${f.conversaoReal(i)!.toStringAsFixed(1)}%'}',
        ].join('\n'))
        ..writeln()
        ..writeln('Responda SOMENTE com JSON neste formato, mantendo os nomes das etapas que continuarem:')
        ..writeln('{"descricao":"a estratégia em 2 frases","etapas":[{"nome":"","medida":"o que se conta","taxa":25,'
            '"dias":-10,"venda":false,"lead":false,"checklist":["tarefa curta"],"copy":"texto pronto para usar"}]}')
        ..writeln('"taxa" é a conversão (%) vinda da etapa anterior; "dias" é em relação ao dia D; "venda" só na etapa em que o dinheiro entra.'))
      .toString();
}
