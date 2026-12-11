part of '../assistente_bot.dart';

_Fluxo _fluxoMapaMental(Map<String, dynamic> d) => _Fluxo(
  chave: 'mapa_mental',
  emoji: '🧠',
  titulo: 'Criar Mapa Mental',
  sub: 'Metodologia Estratégica & Segundo Cérebro',
  intro: 'Vamos criar um mapa mental estratégico para clareza absoluta.',
  passos: [
    _Passo(
      'titulo',
      (_) => 'Qual será o Tópico Central ou Título do seu mapa mental?',
      _Tipo.texto,
    ),
    _Passo(
      'tipo',
      (_) => 'Qual estrutura ou metodologia você deseja usar?',
      _Tipo.escolha,
      opcoes: (_) => const [
        _Opcao('estrategico', '⚡ Estratégico TED (Recursos & Perguntas Foco)'),
        _Opcao('htc', '📚 Guia de Estudo HTC (Habilidade ➜ Tópicos ➜ Conceitos)'),
        _Opcao('sketch_ciclo', '🎨 Ciclo Exponencial de Ganhos (Sketch)'),
        _Opcao('sketch_lacuna', '🧠 A Lacuna (The Gap & Gain - Sketch)'),
        _Opcao('fluxograma_pclr', '🛢️ Fluxograma PCLR (Processo, DB & Formas)'),
        _Opcao('fluxograma_triade', '🔺 Tríade do Aprendizado (3 Níveis / Pirâmide)'),
        _Opcao('brainstorming_ideacao', '💡 Brainstorming & Ideação (Divergente & Convergente)'),
        _Opcao('maquina_clientes', '🎯 Máquina de Primeiros Clientes (Funil & Metas)'),
        _Opcao('livre', '💡 Mapa em Branco (Começar do zero)'),
      ],
    ),
    _Passo(
      'pasta',
      (_) => 'Em qual pasta você quer organizar este mapa?',
      _Tipo.escolha,
      opcoes: (_) => const [
        _Opcao('Geral', '📁 Geral'),
        _Opcao('Vendas & Conversão', '📁 Vendas & Conversão'),
        _Opcao('Infraestrutura & IA', '📁 Infraestrutura & IA'),
        _Opcao('Estudos & Cursos', '📁 Estudos & Cursos'),
      ],
    ),
  ],
  resumo: (r) => [
    '🧠 Tópico: ${r['titulo']}',
    'Metodologia: ${r['tipo'] == 'htc' ? 'Guia de Estudo HTC (Nível 5)' : (r['tipo'] == 'sketch_ciclo' ? 'Ciclo Exponencial de Ganhos (Sketch)' : (r['tipo'] == 'sketch_lacuna' ? 'A Lacuna (The Gap & Gain - Sketch)' : (r['tipo'] == 'fluxograma_pclr' ? 'Fluxograma Sequencial PCLR' : (r['tipo'] == 'fluxograma_triade' ? 'Tríade do Aprendizado (Pirâmide)' : (r['tipo'] == 'brainstorming_ideacao' ? 'Brainstorming & Ideação (7 Passos)' : (r['tipo'] == 'maquina_clientes' ? 'Máquina de Primeiros Clientes' : (r['tipo'] == 'livre' ? 'Livre' : 'Estratégico TED')))))))}',
    'Pasta: ${r['pasta'] ?? 'Geral'}',
  ],
  criar: (ref, r) async {
    final titulo = (r['titulo'] as String? ?? 'Novo Mapa').trim();
    final tipo = r['tipo'] as String? ?? 'estrategico';
    final pasta = (r['pasta'] as String? ?? 'Geral').trim();

    Map<String, dynamic> templateData;
    String description;
    if (tipo == 'htc') {
      templateData = gerarTemplateGuiaEstudoHTC(titulo: titulo);
      description = 'Guia de Estudo HTC com Hierarquia Nível 5';
    } else if (tipo == 'sketch_ciclo') {
      templateData = gerarTemplateSketchCicloGanhos(titulo: titulo);
      description = 'Sketch Conceitual: Ciclo Exponencial de Ganhos (The Gain)';
    } else if (tipo == 'sketch_lacuna') {
      templateData = gerarTemplateSketchLacuna(titulo: titulo);
      description = 'Sketch Conceitual: A Lacuna x Seu Mindset (The Gap & Gain)';
    } else if (tipo == 'fluxograma_pclr') {
      templateData = gerarTemplateFluxogramaPCLR(titulo: titulo);
      description = 'Fluxograma Sequencial PCLR com Formas Geométricas e Banco de Dados';
    } else if (tipo == 'fluxograma_triade') {
      templateData = gerarTemplateTriadeAprendizado(titulo: titulo);
      description = 'Fluxograma de Tríade e Hierarquia do Aprendizado (3 Níveis)';
    } else if (tipo == 'brainstorming_ideacao') {
      templateData = gerarTemplateBrainstormingIdeacao(titulo: titulo);
      description = 'Brainstorming & Ideação com Pensamento Divergente e Convergente (7 Passos)';
    } else if (tipo == 'maquina_clientes') {
      templateData = gerarTemplateMaquinaPrimeirosClientes(titulo: titulo);
      description = 'Máquina de Primeiros Clientes com Funil Sequencial e Metas de Conversão';
    } else if (tipo == 'livre') {
      templateData = {
        'nodes': [
          {'id': 'root', 'text': titulo, 'x': 0.0, 'y': 0.0, 'color': '#8B5CF6', 'isRoot': true},
        ],
        'edges': <Map<String, dynamic>>[],
      };
      description = 'Mapa Mental Livre';
    } else {
      templateData = gerarTemplateMapaMentalEstrategico(titulo: titulo);
      description = 'Mapa Estruturado com Palavras-Chave e Alavancagem TED';
    }

    templateData['folder'] = pasta;

    final convex = ref.read(convexClientProvider);
    final created = await convex.mutation('aln_mind_maps:create', {
      'title': titulo,
      'description': description,
      'data': templateData,
    });

    final mapId = created is Map ? (created['_id']?.toString() ?? created['id']?.toString()) : null;

    return _Resultado(
      '🧠 Mapa mental "$titulo" criado com sucesso na pasta "$pasta"!',
      rota: mapId != null ? '/alinhamento/mapas-mentais/$mapId' : '/alinhamento/mapas-mentais',
      rotuloRota: 'Abrir Mapa Mental',
    );
  },
);
