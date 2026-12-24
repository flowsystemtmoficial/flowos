import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import '../presentation/infra_workspace_config.dart';
import 'bu_odisseia_io.dart';
import 'imob_market_map.dart' show extractAiJson;
import 'meses.dart' show AnoRegistro;

/// Plano Odisseia devolvido por uma IA, já validado e normalizado para o servidor
/// (`alinhamento:importBuOdisseia`). Formato pedido à IA: ver [buildOdisseiaBuPrompt].
class OdisseiaImport {
  /// Cada ano: `{ano, tema?, direcao?, trimestres: [{tema,papel,foco,objetivos?,metas?,projetos?}], meses: [...], semanas: [...]}`.
  final List<Map<String, dynamic>> anos;
  const OdisseiaImport(this.anos);

  Map<String, int> get counts => {
        'Anos': anos.length,
        'Trimestres': _soma('trimestres'),
        'Meses': _soma('meses'),
        'Semanas': _soma('semanas'),
        for (final (tipo, rotulo) in kOdisseiaAlvos)
          if (_somaAlvos(tipo) > 0) rotulo: _somaAlvos(tipo),
      };

  int _somaAlvos(String tipo) => anos.fold(
      0, (s, a) => s + (a['trimestres'] as List).fold<int>(0, (n, t) => n + (((t as Map)[tipo] as List?)?.length ?? 0)));

  int _soma(String k) => anos.fold(0, (s, a) => s + (a[k] as List).length);

  factory OdisseiaImport.fromAiText(String text) {
    final json = extractAiJson(text);
    final raw = json['anos'];
    if (raw is! List || raw.isEmpty) {
      throw const FormatException('O JSON precisa ter a lista "anos" com pelo menos um ano.');
    }
    final vistos = <int>{};
    final anos = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is! Map) throw const FormatException('Cada item de "anos" precisa ser um objeto.');
      final ano = _int(item['ano']);
      if (ano == null || ano < kOdisseiaBuAnoInicio || ano >= kOdisseiaBuAnoInicio + kOdisseiaBuAnos) {
        throw FormatException('Ano inválido (${item['ano']}). A Odisseia vai de $kOdisseiaBuAnoInicio a ${kOdisseiaBuAnoInicio + kOdisseiaBuAnos - 1}.');
      }
      if (!vistos.add(ano)) throw FormatException('O ano $ano aparece mais de uma vez.');

      final trimestres = <Map<String, dynamic>>[];
      final tris = _lista(item['trimestres'], 'trimestres');
      for (var i = 0; i < tris.length; i++) {
        final t = tris[i];
        // A posição define o trimestre; se a IA mandar "trimestre", ele precisa bater com 1..4.
        final n = _int(t['trimestre']) ?? i + 1;
        if (n < 1 || n > 4) throw FormatException('Trimestre inválido no ano $ano: $n (use 1 a 4).');
        while (trimestres.length < n - 1) {
          trimestres.add(const {});
        }
        if (trimestres.length >= n) continue;
        trimestres.add({
          'tema': _s(t['tema']),
          'papel': _s(t['papel']),
          'foco': _s(t['foco']),
          for (final (tipo, _) in kOdisseiaAlvos)
            if (_textos(t[tipo], tipo).isNotEmpty) tipo: _textos(t[tipo], tipo),
        });
      }

      final meses = <Map<String, dynamic>>[];
      for (final m in _lista(item['meses'], 'meses')) {
        final n = _int(m['mes']);
        if (n == null || n < 1 || n > 12) throw FormatException('Mês inválido no ano $ano: ${m['mes']} (use 1 a 12).');
        meses.add({'mes': n, 'tema': _s(m['tema']), 'marco': _s(m['marco']), 'revisao': _s(m['revisao'])});
      }

      final semanas = <Map<String, dynamic>>[];
      for (final s in _lista(item['semanas'], 'semanas')) {
        final n = _int(s['semana']);
        if (n == null || n < 1 || n > 53) throw FormatException('Semana inválida no ano $ano: ${s['semana']} (use 1 a 53).');
        semanas.add({'semana': n, 'alvo': _s(s['alvo'])});
      }

      anos.add({
        'ano': ano,
        if (_s(item['tema']).isNotEmpty) 'tema': _s(item['tema']),
        if (_s(item['direcao']).isNotEmpty) 'direcao': _s(item['direcao']),
        'trimestres': trimestres,
        'meses': meses,
        'semanas': semanas,
      });
    }
    return OdisseiaImport(anos);
  }

  static int? _int(Object? v) => v is int ? v : int.tryParse('${v ?? ''}'.trim());
  static String _s(Object? v) => v == null ? '' : '$v'.trim();

  static List<String> _textos(Object? v, String nome) {
    if (v == null) return const [];
    if (v is! List) throw FormatException('"$nome" precisa ser uma lista de textos.');
    return [
      for (final e in v)
        if (_s(e is Map ? e['titulo'] : e).isNotEmpty) _s(e is Map ? e['titulo'] : e),
    ].take(6).toList();
  }

  static List<Map> _lista(Object? v, String nome) {
    if (v == null) return const [];
    if (v is! List) throw FormatException('"$nome" precisa ser uma lista.');
    return [
      for (final e in v)
        if (e is Map) e else throw FormatException('Cada item de "$nome" precisa ser um objeto.'),
    ];
  }
}

/// Grava a importação. `replace` troca o plano do escopo; senão, mescla com o que já existe.
Future<void> importarOdisseia(WidgetRef ref, OdisseiaEscopo e, OdisseiaImport imp, {required bool replace}) async {
  await ref.read(convexClientProvider).mutation('alinhamento:importBuOdisseia', {
    'key': e.key,
    'produto': e.produto,
    'anos': imp.anos, // trimestres vazios (posição pulada) são ignorados pelo servidor
    'replace': replace,
  });
  ref.invalidate(anoOdisseiaProvider);
}

/// Contexto do nível no prompt: o que existe abaixo (e acima) do escopo.
String _contexto(OdisseiaEscopo e) {
  final sb = StringBuffer();
  if (e.key == kOdisseiaEmpresaKey) {
    sb.writeln('NÍVEL: EMPRESA (o nível mais alto; a visão de 5 anos de toda a empresa).');
    sb.writeln('Infraestruturas (BUs) que a empresa tem, com seus produtos:');
    for (final c in InfraWorkspaceConfig.generated) {
      final prods = c.odisseiaProducts.map((p) => p.$2).join(', ');
      sb.writeln('• ${c.label}${prods.isEmpty ? '' : ' — produtos: $prods'}');
    }
    sb.writeln('O plano da empresa precisa ser coerente com o das infraestruturas e seus produtos: eles detalham a execução.');
  } else {
    final cfg = InfraWorkspaceConfig.generated.where((c) => c.key == e.key).firstOrNull;
    final infra = cfg?.label ?? e.key;
    if (e.produto.isEmpty) {
      sb.writeln('NÍVEL: INFRAESTRUTURA / BU — $infra (abaixo da Empresa, acima dos produtos).');
      final prods = cfg?.odisseiaProducts.map((p) => p.$2).join(', ') ?? '';
      if (prods.isNotEmpty) sb.writeln('Produtos desta infra: $prods. O plano da infra precisa puxá-los.');
    } else {
      final prod = cfg?.productLabel(e.produto) ?? e.produto;
      sb.writeln('NÍVEL: PRODUTO — $infra · $prod (abaixo da infraestrutura $infra, que está abaixo da Empresa).');
    }
  }
  return sb.toString().trimRight();
}

/// Resumo dos dados reais do sistema (clientes, receita, mercado, metas…) para o prompt do escopo.
Future<String> carregarContextoOdisseia(WidgetRef ref, OdisseiaEscopo e) async {
  final r = await ref.read(convexClientProvider).query('alinhamento:getOdisseiaContexto', {
    'key': e.key,
    'keys': [for (final c in InfraWorkspaceConfig.generated) c.key],
  });
  return '${(r as Map)['texto'] ?? ''}';
}

/// Prompt para a IA montar o mapa Odisseia do escopo e devolver JSON para o "Importar".
/// [anos] = o que já está preenchido (um item por ano 2027–2031; nulo = sem dados).
/// [dados] = texto de [carregarContextoOdisseia].
String buildOdisseiaBuPrompt(OdisseiaEscopo e, {List<AnoRegistro?> anos = const [], String dados = ''}) {
  final exemplo = const JsonEncoder.withIndent('  ').convert({
    'anos': [
      {
        'ano': kOdisseiaBuAnoInicio,
        'tema': 'Palavra-chave do ano (até 80 caracteres)',
        'direcao': 'Direcionamento central do ano (até 240 caracteres)',
        'trimestres': [
          for (final q in [1, 2, 3, 4])
            {
              'tema': 'Tema do trimestre $q',
              'papel': 'Papel estratégico (ex.: construção, tração, consolidação, expansão)',
              'foco': 'Foco dominante',
              'objetivos': ['O que o trimestre precisa conquistar'],
              'metas': ['Meta com número e unidade (ex.: 20 clientes pagantes)'],
              'projetos': ['Projeto que entrega as metas'],
            },
        ],
        'meses': [
          {'mes': 1, 'tema': 'Tema do mês', 'marco': 'Entregável do mês', 'revisao': 'Foco da revisão mensal'},
        ],
        'semanas': [
          {'semana': 1, 'alvo': 'Alvo da semana'},
        ],
      },
    ],
  });

  final sb = StringBuffer()
    ..writeln('Atue como meu Estrategista de Negócios e Arquiteto de Execução (Sistema Triforce · Plano Odisseia ${e.titulo}).')
    ..writeln('Quero montar o mapa Odisseia de $kOdisseiaBuAnoInicio a ${kOdisseiaBuAnoInicio + kOdisseiaBuAnos - 1} (5 anos): do tema de cada ano até trimestres, meses e semanas.')
    ..writeln()
    ..writeln('=== CONTEXTO ===')
    ..writeln(_contexto(e))
    ..writeln()
    ..writeln('=== ESTADO ATUAL DO PLANO ===');

  var algum = false;
  for (var i = 0; i < anos.length; i++) {
    final a = anos[i];
    if (a == null) continue;
    final ano = kOdisseiaBuAnoInicio + i;
    final tema = a.s('palavra') ?? '';
    final t = a.m('temasTrimestres');
    final dir = t['dir_ano']?.toString() ?? '';
    final tris = [for (var q = 1; q <= 4; q++) t['$q']?.toString() ?? ''];
    final semAlvos = [for (var q = 1; q <= 4; q++) for (final (tipo, _) in kOdisseiaAlvos) odisseiaAlvos(t, tipo, q)].every((x) => x.isEmpty);
    if (tema.isEmpty && dir.isEmpty && tris.every((x) => x.isEmpty) && semAlvos) continue;
    algum = true;
    sb.writeln('• $ano: tema="${tema.isEmpty ? '-' : tema}" | direção="${dir.isEmpty ? '-' : dir}" | trimestres: ${tris.map((x) => x.isEmpty ? '-' : x).join(' / ')}');
    for (var q = 1; q <= 4; q++) {
      for (final (tipo, rotulo) in kOdisseiaAlvos) {
        final itens = odisseiaAlvos(t, tipo, q);
        if (itens.isNotEmpty) sb.writeln('  - Q$q $rotulo: ${itens.join('; ')}');
      }
    }
  }
  if (!algum) sb.writeln('• Ainda não há nada preenchido.');

  if (dados.isNotEmpty) {
    sb
      ..writeln()
      ..writeln('=== DADOS REAIS DO SISTEMA ===')
      ..writeln(dados);
  }

  sb
    ..writeln()
    ..writeln('=== COMO QUERO QUE VOCÊ ME AJUDE ===')
    ..writeln('1. Antes de perguntar qualquer coisa, procure a resposta nos dados acima (ponto de partida, receita, clientes, mercado, preço, equipe, prioridade). Só pergunte o que não estiver lá e mudar o plano: no máximo 5 perguntas, cada uma já com a sua sugestão de resposta, para eu só confirmar. Zero ou "sem dados" é informação: não invente números.')
    ..writeln('2. Monte a progressão dos 5 anos: cada ano com um tema, uma direção e uma razão de ser em relação ao anterior.')
    ..writeln('3. Detalhe os 4 trimestres de cada ano; detalhe os 12 meses pelo menos do primeiro ano; as semanas só do primeiro trimestre do primeiro ano.')
    ..writeln('4. Mantenha o que já está preenchido acima, a menos que eu peça para mudar ou que contrarie a regra da carteira de clientes (item 6).')
    ..writeln('5. Em todos os trimestres de todos os anos, defina os alvos: 1 a 3 objetivos, 1 a 3 metas mensuráveis e 1 a 3 projetos. Metas e projetos precisam servir aos objetivos do trimestre; itens curtos (até 160 caracteres).')
    ..writeln('6. Carteira de clientes: conquiste no mínimo 30 clientes pagantes novos por ano, em todos os anos. Não há máximo: 30 é o piso, pode planejar acima. Distribua a meta pelos trimestres e mostre a carteira acumulada ao fim de cada ano, considerando os cancelamentos.')
    ..writeln('7. O primeiro cliente é o case: planeje implantar, medir o antes e depois, colher depoimento e usar esse resultado para vender aos próximos.')
    ..writeln()
    ..writeln('=== FORMATO DA RESPOSTA (IMPORTANTE) ===')
    ..writeln('Quando eu disser que está aprovado, responda SOMENTE com um objeto JSON válido (pode estar num bloco ```json), neste formato, para eu colar em "Importar" no app:')
    ..writeln(exemplo)
    ..writeln('Regras: "ano" de $kOdisseiaBuAnoInicio a ${kOdisseiaBuAnoInicio + kOdisseiaBuAnos - 1}; "trimestres" na ordem Q1 a Q4; "mes" de 1 a 12; "semana" de 1 a 53; todos os campos são texto curto em português; omita o que não quiser definir.');
  return sb.toString();
}
