import 'package:flutter/material.dart';

import '../alinhamento_theme.dart';

const _kCorOuro = Color(0xFFF5C542);
const _kCorVerde = Color(0xFF10B981);
const _kCorRoxo = Color(0xFF8B5CF6);
const _kCorCiano = Color(0xFF06B6D4);
const _kCorVermelho = Color(0xFFEF4444);

/// Retorna a estrutura de dados de nós e arestas para um "Mapa Mental Estratégico"
/// com Tópico Central, Palavras-Chave (Associações), Perguntas Foco e Alavancagem TED.
Map<String, dynamic> gerarTemplateMapaMentalEstrategico({
  String titulo = 'Meu Mapa Mental Estratégico',
}) {
  return {
    'nodes': [
      {
        'id': 'root',
        'text': titulo,
        'x': 0.0,
        'y': 0.0,
        'color': '#F5C542',
        'isRoot': true,
      },
      // 🏷️ Ramo 1: Palavras-Chave (Associações)
      {
        'id': 'ramo_palavras_chave',
        'text': '🏷️ Palavras-Chave (Associações)',
        'x': 320.0,
        'y': -160.0,
        'color': '#F59E0B',
      },
      {
        'id': 'pc_temas',
        'text': 'Nome dos Temas (Leques Abertos)',
        'x': 600.0,
        'y': -240.0,
        'color': '#F59E0B',
      },
      {
        'id': 'pc_livros',
        'text': 'Livros & Acervo (200+ opções)',
        'x': 600.0,
        'y': -160.0,
        'color': '#F59E0B',
      },
      {
        'id': 'pc_conceitos',
        'text': 'Conceitos (5-10 por livro/vídeo)',
        'x': 600.0,
        'y': -80.0,
        'color': '#F59E0B',
      },

      // 💬 Ramo 2: Perguntas ou Afirmações Foco
      {
        'id': 'ramo_perguntas_foco',
        'text': '💬 Perguntas / Afirmações Foco',
        'x': 320.0,
        'y': 160.0,
        'color': '#8B5CF6',
      },
      {
        'id': 'pf_cliente',
        'text': '🎯 Clareza: Cliente dos Sonhos',
        'x': 600.0,
        'y': 80.0,
        'color': '#8B5CF6',
      },
      {
        'id': 'pf_solucao',
        'text': '🛠️ Melhores Soluções de Alto Impacto',
        'x': 600.0,
        'y': 160.0,
        'color': '#8B5CF6',
      },
      {
        'id': 'pf_confianca',
        'text': '⭐ Confiança, Fãs & Indicações',
        'x': 600.0,
        'y': 240.0,
        'color': '#8B5CF6',
      },

      // ⚡ Ramo 3: Alavancagem de Recursos (TED)
      {
        'id': 'ramo_ted',
        'text': '⚡ Alavancagem TED (Recursos)',
        'x': -320.0,
        'y': 0.0,
        'color': '#10B981',
      },
      {
        'id': 'ted_tempo',
        'text': '⏱️ Otimização de Tempo',
        'x': -600.0,
        'y': -90.0,
        'color': '#10B981',
      },
      {
        'id': 'ted_energia',
        'text': '🔋 Preservação de Energia',
        'x': -600.0,
        'y': 0.0,
        'color': '#10B981',
      },
      {
        'id': 'ted_dinheiro',
        'text': '💰 Multiplicação de Dinheiro',
        'x': -600.0,
        'y': 90.0,
        'color': '#10B981',
      },
    ],
    'edges': [
      {'from': 'root', 'to': 'ramo_palavras_chave'},
      {'from': 'ramo_palavras_chave', 'to': 'pc_temas'},
      {'from': 'ramo_palavras_chave', 'to': 'pc_livros'},
      {'from': 'ramo_palavras_chave', 'to': 'pc_conceitos'},

      {'from': 'root', 'to': 'ramo_perguntas_foco'},
      {'from': 'ramo_perguntas_foco', 'to': 'pf_cliente'},
      {'from': 'ramo_perguntas_foco', 'to': 'pf_solucao'},
      {'from': 'ramo_perguntas_foco', 'to': 'pf_confianca'},

      {'from': 'root', 'to': 'ramo_ted'},
      {'from': 'ramo_ted', 'to': 'ted_tempo'},
      {'from': 'ramo_ted', 'to': 'ted_energia'},
      {'from': 'ramo_ted', 'to': 'ted_dinheiro'},
    ],
  };
}

/// Retorna a estrutura de dados de nós e arestas para um "Guia de Estudo HTC"
/// com Hierarquia de Nível 5 (exemplo: Manual de Conversão 💰),
/// partindo de Habilidade Valiosa ➜ Tópicos Centrais ➜ Subtópicos ➜ Conceitos.
Map<String, dynamic> gerarTemplateGuiaEstudoHTC({
  String titulo = 'Manual de Conversão 💰',
}) {
  return {
    'nodes': [
      // Nível 1: Tópico Central (Habilidade Valiosa)
      {
        'id': 'root',
        'text': titulo,
        'x': 0.0,
        'y': 0.0,
        'color': '#F5C542',
        'isRoot': true,
      },

      // Nível 2: Tópicos Centrais (Tudo que ajuda na conversão)
      {
        'id': 'top_mente',
        'text': 'Mente Humana 🧠 (236)',
        'x': 320.0,
        'y': -280.0,
        'color': '#8B5CF6',
      },
      {
        'id': 'top_avatar',
        'text': 'Jornada do Avatar 👥 (52)',
        'x': 320.0,
        'y': -200.0,
        'color': '#F59E0B',
      },
      {
        'id': 'top_ofertas',
        'text': 'Ofertas 💎 (199)',
        'x': 320.0,
        'y': -120.0,
        'color': '#06B6D4',
      },
      {
        'id': 'top_copy',
        'text': 'Copy 💰',
        'x': 320.0,
        'y': 0.0,
        'color': '#EC4899',
      },
      {
        'id': 'top_storytelling',
        'text': 'Storytelling 💭',
        'x': 320.0,
        'y': 140.0,
        'color': '#3B82F6',
      },
      {
        'id': 'top_lps',
        'text': 'Landing Pages 📄',
        'x': 320.0,
        'y': 220.0,
        'color': '#F97316',
      },
      {
        'id': 'top_conteudo',
        'text': 'Conteúdo Estratégico 🎯 (13)',
        'x': 320.0,
        'y': 290.0,
        'color': '#EF4444',
      },
      {
        'id': 'top_growth',
        'text': 'Growth 🚀 (152)',
        'x': 320.0,
        'y': 360.0,
        'color': '#6366F1',
      },

      // Nível 3: Subtópicos (Pilares importantes dentro de Copy)
      {
        'id': 'sub_persuasao',
        'text': 'Persuasão 📢',
        'x': 600.0,
        'y': -70.0,
        'color': '#D946EF',
      },
      {
        'id': 'sub_promessas',
        'text': 'Promessas 💎 (69)',
        'x': 600.0,
        'y': -10.0,
        'color': '#06B6D4',
      },
      {
        'id': 'sub_bigidea',
        'text': 'Big Idea 💡 (27)',
        'x': 600.0,
        'y': 40.0,
        'color': '#8B5CF6',
      },
      {
        'id': 'sub_dor_solucao',
        'text': 'Dor-Solução 💊 (11)',
        'x': 600.0,
        'y': 90.0,
        'color': '#EF4444',
      },
      {
        'id': 'sub_mecanismo',
        'text': 'Mecanismo Único 💎 (8)',
        'x': 600.0,
        'y': 140.0,
        'color': '#06B6D4',
      },

      // Nível 4: Conceitos (Ideias aplicáveis dentro de Persuasão)
      {
        'id': 'conc_atencao',
        'text': 'Chame Atenção 👀 (12)',
        'x': 880.0,
        'y': -220.0,
        'color': '#EC4899',
      },
      {
        'id': 'conc_emocao',
        'text': 'Emoção ❤️ (8)',
        'x': 880.0,
        'y': -180.0,
        'color': '#EF4444',
      },
      {
        'id': 'conc_topofmind',
        'text': 'Memória "Top Of Mind" 💭 (9)',
        'x': 880.0,
        'y': -140.0,
        'color': '#3B82F6',
      },
      {
        'id': 'conc_palavras',
        'text': '5 palavras persuasivas 💬 (10)',
        'x': 880.0,
        'y': -100.0,
        'color': '#8B5CF6',
      },
      {
        'id': 'conc_5pilares',
        'text': '5 Pilares da Persuasão 🧠 (19)',
        'x': 880.0,
        'y': -60.0,
        'color': '#D946EF',
      },
      {
        'id': 'conc_comunicacao',
        'text': 'Comunicação Clara e Simples 💬 (7)',
        'x': 880.0,
        'y': -20.0,
        'color': '#10B981',
      },
      {
        'id': 'conc_bombardeio',
        'text': 'Bombardeio com benefícios 😍 (2)',
        'x': 880.0,
        'y': 20.0,
        'color': '#F59E0B',
      },
      {
        'id': 'conc_headline',
        'text': 'Maior benefício na headline 💎 (5)',
        'x': 880.0,
        'y': 60.0,
        'color': '#06B6D4',
      },
      {
        'id': 'conc_imaginario',
        'text': 'Instigue o imaginário 💭 (2)',
        'x': 880.0,
        'y': 100.0,
        'color': '#8B5CF6',
      },

      // Subtópicos de Storytelling e Landing Pages
      {
        'id': 'sub_flashback',
        'text': 'Flashback contextual 💭 (3)',
        'x': 600.0,
        'y': 190.0,
        'color': '#3B82F6',
      },
      {
        'id': 'sub_eventos',
        'text': 'Eventos Significativos 🧭 (7)',
        'x': 600.0,
        'y': 240.0,
        'color': '#F59E0B',
      },
      {
        'id': 'sub_estrutura_lp',
        'text': 'Estrutura LP 📄 (86)',
        'x': 600.0,
        'y': 290.0,
        'color': '#F97316',
      },
      {
        'id': 'sub_upsell',
        'text': 'Upsell & Downsell 🚀 (30)',
        'x': 600.0,
        'y': 340.0,
        'color': '#10B981',
      },
    ],
    'edges': [
      // Conexões da raiz
      {'from': 'root', 'to': 'top_mente'},
      {'from': 'root', 'to': 'top_avatar'},
      {'from': 'root', 'to': 'top_ofertas'},
      {'from': 'root', 'to': 'top_copy'},
      {'from': 'root', 'to': 'top_storytelling'},
      {'from': 'root', 'to': 'top_lps'},
      {'from': 'root', 'to': 'top_conteudo'},
      {'from': 'root', 'to': 'top_growth'},

      // Copy -> Subtópicos
      {'from': 'top_copy', 'to': 'sub_persuasao'},
      {'from': 'top_copy', 'to': 'sub_promessas'},
      {'from': 'top_copy', 'to': 'sub_bigidea'},
      {'from': 'top_copy', 'to': 'sub_dor_solucao'},
      {'from': 'top_copy', 'to': 'sub_mecanismo'},

      // Persuasão -> Conceitos Nível 4
      {'from': 'sub_persuasao', 'to': 'conc_atencao'},
      {'from': 'sub_persuasao', 'to': 'conc_emocao'},
      {'from': 'sub_persuasao', 'to': 'conc_topofmind'},
      {'from': 'sub_persuasao', 'to': 'conc_palavras'},
      {'from': 'sub_persuasao', 'to': 'conc_5pilares'},
      {'from': 'sub_persuasao', 'to': 'conc_comunicacao'},
      {'from': 'sub_persuasao', 'to': 'conc_bombardeio'},
      {'from': 'sub_persuasao', 'to': 'conc_headline'},
      {'from': 'sub_persuasao', 'to': 'conc_imaginario'},

      // Storytelling -> Subtópicos
      {'from': 'top_storytelling', 'to': 'sub_flashback'},
      {'from': 'top_storytelling', 'to': 'sub_eventos'},

      // Landing Pages -> Subtópicos
      {'from': 'top_lps', 'to': 'sub_estrutura_lp'},
      {'from': 'top_lps', 'to': 'sub_upsell'},
    ],
  };
}

/// Retorna o template de Sketch para "Ciclo Exponencial de Ganhos" (Loop de feedback)
/// com estética inspirada no Sketchwow e metodologia "O Gap e o Ganho" (Dan Sullivan).
Map<String, dynamic> gerarTemplateSketchCicloGanhos({
  String titulo = 'Ciclo Exponencial de Ganhos',
}) {
  return {
    'background': {'type': 'sketch_dots'},
    'tools': {'layout': 'free'},
    'nodes': [
      // Ilustração / Gráfico Central de Crescimento
      {
        'id': 'ciclo_centro',
        'text': '📈 Crescimento Exponencial\n@GURISONHADOR',
        'x': 0.0,
        'y': 0.0,
        'color': '#10B981',
        'isRoot': true,
        'bold': true,
      },
      // Topo: Começa a pensar em ganhos
      {
        'id': 'ciclo_1',
        'text': 'COMEÇA A PENSAR EM GANHOS',
        'x': 0.0,
        'y': -240.0,
        'color': '#FACC15',
        'bold': true,
      },
      // Direita: Enxerga cada vez mais ganhos
      {
        'id': 'ciclo_2',
        'text': 'ENXERGA CADA VEZ MAIS GANHOS',
        'x': 340.0,
        'y': 0.0,
        'color': '#FACC15',
        'bold': true,
      },
      // Base: Cria cada vez mais ganhos
      {
        'id': 'ciclo_3',
        'text': 'CRIA CADA VEZ MAIS GANHOS',
        'x': 0.0,
        'y': 240.0,
        'color': '#FACC15',
        'bold': true,
      },
      // Esquerda: Mais feliz e livre será
      {
        'id': 'ciclo_4',
        'text': 'MAIS FELIZ E LIVRE SERÁ',
        'x': -340.0,
        'y': 0.0,
        'color': '#FACC15',
        'bold': true,
      },
    ],
    'edges': [
      {'from': 'ciclo_1', 'to': 'ciclo_2', 'label': 'Expansão da Percepção'},
      {'from': 'ciclo_2', 'to': 'ciclo_3', 'label': 'Ação & Criação'},
      {'from': 'ciclo_3', 'to': 'ciclo_4', 'label': 'Conquista & Liberdade'},
      {'from': 'ciclo_4', 'to': 'ciclo_1', 'label': 'Retroalimentação'},
      {'from': 'ciclo_centro', 'to': 'ciclo_1'},
      {'from': 'ciclo_centro', 'to': 'ciclo_2'},
      {'from': 'ciclo_centro', 'to': 'ciclo_3'},
      {'from': 'ciclo_centro', 'to': 'ciclo_4'},
    ],
  };
}

/// Retorna o template de Sketch para "A Lacuna (The Gap & Gain)"
/// demonstrando visualmente o Ideal inatingível vs o Progresso conquistado.
Map<String, dynamic> gerarTemplateSketchLacuna({
  String titulo = 'A Lacuna (The Gap & Gain)',
}) {
  return {
    'background': {'type': 'sketch_dots'},
    'tools': {'layout': 'free'},
    'nodes': [
      // Eixo Vertical de Progresso
      {
        'id': 'lacuna_inicio',
        'text': 'INÍCIO (Ponto de Partida)',
        'x': -280.0,
        'y': 180.0,
        'color': '#FDA4AF',
        'isRoot': true,
        'bold': true,
      },
      {
        'id': 'lacuna_conquistado',
        'text': 'CONQUISTADO (Progresso Real)',
        'x': -280.0,
        'y': -20.0,
        'color': '#FDA4AF',
        'bold': true,
      },
      {
        'id': 'lacuna_ideal',
        'text': 'IDEAL (Futuro Inatingível)',
        'x': -280.0,
        'y': -240.0,
        'color': '#FDA4AF',
        'bold': true,
      },

      // Dores da Lacuna
      {
        'id': 'dor_falha',
        'text': '⚠️ FOCO NA FALHA',
        'x': 60.0,
        'y': -120.0,
        'color': '#F43F5E',
      },
      {
        'id': 'dor_frustracao',
        'text': '😫 FRUSTRAÇÃO',
        'x': 60.0,
        'y': -60.0,
        'color': '#F43F5E',
      },
      {
        'id': 'dor_autocobranca',
        'text': '⛓️ AUTOCOBRANÇA',
        'x': 60.0,
        'y': 0.0,
        'color': '#F43F5E',
      },
      {
        'id': 'dor_desmotivacao',
        'text': '📉 DESMOTIVAÇÃO',
        'x': 60.0,
        'y': 60.0,
        'color': '#F43F5E',
      },
      {
        'id': 'dor_autoestima',
        'text': '💔 BAIXA AUTO-ESTIMA',
        'x': 60.0,
        'y': 120.0,
        'color': '#F43F5E',
      },

      // Mindset & Mundo Externo
      {
        'id': 'mindset_externo',
        'text': '👥 MUNDO EXTERNO\nExpectativas dos Outros',
        'x': 380.0,
        'y': -180.0,
        'color': '#F59E0B',
      },
      {
        'id': 'mindset_interno',
        'text': '🧠 SEU MINDSET\nFoco no Ganho Real',
        'x': 380.0,
        'y': -20.0,
        'color': '#FACC15',
        'bold': true,
      },
    ],
    'edges': [
      {'from': 'lacuna_inicio', 'to': 'lacuna_conquistado', 'label': 'Mensura Progresso (O Ganho)'},
      {'from': 'lacuna_conquistado', 'to': 'lacuna_ideal', 'label': 'A Lacuna (Gera Ilusão)'},
      {'from': 'lacuna_inicio', 'to': 'lacuna_ideal', 'label': 'Visualiza'},
      {'from': 'mindset_externo', 'to': 'mindset_interno', 'label': 'Pressão Social'},
      {'from': 'mindset_externo', 'to': 'lacuna_ideal', 'label': 'Comparações'},
      {'from': 'lacuna_conquistado', 'to': 'dor_falha'},
      {'from': 'dor_falha', 'to': 'dor_frustracao'},
      {'from': 'dor_frustracao', 'to': 'dor_autocobranca'},
      {'from': 'dor_autocobranca', 'to': 'dor_desmotivacao'},
      {'from': 'dor_desmotivacao', 'to': 'dor_autoestima'},
    ],
  };
}

/// Retorna o template oficial de "Fluxograma PCLR" (Processo & Banco de Dados)
/// combinando Cilindro (Banco de dados), Retângulos (Etapas),
/// Retângulos Arredondados (Sub-etapas) e Círculos (Camadas).
Map<String, dynamic> gerarTemplateFluxogramaPCLR({
  String titulo = 'Fluxograma PCLR — Pipeline de Processo',
}) {
  return {
    'tools': {'mode': 'flowchart', 'showArrows': true, 'showLegend': true},
    'nodes': [
      // 🛢️ BANCO DE DADOS (Cilindro)
      {
        'id': 'db_pclr',
        'text': '🛢️ BANCO DE DADOS\nRepositório PCLR',
        'x': 0.0,
        'y': -220.0,
        'color': '#3B82F6',
        'shape': 'cylinder',
        'isRoot': true,
        'bold': true,
      },
      // ⭕ CAMADAS DE ORGANIZAÇÃO (Círculos)
      {
        'id': 'camada_coleta',
        'text': '⭕ Camada 1\nColeta de Dados',
        'x': -380.0,
        'y': -60.0,
        'color': '#06B6D4',
        'shape': 'circle',
        'bold': true,
      },
      {
        'id': 'camada_processamento',
        'text': '⭕ Camada 2\nProcessamento',
        'x': 0.0,
        'y': -60.0,
        'color': '#8B5CF6',
        'shape': 'circle',
        'bold': true,
      },
      {
        'id': 'camada_distribuicao',
        'text': '⭕ Camada 3\nDistribuição',
        'x': 380.0,
        'y': -60.0,
        'color': '#10B981',
        'shape': 'circle',
        'bold': true,
      },
      // ▭ ETAPAS DO PROCESSO (Retângulos)
      {
        'id': 'etapa_input',
        'text': '▭ Etapa 1: Entrada / Captura',
        'x': -380.0,
        'y': 120.0,
        'color': '#0284C7',
        'shape': 'rectangle',
        'bold': true,
      },
      {
        'id': 'etapa_transform',
        'text': '▭ Etapa 2: Transformação / Regras',
        'x': 0.0,
        'y': 120.0,
        'color': '#7C3AED',
        'shape': 'rectangle',
        'bold': true,
      },
      {
        'id': 'etapa_output',
        'text': '▭ Etapa 3: Saída / Entrega',
        'x': 380.0,
        'y': 120.0,
        'color': '#059669',
        'shape': 'rectangle',
        'bold': true,
      },
      // ▢ SUB-ETAPAS (Retângulos Arredondados)
      {
        'id': 'sub_validacao',
        'text': '▢ Validação de Schema',
        'x': -380.0,
        'y': 240.0,
        'color': '#38BDF8',
        'shape': 'rounded',
      },
      {
        'id': 'sub_enriquecimento',
        'text': '▢ Enriquecimento de Dados',
        'x': 0.0,
        'y': 240.0,
        'color': '#A78BFA',
        'shape': 'rounded',
      },
      {
        'id': 'sub_notificacao',
        'text': '▢ Gatilhos & Notificações',
        'x': 380.0,
        'y': 240.0,
        'color': '#34D399',
        'shape': 'rounded',
      },
      // 🟧 MATRIZ / CHECKLIST (Quadrado)
      {
        'id': 'matriz_qualidade',
        'text': '🟧 Checklist de Validação',
        'x': 600.0,
        'y': 120.0,
        'color': '#F97316',
        'shape': 'square',
      },
    ],
    'edges': [
      // Fluxo sequencial das etapas
      {'from': 'etapa_input', 'to': 'etapa_transform', 'label': 'Payload Normalizado', 'arrow': true},
      {'from': 'etapa_transform', 'to': 'etapa_output', 'label': 'Resultado Processado', 'arrow': true},
      // Conexões com banco de dados
      {'from': 'db_pclr', 'to': 'camada_processamento', 'label': 'Schemas & Tabelas', 'arrow': true},
      // Conexões de camadas para etapas
      {'from': 'camada_coleta', 'to': 'etapa_input', 'label': 'Ingestão', 'arrow': true},
      {'from': 'camada_processamento', 'to': 'etapa_transform', 'label': 'Execução', 'arrow': true},
      {'from': 'camada_distribuicao', 'to': 'etapa_output', 'label': 'Disponibilização', 'arrow': true},
      // Conexões de etapas para sub-etapas
      {'from': 'etapa_input', 'to': 'sub_validacao', 'arrow': true},
      {'from': 'etapa_transform', 'to': 'sub_enriquecimento', 'arrow': true},
      {'from': 'etapa_output', 'to': 'sub_notificacao', 'arrow': true},
      {'from': 'etapa_output', 'to': 'matriz_qualidade', 'label': 'Auditoria', 'arrow': true},
    ],
  };
}

/// Retorna o template oficial de "Hierarquia do Aprendizado" (Tríade / Pirâmide dos 3 Níveis)
/// estruturado em triângulos e etapas ascendentes.
Map<String, dynamic> gerarTemplateTriadeAprendizado({
  String titulo = 'Hierarquia dos 3 Níveis do Aprendizado',
}) {
  return {
    'tools': {'mode': 'flowchart', 'showArrows': true, 'showLegend': true},
    'nodes': [
      // 🔺 NÍVEL 3 (Topo da Pirâmide): MAESTRIA
      {
        'id': 'nivel_3_maestria',
        'text': '🔺 NÍVEL 3: MAESTRIA\nCriação, Adaptação & Ensinar',
        'x': 0.0,
        'y': -220.0,
        'color': '#F59E0B',
        'shape': 'triangle',
        'isRoot': true,
        'bold': true,
      },
      // 🔺 NÍVEL 2 (Meio da Pirâmide): PRÁTICA & EXECUÇÃO
      {
        'id': 'nivel_2_pratica',
        'text': '🔺 NÍVEL 2: PRÁTICA\nExecução, Erros & Correções',
        'x': 0.0,
        'y': -40.0,
        'color': '#8B5CF6',
        'shape': 'triangle',
        'bold': true,
      },
      // 🔺 NÍVEL 1 (Base da Pirâmide): FUNDAMENTOS
      {
        'id': 'nivel_1_fundamentos',
        'text': '🔺 NÍVEL 1: FUNDAMENTOS\nConceitos, Teoria & Princípios',
        'x': 0.0,
        'y': 140.0,
        'color': '#10B981',
        'shape': 'triangle',
        'bold': true,
      },
      // 🟧 MATRIZES / CHECKLISTS LATERAIS
      {
        'id': 'matriz_evidencias',
        'text': '🟧 Matriz de Evidências\nChecklist de Domínio',
        'x': 340.0,
        'y': -40.0,
        'color': '#06B6D4',
        'shape': 'square',
      },
      {
        'id': 'feedback_loop',
        'text': '▢ Ciclo de Feedback\nRefinamento Contínuo',
        'x': -340.0,
        'y': -40.0,
        'color': '#EC4899',
        'shape': 'rounded',
      },
      // ⭕ CAMADA DE RETENÇÃO (Círculo)
      {
        'id': 'camada_retencao',
        'text': '⭕ Camada de Retenção\nMemória de Longo Prazo',
        'x': 340.0,
        'y': 140.0,
        'color': '#8B5CF6',
        'shape': 'circle',
      },
    ],
    'edges': [
      {'from': 'nivel_1_fundamentos', 'to': 'nivel_2_pratica', 'label': 'Aplicação Prática', 'arrow': true},
      {'from': 'nivel_2_pratica', 'to': 'nivel_3_maestria', 'label': 'Consolidação & Maestria', 'arrow': true},
      {'from': 'nivel_2_pratica', 'to': 'matriz_evidencias', 'label': 'Mensuração', 'arrow': true},
      {'from': 'nivel_3_maestria', 'to': 'feedback_loop', 'label': 'Revisão Crítica', 'arrow': true},
      {'from': 'feedback_loop', 'to': 'nivel_1_fundamentos', 'label': 'Revisitar Princípios', 'arrow': true},
      {'from': 'nivel_1_fundamentos', 'to': 'camada_retencao', 'label': 'Fixação', 'arrow': true},
    ],
  };
}

/// Retorna o template oficial de "Brainstorming & Ideação usando Pensamento Divergente e Convergente"
/// baseado no roteiro dos 7 passos e nas 6 perguntas de ouro de conclusão lógica.
Map<String, dynamic> gerarTemplateBrainstormingIdeacao({
  String titulo = 'Brainstorming & Ideação — Divergente & Convergente',
}) {
  return {
    'tools': {
      'mode': 'brainstorming',
      'showArrows': true,
      'layout': 'tree',
    },
    'nodes': [
      // 1. Defina a Ideia / Problema / Solução Central
      {
        'id': 'ideia_central',
        'text': '💡 $titulo\n(Qual o objetivo ou desafio central?)',
        'x': 0.0,
        'y': -60.0,
        'color': '#FACC15',
        'isRoot': true,
        'bold': true,
        'bullets': [
          'Defina a ideia / problema / solução central com clareza',
          'Objetivo: gerar e testar hipóteses para atingir a meta',
        ],
      },
      // 2. Pensamento Divergente (Expansão Ampla de Ideias & Oportunidades)
      {
        'id': 'divergente_grupo',
        'text': '🌱 PENSAMENTO DIVERGENTE\nGeração de Ideias & Oportunidades',
        'x': -380.0,
        'y': -160.0,
        'color': '#38BDF8',
        'bold': true,
        'bullets': [
          'Gere inúmeras ideias sem julgamento prévio',
          'Explore canais, formatos, abordagens e ofertas',
        ],
      },
      {
        'id': 'ideia_1',
        'text': 'Ideia 1: Outreach Ativo Direto',
        'x': -660.0,
        'y': -280.0,
        'color': '#EF4444',
        'bullets': [
          '200 contatos qualificados (telefones / e-mails)',
          'Meta: 20 contatos/dia durante 10 dias úteis',
        ],
      },
      {
        'id': 'ideia_2',
        'text': 'Ideia 2: Segmentação de Nicho',
        'x': -660.0,
        'y': -160.0,
        'color': '#8B5CF6',
        'bullets': [
          'Onde os tomadores de decisão estão reunidos?',
          'Google Maps, mailings, grupos e influenciadores',
        ],
      },
      {
        'id': 'ideia_3',
        'text': 'Ideia 3: Esteira Sequencial de Conversão',
        'x': -660.0,
        'y': -40.0,
        'color': '#10B981',
        'bullets': [
          'Funil: Lista ➜ Abordagem ➜ Resposta ➜ Reunião ➜ Proposta',
        ],
      },
      {
        'id': 'ideia_4',
        'text': 'Ideia 4: Oferta com Validação Rápida',
        'x': -660.0,
        'y': 80.0,
        'color': '#F97316',
        'bullets': [
          'Reduzir fricção inicial para validar interesse em 48h',
        ],
      },
      // 3. Pensamento Convergente (Ranking da Mais para Menos Promissora 📄)
      {
        'id': 'ranking_grupo',
        'text': '📄 RANKING DE PROMISSORIDADE\n(Mais Promissora ➔ Menos Promissora)',
        'x': 380.0,
        'y': -220.0,
        'color': '#A855F7',
        'bold': true,
        'bullets': [
          'Faça o ranking da oportunidade mais promissora para a menos promissora',
        ],
      },
      {
        'id': 'rank_1',
        'text': '🥇 1ª Oportunidade: Outreach Ativo Direto',
        'x': 680.0,
        'y': -290.0,
        'color': '#EF4444',
        'bold': true,
        'bullets': [
          'Maior velocidade de teste e menor custo de entrada',
          'Prioridade máxima de execução imediata',
        ],
      },
      {
        'id': 'rank_2',
        'text': '🥈 2ª Oportunidade: Esteira Sequencial',
        'x': 680.0,
        'y': -190.0,
        'color': '#8B5CF6',
        'bullets': [
          'Garante cadência previsível após primeiros contatos',
        ],
      },
      {
        'id': 'rank_3',
        'text': '🥉 3ª Oportunidade: Segmentação de Nicho',
        'x': 680.0,
        'y': -90.0,
        'color': '#10B981',
        'bullets': [
          'Refina qualidade dos leads para a próxima rodada',
        ],
      },
      // 4, 5, 6. Testes & Registro de Resultados ✍🏻
      {
        'id': 'testes_execucao',
        'text': '✍🏻 TESTES E RESULTADOS\n(Anotação de Métricas Reais)',
        'x': 380.0,
        'y': 20.0,
        'color': '#EC4899',
        'bold': true,
        'bullets': [
          'Teste a 1ª ideia e anote os resultados',
          'Teste a 2ª ideia e anote os resultados',
          'Repita o ciclo para as melhores ideias',
        ],
      },
      {
        'id': 'teste_1',
        'text': '✍🏻 Resultado: Teste 1 (Outreach Direto)',
        'x': 680.0,
        'y': 0.0,
        'color': '#F43F5E',
        'bullets': [
          '200 contatos realizados em 10 dias',
          '34 respostas obtidas (17% de taxa)',
          '8 reuniões agendadas | 3 clientes fechados ✅',
        ],
      },
      {
        'id': 'teste_2',
        'text': '✍🏻 Resultado: Teste 2 (Esteira de Conversão)',
        'x': 680.0,
        'y': 100.0,
        'color': '#8B5CF6',
        'bullets': [
          'Script curto com pergunta de qualificação gerou +60% respostas',
          'Tempo médio da abordagem até proposta: 4 dias',
        ],
      },
      // 7. Conclusão Lógica & Padrão de Comportamento ✅
      {
        'id': 'conclusao_logica',
        'text': '✅ CONCLUSÃO LÓGICA & PADRÃO\n(Análise dos 7 Passos de Ideação)',
        'x': 0.0,
        'y': 260.0,
        'color': '#10B981',
        'bold': true,
        'bullets': [
          '1. O que deu mais certo? (Abordagens diretas e personalizadas pelo WhatsApp/telefone)',
          '2. O que pode ser melhorado? (Pré-qualificar perfil antes de disparar o contato)',
          '3. O que deu errado? (E-mails frios tiveram taxa de abertura inferior a 8%)',
          '4. Por que deu errado? (Falta de engajamento do canal no nicho testado)',
          '5. O que eu aprendi com isso? (Contato direto com prova de resultado gera fechamento rápido)',
          '6. Novas oportunidades agora? (Criar playbook escalável e treinar equipe de pré-vendas)',
        ],
      },
    ],
    'edges': [
      {'from': 'ideia_central', 'to': 'divergente_grupo', 'label': '1. Pensamento Divergente', 'arrow': true},
      {'from': 'divergente_grupo', 'to': 'ideia_1', 'arrow': true},
      {'from': 'divergente_grupo', 'to': 'ideia_2', 'arrow': true},
      {'from': 'divergente_grupo', 'to': 'ideia_3', 'arrow': true},
      {'from': 'divergente_grupo', 'to': 'ideia_4', 'arrow': true},
      {'from': 'ideia_central', 'to': 'ranking_grupo', 'label': '2. Pensamento Convergente', 'arrow': true},
      {'from': 'ranking_grupo', 'to': 'rank_1', 'arrow': true},
      {'from': 'ranking_grupo', 'to': 'rank_2', 'arrow': true},
      {'from': 'ranking_grupo', 'to': 'rank_3', 'arrow': true},
      {'from': 'ranking_grupo', 'to': 'testes_execucao', 'label': '3. Testar Ideias', 'arrow': true},
      {'from': 'testes_execucao', 'to': 'teste_1', 'arrow': true},
      {'from': 'testes_execucao', 'to': 'teste_2', 'arrow': true},
      {'from': 'testes_execucao', 'to': 'conclusao_logica', 'label': '4. Conclusão Lógica', 'arrow': true},
      {'from': 'conclusao_logica', 'to': 'ideia_central', 'label': 'Retroalimentação', 'arrow': true},
    ],
  };
}

/// Retorna o template oficial de "Máquina de Primeiros Clientes"
/// estruturado a partir da esteira de conversão e segmentação de mercado do usuário.
Map<String, dynamic> gerarTemplateMaquinaPrimeirosClientes({
  String titulo = 'Máquina de Primeiros Clientes',
}) {
  return {
    'tools': {
      'mode': 'brainstorming',
      'showArrows': true,
      'layout': 'tree',
    },
    'nodes': [
      // Nó Central
      {
        'id': 'maquina_central',
        'text': titulo,
        'x': 0.0,
        'y': 0.0,
        'color': '#8B5CF6',
        'isRoot': true,
        'bold': true,
      },
      // Ramo 1: Meta de Prospecção & Volume
      {
        'id': 'ramo_contatos',
        'text': '200 telefones / 200 emails',
        'x': 280.0,
        'y': -220.0,
        'color': '#EF4444',
        'bold': true,
      },
      {
        'id': 'ramo_cadencia',
        'text': 'Prospectar 20 por dia',
        'x': 560.0,
        'y': -220.0,
        'color': '#2563EB',
        'bold': true,
      },
      {
        'id': 'ramo_prazo',
        'text': '10 dias',
        'x': 820.0,
        'y': -220.0,
        'color': '#10B981',
        'bold': true,
      },
      // Ramo 2: Segmentação de Mercado
      {
        'id': 'ramo_nicho',
        'text': 'Ex: Clínicas odontológicas',
        'x': 280.0,
        'y': -80.0,
        'color': '#10B981',
        'bold': true,
      },
      {
        'id': 'pergunta_localizacao',
        'text': 'Onde os donos de clínica estão?',
        'x': 560.0,
        'y': -80.0,
        'color': '#F59E0B',
        'bold': true,
      },
      {
        'id': 'canal_maps',
        'text': 'Google Maps',
        'x': 840.0,
        'y': -140.0,
        'color': '#EC4899',
      },
      {
        'id': 'canal_mailings',
        'text': 'Mailings',
        'x': 840.0,
        'y': -80.0,
        'color': '#8B5CF6',
      },
      {
        'id': 'canal_grupos',
        'text': 'Grupos de Dentistas / Influenciadores',
        'x': 840.0,
        'y': -20.0,
        'color': '#06B6D4',
      },
      // Ramo 3: A Máquina (Esteira Sequencial de Conversão)
      {
        'id': 'etapa_maquina',
        'text': 'A máquina',
        'x': 280.0,
        'y': 140.0,
        'color': '#F59E0B',
        'bold': true,
      },
      {
        'id': 'etapa_lista',
        'text': 'Lista',
        'x': 480.0,
        'y': 140.0,
        'color': '#EC4899',
        'bold': true,
      },
      {
        'id': 'etapa_abordagem',
        'text': 'Abordagem',
        'x': 680.0,
        'y': 140.0,
        'color': '#8B5CF6',
        'bold': true,
      },
      {
        'id': 'etapa_resposta',
        'text': 'Resposta',
        'x': 880.0,
        'y': 140.0,
        'color': '#06B6D4',
        'bold': true,
      },
      {
        'id': 'etapa_conversa',
        'text': 'Conversa',
        'x': 1080.0,
        'y': 140.0,
        'color': '#EF4444',
        'bold': true,
      },
      {
        'id': 'etapa_reuniao',
        'text': 'Reunião',
        'x': 1280.0,
        'y': 140.0,
        'color': '#2563EB',
        'bold': true,
      },
      {
        'id': 'etapa_proposta',
        'text': 'Proposta',
        'x': 1480.0,
        'y': 140.0,
        'color': '#10B981',
        'bold': true,
      },
      // Conclusão e Padrão de Aprendizado
      {
        'id': 'conclusao_maquina',
        'text': '✅ Aprendizado & Conclusão do Teste',
        'x': -340.0,
        'y': 0.0,
        'color': '#10B981',
        'bold': true,
        'bullets': [
          'O que deu mais certo: Abordagem consultiva direta',
          'O que pode ser melhorado: Cadência de follow-up',
          'O que deu errado: Mensagens sem personalização',
          'O que aprendi: Nicho tem alto valor se abordado no canal certo',
        ],
      },
    ],
    'edges': [
      {'from': 'maquina_central', 'to': 'ramo_contatos', 'arrow': true},
      {'from': 'ramo_contatos', 'to': 'ramo_cadencia', 'arrow': true},
      {'from': 'ramo_cadencia', 'to': 'ramo_prazo', 'arrow': true},
      {'from': 'maquina_central', 'to': 'ramo_nicho', 'arrow': true},
      {'from': 'ramo_nicho', 'to': 'pergunta_localizacao', 'arrow': true},
      {'from': 'pergunta_localizacao', 'to': 'canal_maps', 'arrow': true},
      {'from': 'pergunta_localizacao', 'to': 'canal_mailings', 'arrow': true},
      {'from': 'pergunta_localizacao', 'to': 'canal_grupos', 'arrow': true},
      {'from': 'maquina_central', 'to': 'etapa_maquina', 'arrow': true},
      {'from': 'etapa_maquina', 'to': 'etapa_lista', 'arrow': true},
      {'from': 'etapa_lista', 'to': 'etapa_abordagem', 'arrow': true},
      {'from': 'etapa_abordagem', 'to': 'etapa_resposta', 'arrow': true},
      {'from': 'etapa_resposta', 'to': 'etapa_conversa', 'arrow': true},
      {'from': 'etapa_conversa', 'to': 'etapa_reuniao', 'arrow': true},
      {'from': 'etapa_reuniao', 'to': 'etapa_proposta', 'arrow': true},
      {'from': 'maquina_central', 'to': 'conclusao_maquina', 'label': 'Ciclo de Melhoria', 'arrow': true},
    ],
  };
}

/// Abre o Guia Completo do Mapa Mental Estratégico em Modal/BottomSheet
void mostrarMapaMentalEstrategicoModal(
  BuildContext context, {
  VoidCallback? onCriarTemplate,
  VoidCallback? onCriarTemplateHTC,
  VoidCallback? onCriarTemplateCicloGanhos,
  VoidCallback? onCriarTemplateLacuna,
  VoidCallback? onCriarTemplateFluxogramaPCLR,
  VoidCallback? onCriarTemplateTriade,
  VoidCallback? onCriarTemplateBrainstorming,
  VoidCallback? onCriarTemplateMaquinaClientes,
  void Function(String tipo)? onInserirNo,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ModalMapaMentalEstrategico(
      onCriarTemplate: onCriarTemplate != null
          ? () {
              Navigator.pop(ctx);
              onCriarTemplate();
            }
          : null,
      onCriarTemplateHTC: onCriarTemplateHTC != null
          ? () {
              Navigator.pop(ctx);
              onCriarTemplateHTC();
            }
          : null,
      onCriarTemplateCicloGanhos: onCriarTemplateCicloGanhos != null
          ? () {
              Navigator.pop(ctx);
              onCriarTemplateCicloGanhos();
            }
          : null,
      onCriarTemplateLacuna: onCriarTemplateLacuna != null
          ? () {
              Navigator.pop(ctx);
              onCriarTemplateLacuna();
            }
          : null,
      onCriarTemplateFluxogramaPCLR: onCriarTemplateFluxogramaPCLR != null
          ? () {
              Navigator.pop(ctx);
              onCriarTemplateFluxogramaPCLR();
            }
          : null,
      onCriarTemplateTriade: onCriarTemplateTriade != null
          ? () {
              Navigator.pop(ctx);
              onCriarTemplateTriade();
            }
          : null,
      onCriarTemplateBrainstorming: onCriarTemplateBrainstorming != null
          ? () {
              Navigator.pop(ctx);
              onCriarTemplateBrainstorming();
            }
          : null,
      onCriarTemplateMaquinaClientes: onCriarTemplateMaquinaClientes != null
          ? () {
              Navigator.pop(ctx);
              onCriarTemplateMaquinaClientes();
            }
          : null,
      onInserirNo: onInserirNo != null
          ? (tipo) {
              Navigator.pop(ctx);
              onInserirNo(tipo);
            }
          : null,
    ),
  );
}

/// Card Educacional e Prático para a Tela de Mapas Mentais do Triforce.
/// Aplica a metodologia "Mapa Mental Estratégico x Mapa Mental Comum",
/// seleção de Palavras-Chave vs Perguntas Foco, Caixa de Ideias e Alavancagem TED.
class MapaMentalEstrategicoCard extends StatefulWidget {
  final VoidCallback? onCriarTemplate;
  final VoidCallback? onCriarTemplateHTC;
  final VoidCallback? onCriarTemplateCicloGanhos;
  final VoidCallback? onCriarTemplateLacuna;
  final VoidCallback? onCriarTemplateFluxogramaPCLR;
  final VoidCallback? onCriarTemplateTriade;
  final VoidCallback? onCriarTemplateBrainstorming;
  final VoidCallback? onCriarTemplateMaquinaClientes;
  final bool expandidoInicialmente;

  const MapaMentalEstrategicoCard({
    super.key,
    this.onCriarTemplate,
    this.onCriarTemplateHTC,
    this.onCriarTemplateCicloGanhos,
    this.onCriarTemplateLacuna,
    this.onCriarTemplateFluxogramaPCLR,
    this.onCriarTemplateTriade,
    this.onCriarTemplateBrainstorming,
    this.onCriarTemplateMaquinaClientes,
    this.expandidoInicialmente = false,
  });

  @override
  State<MapaMentalEstrategicoCard> createState() =>
      _MapaMentalEstrategicoCardState();
}

class _MapaMentalEstrategicoCardState extends State<MapaMentalEstrategicoCard> {
  late bool _expandido;

  @override
  void initState() {
    super.initState();
    _expandido = widget.expandidoInicialmente;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF13151D),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _kCorOuro.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header Principal ──
          InkWell(
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(20),
              bottom: Radius.circular(_expandido ? 0 : 20),
            ),
            onTap: () => setState(() => _expandido = !_expandido),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          _kCorOuro.withValues(alpha: 0.25),
                          _kCorRoxo.withValues(alpha: 0.25),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _kCorOuro.withValues(alpha: 0.5),
                      ),
                    ),
                    child: const Text('🧠', style: TextStyle(fontSize: 22)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _kCorOuro.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: _kCorOuro.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                'METODOLOGIA TRIFORCE',
                                style: alnText(
                                  9.5,
                                  weight: FontWeight.w800,
                                  color: _kCorOuro,
                                  spacing: 0.6,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _kCorVerde.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: _kCorVerde.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                'TED ⚡',
                                style: alnText(
                                  9.5,
                                  weight: FontWeight.w800,
                                  color: _kCorVerde,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Mapa Mental Estratégico x Comum',
                          style: alnText(
                            15,
                            weight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Palavras-Chave, Perguntas Foco & Alavancagem de Recursos',
                          style: alnText(
                            12,
                            weight: FontWeight.w400,
                            color: kAlnTextSec,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    _expandido
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: Colors.white60,
                  ),
                ],
              ),
            ),
          ),

          // ── Botões de Ação Imediata ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (widget.onCriarTemplate != null)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _kCorOuro,
                      foregroundColor: const Color(0xFF1E1700),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: widget.onCriarTemplate,
                    icon: const Icon(Icons.flash_on, size: 16),
                    label: Text(
                      '⚡ Template Estratégico (TED)',
                      style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF1E1700)),
                    ),
                  ),
                if (widget.onCriarTemplateHTC != null)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _kCorRoxo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: widget.onCriarTemplateHTC,
                    icon: const Icon(Icons.school, size: 16),
                    label: Text(
                      '📚 Guia HTC (Manual de Conversão)',
                      style: alnText(12, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => mostrarMapaMentalEstrategicoModal(
                    context,
                    onCriarTemplate: widget.onCriarTemplate,
                    onCriarTemplateHTC: widget.onCriarTemplateHTC,
                    onCriarTemplateCicloGanhos: widget.onCriarTemplateCicloGanhos,
                    onCriarTemplateLacuna: widget.onCriarTemplateLacuna,
                    onCriarTemplateFluxogramaPCLR: widget.onCriarTemplateFluxogramaPCLR,
                    onCriarTemplateTriade: widget.onCriarTemplateTriade,
                    onCriarTemplateBrainstorming: widget.onCriarTemplateBrainstorming,
                    onCriarTemplateMaquinaClientes: widget.onCriarTemplateMaquinaClientes,
                  ),
                  icon: const Icon(Icons.fullscreen, size: 16),
                  label: Text(
                    'Ver Guia Completo',
                    style: alnText(12, weight: FontWeight.w600, color: Colors.white70),
                  ),
                ),
              ],
            ),
          ),

          // ── Conteúdo Expandido ──
          if (_expandido) ...[
            const Divider(color: Colors.white12, height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: ConteudoGuiaMapaEstrategico(
                onCriarTemplate: widget.onCriarTemplate,
                onCriarTemplateHTC: widget.onCriarTemplateHTC,
                onCriarTemplateCicloGanhos: widget.onCriarTemplateCicloGanhos,
                onCriarTemplateLacuna: widget.onCriarTemplateLacuna,
                onCriarTemplateFluxogramaPCLR: widget.onCriarTemplateFluxogramaPCLR,
                onCriarTemplateTriade: widget.onCriarTemplateTriade,
                onCriarTemplateBrainstorming: widget.onCriarTemplateBrainstorming,
                onCriarTemplateMaquinaClientes: widget.onCriarTemplateMaquinaClientes,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Conteúdo compartilhado entre o Card recolhível e o Modal completo.
class ConteudoGuiaMapaEstrategico extends StatelessWidget {
  final VoidCallback? onCriarTemplate;
  final VoidCallback? onCriarTemplateHTC;
  final VoidCallback? onCriarTemplateCicloGanhos;
  final VoidCallback? onCriarTemplateLacuna;
  final VoidCallback? onCriarTemplateFluxogramaPCLR;
  final VoidCallback? onCriarTemplateTriade;
  final VoidCallback? onCriarTemplateBrainstorming;
  final VoidCallback? onCriarTemplateMaquinaClientes;

  const ConteudoGuiaMapaEstrategico({
    super.key,
    this.onCriarTemplate,
    this.onCriarTemplateHTC,
    this.onCriarTemplateCicloGanhos,
    this.onCriarTemplateLacuna,
    this.onCriarTemplateFluxogramaPCLR,
    this.onCriarTemplateTriade,
    this.onCriarTemplateBrainstorming,
    this.onCriarTemplateMaquinaClientes,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── 0. Lembre-se (As 2 Leis do MME) ──
        _buildLembreteLeisMme(),
        const SizedBox(height: 16),

        // ── 1. Estratégico x Comum (Tabela Comparativa) ──
        _buildComparativo(context),
        const SizedBox(height: 20),

        // ── 2. Conceitos: Palavra-Chave x Pergunta Foco ──
        _buildConceitosChave(),
        const SizedBox(height: 16),

        // ── 3. Aside 1: Caixa de Ideias e Palavras-Chave ──
        _buildAsideCaixaIdeias(),
        const SizedBox(height: 16),

        // ── 4. Aside 2: Estrutura com Perguntas Foco & Alavancagem TED ──
        _buildAsidePerguntasFoco(),
        const SizedBox(height: 20),

        // ── 5. Tipos de MMEs — Guia de Estudo HTC ──
        _buildTiposMmeGuiaEstudo(context),
        const SizedBox(height: 20),

        // ── 6. Hierarquia de Nível 5 + Preview do Manual de Conversão ──
        _buildHierarquiaNivel5(context),
        const SizedBox(height: 20),

        // ── 7. Tipos de MMEs — 2. Desenhos e Sketches (Conceitos Visuais) ──
        _buildTiposMmeSketches(context),
        const SizedBox(height: 20),

        // ── 8. Tipos de MMEs — 3. Fluxogramas (Interconexões Sequenciais) ──
        _buildTiposMmeFluxogramas(context),
        const SizedBox(height: 20),

        // ── 9. Tipos de MMEs — 4. Brainstorming / Ideação (Divergente & Convergente) ──
        _buildTiposMmeBrainstorming(context),
      ],
    );
  }

  Widget _buildComparativo(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 680;

    final cardEstrategico = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1E16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kCorVerde.withValues(alpha: 0.4), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🟢', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Estratégico',
                  overflow: TextOverflow.ellipsis,
                  style: alnText(15, weight: FontWeight.w800, color: _kCorVerde),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _kCorVerde.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'ALAVANCAGEM TED',
                  style: alnText(9, weight: FontWeight.w800, color: _kCorVerde),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _itemLista(
            icone: Icons.check_circle_rounded,
            corIcone: _kCorVerde,
            titulo: 'Escolha estratégica do tópico central',
            subtitulo: 'Intenção e clareza sobre o objetivo central do sistema.',
          ),
          _itemLista(
            icone: Icons.check_circle_rounded,
            corIcone: _kCorVerde,
            titulo: 'Palavras-chave e perguntas foco estratégicas',
            subtitulo: 'Catalisadores que geram associações e direcionam a mente.',
          ),
          _itemLista(
            icone: Icons.check_circle_rounded,
            corIcone: _kCorVerde,
            titulo: 'Otimiza o uso de Tempo, Energia ou Dinheiro',
            subtitulo: 'Cada ramo busca alavancar recursos vitais e eliminar desperdícios.',
          ),
          _itemLista(
            icone: Icons.check_circle_rounded,
            corIcone: _kCorVerde,
            titulo: 'Hierarquia muito bem estruturada e clara',
            subtitulo: 'Níveis organizados que partem do macro ao micro acionável.',
          ),
        ],
      ),
    );

    final cardComum = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1214),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kCorVermelho.withValues(alpha: 0.35), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🔴', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Comum',
                  overflow: TextOverflow.ellipsis,
                  style: alnText(15, weight: FontWeight.w800, color: _kCorVermelho),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _kCorVermelho.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'DISPERSÃO',
                  style: alnText(9, weight: FontWeight.w800, color: _kCorVermelho),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _itemLista(
            icone: Icons.cancel_rounded,
            corIcone: _kCorVermelho,
            titulo: 'Escolhas aleatórias',
            subtitulo: 'Tópicos soltos sem conexão com um objetivo claro.',
          ),
          _itemLista(
            icone: Icons.cancel_rounded,
            corIcone: _kCorVermelho,
            titulo: 'Não sabe criar palavras-chave e perguntas foco',
            subtitulo: 'Textos prolixos que poluem o mapa e geram confusão.',
          ),
          _itemLista(
            icone: Icons.cancel_rounded,
            corIcone: _kCorVermelho,
            titulo: 'Não se preocupa em otimizar recursos',
            subtitulo: 'Gasta tempo e energia sem gerar retorno prático ou clareza.',
          ),
          _itemLista(
            icone: Icons.cancel_rounded,
            corIcone: _kCorVermelho,
            titulo: 'Nem sabe criar hierarquia',
            subtitulo: 'Teia desordenada que não indica próximos passos concretos.',
          ),
        ],
      ),
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: cardEstrategico),
          const SizedBox(width: 14),
          Expanded(child: cardComum),
        ],
      );
    }

    return Column(
      children: [
        cardEstrategico,
        const SizedBox(height: 12),
        cardComum,
      ],
    );
  }

  Widget _buildConceitosChave() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _kCorOuro.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('🎯', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Escolhendo Palavras-Chave e Perguntas / Afirmações Foco',
                  style: alnText(14.5, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white10, height: 1),
          const SizedBox(height: 12),

          // Palavra Chave
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1A11),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCorOuro.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🏷️', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Palavra-Chave',
                        style: alnText(13.5, weight: FontWeight.w800, color: _kCorOuro),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'É uma palavra associada ao tópico central do mapa mental e que também consegue me gerar diversas novas associações.',
                        style: alnText(12.5, color: Colors.white70).copyWith(height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Perguntas ou Afirmações Foco
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF191325),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCorRoxo.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💬', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Perguntas ou Afirmações Foco',
                        style: alnText(13.5, weight: FontWeight.w800, color: _kCorRoxo),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'São sentenças estratégicas que me fazem pensar em um problema ou uma solução específica.',
                        style: alnText(12.5, color: Colors.white70).copyWith(height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Aside 1: Caixa de Ideias e Palavras-Chave
  Widget _buildAsideCaixaIdeias() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C180E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kCorOuro.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorOuro.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('🏷️', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Vamos analisar novamente a caixa de ideias prestando atenção nas palavras chave',
                  style: alnText(13.5, weight: FontWeight.w800, color: _kCorOuro),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          _itemExemplo(
            emoji: '📚',
            textoNegrito: 'Nome dos temas',
            textoNormal:
                ' que eu quero falar nos conteúdos me geram inúmeras associações. Só a palavra ',
            destaque: 'livro',
            textoFinal:
                ' abre pelo menos um leque de 200 opções (total de livros que li).',
          ),
          const SizedBox(height: 8),
          _itemExemplo(
            emoji: '💡',
            textoNegrito: 'Conceitos',
            textoNormal:
                ' também abre um leque imenso, tendo em vista que em cada livro eu aprendo de ',
            destaque: '5 a 10 conceitos',
            textoFinal:
                ', fora os vídeos que vejo diariamente no TikTok.',
          ),
          const SizedBox(height: 14),

          // Mini Diagrama Visual de Associação
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white10),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _nodoVisual('Tema do Conteúdo', _kCorOuro),
                const Icon(Icons.arrow_forward, size: 14, color: Colors.white38),
                _nodoVisual('Palavra-Chave: Livro', Colors.amber),
                const Icon(Icons.arrow_forward, size: 14, color: Colors.white38),
                _nodoVisual('200+ Livros Lidos', _kCorCiano),
                const Icon(Icons.arrow_forward, size: 14, color: Colors.white38),
                _nodoVisual('5-10 Conceitos/Livro', _kCorVerde),
                const Icon(Icons.arrow_forward, size: 14, color: Colors.white38),
                _nodoVisual('Dezenas de Ideias Prontas', _kCorRoxo),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Aside 2: Estrutura com Perguntas Foco & Alavancagem TED
  Widget _buildAsidePerguntasFoco() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131520),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kCorCiano.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorCiano.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('💬', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Agora vamos analisar um exemplo de estrutura usando perguntas/afirmações foco',
                  style: alnText(13.5, weight: FontWeight.w800, color: _kCorCiano),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          _itemExemplo(
            emoji: '🎯',
            textoNegrito: 'Clareza do Cliente dos Sonhos: ',
            textoNormal:
                'Perceba que a partir de perguntas e afirmações foco eu consigo cada vez mais ter clareza sobre meu cliente dos sonhos e criar melhores soluções pra ele ',
            destaque: '(alavancagem de tempo, energia e dinheiro)',
            textoFinal: '.',
          ),
          const SizedBox(height: 8),
          _itemExemplo(
            emoji: '⭐',
            textoNegrito: 'Confiança e Efeito Rede: ',
            textoNormal:
                'E ao criar melhores soluções eu gero um alto grau de confiança e satisfação que atrai mais fãs através de indicações ',
            destaque: '(alavancagem de tempo, energia e dinheiro)',
            textoFinal: '.',
          ),
          const SizedBox(height: 14),

          // Mini Cascata Visual de Alavancagem TED
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white10),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _nodoVisual('💬 Pergunta Foco', _kCorRoxo),
                const Icon(Icons.arrow_forward, size: 14, color: Colors.white38),
                _nodoVisual('Cliente dos Sonhos', _kCorCiano),
                const Icon(Icons.arrow_forward, size: 14, color: Colors.white38),
                _nodoVisual('Soluções Precisas', _kCorOuro),
                const Icon(Icons.arrow_forward, size: 14, color: Colors.white38),
                _nodoVisual('Fãs & Indicações', _kCorVerde),
                const Icon(Icons.arrow_forward, size: 14, color: Colors.white38),
                _nodoVisual('⚡ Alavancagem TED', _kCorVerde),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ── 0. Lembre-se (As 2 Leis do MME) ──
  Widget _buildLembreteLeisMme() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF261E0A),
            Color(0xFF171308),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _kCorOuro.withValues(alpha: 0.65),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: _kCorOuro.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorOuro.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _kCorOuro.withValues(alpha: 0.4)),
                ),
                child: const Text('⚠️', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'LEMBRE-SE',
                          style: alnText(
                            15,
                            weight: FontWeight.w900,
                            color: _kCorOuro,
                            spacing: 1.0,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _kCorOuro.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'LEIS DO MME',
                            style: alnText(
                              9,
                              weight: FontWeight.w800,
                              color: _kCorOuro,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Os dois princípios inegociáveis de qualquer Mapa Mental Estratégico',
                      style: alnText(11.5, color: Colors.white60),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          // Lei 1: Alavancar TED
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCorVerde.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _kCorVerde.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('⚡', style: TextStyle(fontSize: 16)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: alnText(12.5, color: Colors.white).copyWith(height: 1.45),
                      children: [
                        const TextSpan(text: 'Todo mapa mental estratégico (MME) terá o '),
                        TextSpan(
                          text: 'objetivo de alavancar',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _kCorVerde,
                            decoration: TextDecoration.underline,
                            decorationColor: _kCorVerde,
                          ),
                        ),
                        const TextSpan(
                          text: ' um ou mais recursos vitais ',
                        ),
                        TextSpan(
                          text: 'TED (tempo, energia e dinheiro)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _kCorOuro,
                          ),
                        ),
                        const TextSpan(text: '.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Lei 2: Absoluta Clareza
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCorCiano.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: _kCorCiano.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('🎯', style: TextStyle(fontSize: 16)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: alnText(12.5, color: Colors.white).copyWith(height: 1.45),
                      children: [
                        const TextSpan(text: 'Todo mapa mental estratégico (MME) usará '),
                        TextSpan(
                          text: 'perguntas ou afirmações foco',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _kCorRoxo,
                          ),
                        ),
                        const TextSpan(text: ' ou '),
                        TextSpan(
                          text: 'palavras chave estratégicas',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _kCorOuro,
                          ),
                        ),
                        const TextSpan(text: ' para '),
                        TextSpan(
                          text: 'obter absoluta clareza',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _kCorCiano,
                            decoration: TextDecoration.underline,
                            decorationColor: _kCorCiano,
                          ),
                        ),
                        const TextSpan(text: ' sobre algum assunto.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ── 5. Tipos de MMEs — Guia de Estudo para Consulta (HTC) ──
  Widget _buildTiposMmeGuiaEstudo(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101624),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _kCorCiano.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorCiano.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('🔍', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tipos de MMEs',
                      style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      'Guia de Estudo para consulta (Metodologia HTC)',
                      style: alnText(12, color: _kCorCiano, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _kCorCiano.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _kCorCiano.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'PADRÃO OURO',
                  style: alnText(9, weight: FontWeight.w800, color: _kCorCiano),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          Text(
            'Tipo mais comum de mapa mental, onde:',
            style: alnText(13, weight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 8),

          _itemLista(
            icone: Icons.radio_button_checked,
            corIcone: _kCorOuro,
            titulo: 'O tópico central será a área principal de estudo;',
            subtitulo: 'A habilidade central ou campo de conhecimento macro a ser explorado.',
          ),
          _itemLista(
            icone: Icons.radio_button_checked,
            corIcone: _kCorCiano,
            titulo: 'Os tópicos principais serão os temas mais importantes dessa área;',
            subtitulo: 'Tudo o que constrói, apoia e dá sustentação à habilidade principal.',
          ),
          _itemLista(
            icone: Icons.radio_button_checked,
            corIcone: _kCorRoxo,
            titulo: 'E os subtópicos serão os principais conceitos;',
            subtitulo: 'Pilares práticos e conceitos acionáveis detalhados com informações e métricas.',
          ),

          const SizedBox(height: 14),

          // Fórmula HTC em Destaque Visual
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFF1E162D),
                  Color(0xFF111726),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kCorRoxo.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('🚀', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 8),
                    Text(
                      'FÓRMULA HTC',
                      style: alnText(12, weight: FontWeight.w800, color: _kCorOuro, spacing: 0.8),
                    ),
                    const Spacer(),
                    Text(
                      'Habilidade ➜ Tópicos ➜ Conceitos',
                      style: alnText(11, color: Colors.white60),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _nodoVisual('💎 Habilidade Valiosa', _kCorOuro),
                    const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white54),
                    _nodoVisual('📚 Tópicos Centrais', _kCorCiano),
                    const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white54),
                    _nodoVisual('💡 Conceitos Acionáveis', _kCorVerde),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ── 6. Hierarquia de Nível 5 + Preview do Manual de Conversão ──
  Widget _buildHierarquiaNivel5(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF12141F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _kCorRoxo.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kCorRoxo.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('📊', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hierarquia de nível 5',
                      style: alnText(15.5, weight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      'Aprofundamento estruturado para máxima retenção e aplicação prática',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          // 5 Níveis com badges
          _buildItemNivel(
            nivel: '1',
            cor: _kCorOuro,
            titulo: 'Tópico Central',
            exemplo: 'Conversão;',
            descricao: 'A área principal / habilidade valiosa que você deseja dominar.',
          ),
          _buildItemNivel(
            nivel: '2',
            cor: _kCorCiano,
            titulo: 'Tópicos Centrais',
            exemplo: 'Tudo que ajuda na conversão;',
            descricao: 'Mente Humana, Ofertas, Copy, Landing Pages, Growth, Conteúdo...',
          ),
          _buildItemNivel(
            nivel: '3',
            cor: _kCorRoxo,
            titulo: 'Subtópicos',
            exemplo: 'Pilares importantes de cada habilidade;',
            descricao: 'Persuasão, Promessas, Big Idea, Dor-Solução, Mecanismo Único...',
          ),
          _buildItemNivel(
            nivel: '4',
            cor: _kCorVerde,
            titulo: 'Conceitos',
            exemplo: 'Ideias aplicáveis que geram conversão;',
            descricao: 'Chame Atenção, Emoção, Top of Mind, 5 Palavras Persuasivas, Benefícios...',
          ),
          _buildItemNivel(
            nivel: '5',
            cor: const Color(0xFFF97316),
            titulo: 'Informações',
            exemplo: 'Informações sobre os conceitos;',
            descricao: 'Métricas, exemplos, contadores numéricos (ex: 236, 52, 199, 12) e anotações.',
          ),

          const SizedBox(height: 16),

          // Preview Visual da Árvore do Manual de Conversão
          _buildManualConversaoPreview(context),
        ],
      ),
    );
  }

  static Widget _buildItemNivel({
    required String nivel,
    required Color cor,
    required String titulo,
    required String exemplo,
    required String descricao,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cor.withValues(alpha: 0.25)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: cor.withValues(alpha: 0.2),
                shape: BoxShape.circle,
                border: Border.all(color: cor.withValues(alpha: 0.5)),
              ),
              child: Text(
                nivel,
                style: alnText(11.5, weight: FontWeight.w900, color: cor),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      style: alnText(12.5, color: Colors.white),
                      children: [
                        TextSpan(
                          text: '$titulo: ',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: cor,
                          ),
                        ),
                        TextSpan(
                          text: exemplo,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    descricao,
                    style: alnText(11, color: Colors.white60).copyWith(height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Preview interativo e visual reproduzindo fielmente a imagem do "Manual de Conversão 💰"
  Widget _buildManualConversaoPreview(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0F16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kCorRoxo.withValues(alpha: 0.5), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('🗺️', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'EXEMPLO PRÁTICO: MANUAL DE CONVERSÃO 💰',
                  style: alnText(11.5, weight: FontWeight.w900, color: _kCorOuro, spacing: 0.6),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _kCorRoxo.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '5 NÍVEIS',
                  style: alnText(9, weight: FontWeight.w800, color: _kCorRoxo),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Visualização em árvore da metodologia aplicada à habilidade de conversão:',
            style: alnText(11, color: Colors.white60),
          ),
          const SizedBox(height: 14),

          // Nó Raiz Central
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.2),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Text(
                'Manual de Conversão 💰',
                style: alnText(
                  13,
                  weight: FontWeight.w900,
                  color: const Color(0xFF13151D),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Ramos principais (Nível 2 e além)
          _ramoPreview(
            titulo: 'Mente Humana 🧠',
            badge: '236',
            cor: const Color(0xFF8B5CF6),
          ),
          _ramoPreview(
            titulo: 'Jornada do Avatar 👥',
            badge: '52',
            cor: const Color(0xFFEAB308),
          ),
          _ramoPreview(
            titulo: 'Ofertas 💎',
            badge: '199',
            cor: const Color(0xFF06B6D4),
          ),

          // Ramo Copy com Subtópicos e Conceitos
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFD946EF).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFD946EF).withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD946EF),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Copy 💰',
                      style: alnText(
                        12.5,
                        weight: FontWeight.w800,
                        color: const Color(0xFFD946EF),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _badgePill('Nível 2', const Color(0xFFD946EF)),
                  ],
                ),
                const SizedBox(height: 8),

                // Subtópico Persuasão com seus 9 conceitos
                Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.subdirectory_arrow_right,
                              size: 14, color: Color(0xFFD946EF)),
                          const SizedBox(width: 4),
                          Text(
                            'Persuasão 📢',
                            style: alnText(12,
                                weight: FontWeight.w700,
                                color: Colors.white),
                          ),
                          const SizedBox(width: 6),
                          _badgePill('Nível 3', Colors.white70),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Conceitos (Nível 4 com badges numéricos)
                      Padding(
                        padding: const EdgeInsets.only(left: 18),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _conceitoChip('Chame Atenção 👀', '12', const Color(0xFFD946EF)),
                            _conceitoChip('Emoção ❤️', '8', const Color(0xFFEF4444)),
                            _conceitoChip('Memória "Top Of Mind" 💭', '9', const Color(0xFF8B5CF6)),
                            _conceitoChip('5 palavras persuasivas 💬', '10', const Color(0xFF06B6D4)),
                            _conceitoChip('5 Pilares da Persuasão 🧠', '19', const Color(0xFFD946EF)),
                            _conceitoChip('Comunicação Clara e Simples 💬', '7', const Color(0xFF10B981)),
                            _conceitoChip('Bombardeio com benefícios 😍', '2', const Color(0xFFF59E0B)),
                            _conceitoChip('Headline com benefício 💎', '5', const Color(0xFF06B6D4)),
                            _conceitoChip('Instigue o imaginário 💭', '2', const Color(0xFF8B5CF6)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Outros subtópicos de Copy
                Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _conceitoChip('Promessas 💎', '69', const Color(0xFF06B6D4)),
                      _conceitoChip('Big Idea 💡', '27', const Color(0xFFFBBF24)),
                      _conceitoChip('Dor-Solução 💊', '11', const Color(0xFFEF4444)),
                      _conceitoChip('Mecanismo Único 💎', '8', const Color(0xFF06B6D4)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          _ramoPreview(
            titulo: 'Storytelling 💭 (Flashback 3, Eventos 7)',
            badge: '10',
            cor: const Color(0xFF3B82F6),
          ),
          _ramoPreview(
            titulo: 'Landing Pages 💰 (Estrutura 86, Upsell 30)',
            badge: '116',
            cor: const Color(0xFFF97316),
          ),
          _ramoPreview(
            titulo: 'Conteúdo Estratégico 🎯',
            badge: '13',
            cor: const Color(0xFFEF4444),
          ),
          _ramoPreview(
            titulo: 'Growth 🚀',
            badge: '152',
            cor: const Color(0xFF6366F1),
          ),

          const SizedBox(height: 14),

          // Ação para carregar/criar esse mapa
          if (onCriarTemplateHTC != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kCorRoxo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onCriarTemplateHTC,
              icon: const Icon(Icons.auto_awesome, size: 16),
              label: Text(
                'Criar Guia HTC: Manual de Conversão 💰',
                style: alnText(12.5, weight: FontWeight.w800, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _ramoPreview({
    required String titulo,
    required String badge,
    required Color cor,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              titulo,
              style: alnText(12, weight: FontWeight.w700, color: Colors.white),
            ),
          ),
          _badgePill(badge, cor),
        ],
      ),
    );
  }

  static Widget _conceitoChip(String texto, String count, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            texto,
            style: alnText(10.5, weight: FontWeight.w600, color: Colors.white),
          ),
          const SizedBox(width: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: cor.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              count,
              style: alnText(9, weight: FontWeight.w900, color: cor),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _badgePill(String texto, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cor.withValues(alpha: 0.5)),
      ),
      child: Text(
        texto,
        style: alnText(9.5, weight: FontWeight.w900, color: cor),
      ),
    );
  }

  static Widget _nodoVisual(String texto, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withValues(alpha: 0.45)),
      ),
      child: Text(
        texto,
        style: alnText(11, weight: FontWeight.w700, color: cor),
      ),
    );
  }

  static Widget _itemLista({
    required IconData icone,
    required Color corIcone,
    required String titulo,
    required String subtitulo,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: corIcone, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: alnText(12.5, weight: FontWeight.w700, color: Colors.white),
                ),
                Text(
                  subtitulo,
                  style: alnText(11.5, color: Colors.white60).copyWith(height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// ── 7. Tipos de MMEs — 2. Desenhos e Sketches (Conceitos Visuais) ──
  Widget _buildTiposMmeSketches(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF161510),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFACC15).withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('🎨', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tipos de MMEs — 2. Desenhos e Sketches',
                      style: alnText(15.5, weight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      'Exclusivo para Conceitos Visuais (Sketchwow, Whimsical & Flaticon)',
                      style: alnText(11.5, color: const Color(0xFFFACC15)),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFFFACC15).withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  'SKETCHWOW',
                  style: alnText(9, weight: FontWeight.w800, color: const Color(0xFFFACC15)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          // Aside do Conceito Fundamental
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF242012),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFFACC15).withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('👁️', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: alnText(12.5, color: Colors.white).copyWith(height: 1.45),
                          children: [
                            const TextSpan(
                              text: 'Desenhos são ferramentas eficazes quando queremos deixar um ',
                            ),
                            TextSpan(
                              text: 'conceito mais visual',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFFACC15),
                                decoration: TextDecoration.underline,
                                decorationColor: Color(0xFFFACC15),
                              ),
                            ),
                            const TextSpan(
                              text:
                                  '. Só iremos usar esse tipo de mapa mental para conceitos e facilitar sua aplicação e compreensão.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.tips_and_updates, size: 14, color: Color(0xFFFACC15)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Ferramentas recomendadas: Sketchwow para sketches manuais, ou Flaticon na board do Xmind/Whimsical.',
                          style: alnText(11, color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── SKETCH 1: Ciclo Exponencial de Ganhos ──
          _buildCardSketchCiclo(context),
          const SizedBox(height: 16),

          // ── SKETCH 2: A Lacuna (The Gap & Gain) ──
          _buildCardSketchLacuna(context),
        ],
      ),
    );
  }

  Widget _buildCardSketchCiclo(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFCE8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAB308), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CICLO EXPONENCIAL DE GANHOS',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    height: 2,
                    width: 140,
                    color: const Color(0xFF0F172A),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF0F172A), width: 1.2),
                ),
                child: const Text(
                  'SKETCH 1',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Estrutura Visual do Ciclo
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFDE047),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFCA8A04), width: 1.4),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
                ],
              ),
              child: const Text(
                'COMEÇA A PENSAR EM GANHOS',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Esquerda
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDE047),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFCA8A04), width: 1.4),
                  ),
                  child: const Text(
                    'MAIS FELIZ E\nLIVRE SERÁ',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                    ),
                  ),
                ),
              ),

              // Centro: Gráfico de Barras Sketch
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF0F172A), width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 6),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(width: 8, height: 16, color: const Color(0xFF86EFAC)),
                        const SizedBox(width: 4),
                        Container(width: 8, height: 26, color: const Color(0xFF4ADE80)),
                        const SizedBox(width: 4),
                        Container(width: 8, height: 36, color: const Color(0xFF22C55E)),
                        const SizedBox(width: 4),
                        Container(width: 8, height: 48, color: const Color(0xFF16A34A)),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_upward, size: 22, color: Color(0xFF15803D)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '@GURISONHADOR',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 8.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),

              // Direita
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDE047),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFCA8A04), width: 1.4),
                  ),
                  child: const Text(
                    'ENXERGA CADA\nVEZ MAIS GANHOS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Base
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFDE047),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFCA8A04), width: 1.4),
              ),
              child: const Text(
                'CRIA CADA VEZ MAIS GANHOS',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (onCriarTemplateCicloGanhos != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: const Color(0xFFFDE047),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onCriarTemplateCicloGanhos,
              icon: const Icon(Icons.flash_on, size: 16),
              label: const Text(
                '⚡ Criar Template: Ciclo de Ganhos',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCardSketchLacuna(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFCE8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDA4AF), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'LACUNA (THE GAP & GAIN)',
                    style: TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    height: 2,
                    width: 120,
                    color: const Color(0xFF0F172A),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDA4AF),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF0F172A), width: 1.2),
                ),
                child: const Text(
                  'SKETCH 2',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Diagrama da Lacuna
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Eixo Vertical de Progresso
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    _pillSketch('IDEAL', const Color(0xFFFDA4AF)),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.arrow_upward, size: 14, color: Color(0xFF0F172A)),
                        SizedBox(width: 4),
                        Text(
                          'MENSURA\nPROGRESSO',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _pillSketch('CONQUISTADO', const Color(0xFFFDA4AF)),
                    const SizedBox(height: 8),
                    const Icon(Icons.arrow_upward, size: 16, color: Color(0xFF0F172A)),
                    const SizedBox(height: 8),
                    _pillSketch('INÍCIO', const Color(0xFFFDA4AF)),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Dores da Lacuna
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _dorLacunaTag('FOCO NA FALHA'),
                    _dorLacunaTag('FRUSTRAÇÃO'),
                    _dorLacunaTag('AUTOCOBRANÇA'),
                    _dorLacunaTag('DESMOTIVAÇÃO'),
                    _dorLacunaTag('BAIXA AUTO-ESTIMA'),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Mindset & Mundo Externo
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF0F172A), width: 1.2),
                      ),
                      child: Column(
                        children: const [
                          Text('👥', style: TextStyle(fontSize: 16)),
                          Text(
                            'MUNDO\nEXTERNO',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 8,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Icon(Icons.arrow_downward, size: 16, color: Color(0xFF0F172A)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDE047),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF0F172A), width: 1.5),
                      ),
                      child: Column(
                        children: const [
                          Text('🧠', style: TextStyle(fontSize: 16)),
                          Text(
                            'Seu\nMindset',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (onCriarTemplateLacuna != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: const Color(0xFFFDA4AF),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onCriarTemplateLacuna,
              icon: const Icon(Icons.psychology, size: 16),
              label: const Text(
                '⚡ Criar Template: A Lacuna (Gap)',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _pillSketch(String texto, Color cor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF0F172A), width: 1.3),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Text(
        texto,
        style: const TextStyle(
          color: Color(0xFF0F172A),
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  static Widget _dorLacunaTag(String texto) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFECDD3),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFF43F5E), width: 1),
      ),
      child: Text(
        texto,
        style: const TextStyle(
          color: Color(0xFF9F1239),
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  static Widget _itemExemplo({
    required String emoji,
    required String textoNegrito,
    required String textoNormal,
    required String destaque,
    required String textoFinal,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 16)),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: alnText(12.5, color: Colors.white70).copyWith(height: 1.4),
              children: [
                TextSpan(
                  text: textoNegrito,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                TextSpan(text: textoNormal),
                TextSpan(
                  text: destaque,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _kCorOuro,
                  ),
                ),
                TextSpan(text: textoFinal),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// ── 8. Tipos de MMEs — 3. Fluxogramas (Interconexões Sequenciais) ──
  Widget _buildTiposMmeFluxogramas(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0C1322),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('🔀', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tipos de MMEs — 3. Fluxogramas',
                      style: alnText(15.5, weight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      'Interconexões Sequenciais, Formas Geométricas & Memória Associativa',
                      style: alnText(11.5, color: const Color(0xFF38BDF8)),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  'PROCESSOS',
                  style: alnText(9, weight: FontWeight.w800, color: const Color(0xFF38BDF8)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          // Características Únicas dos Fluxogramas
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF162035),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Características Únicas dos Fluxogramas:',
                  style: alnText(13, weight: FontWeight.w800, color: Colors.white),
                ),
                const SizedBox(height: 8),
                _itemLista(
                  icone: Icons.arrow_forward_rounded,
                  corIcone: const Color(0xFF38BDF8),
                  titulo: 'Flecha Indicando a Direção (➔)',
                  subtitulo: 'Possuem interconexões sequenciais; cada ramo possui uma flecha orientando o fluxo de dados ou ação.',
                ),
                _itemLista(
                  icone: Icons.category_rounded,
                  corIcone: const Color(0xFFF59E0B),
                  titulo: 'Formas Geométricas Simbólicas',
                  subtitulo: 'Cada tipo de elemento (banco de dados, etapas, camadas, matrizes) possui uma forma geométrica exclusiva.',
                ),
                _itemLista(
                  icone: Icons.legend_toggle_rounded,
                  corIcone: const Color(0xFF10B981),
                  titulo: 'Legenda Integrada',
                  subtitulo: 'Permite bater o olho no mapa e saber instantaneamente o que cada símbolo e bloco representa.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Tabela de Memória Associativa
          Text(
            'Usos Eficazes via Memória Associativa',
            style: alnText(14, weight: FontWeight.w800, color: _kCorOuro),
          ),
          const SizedBox(height: 8),
          _buildTabelaMemoriaAssociativa(),
          const SizedBox(height: 16),

          // ── FLUXOGRAMA 1: Pipeline PCLR & Dados ──
          _buildCardFluxogramaPCLR(context),
          const SizedBox(height: 16),

          // ── FLUXOGRAMA 2: Hierarquia dos 3 Níveis do Aprendizado (Tríade) ──
          _buildCardTriadeAprendizado(context),
        ],
      ),
    );
  }

  static Widget _buildTabelaMemoriaAssociativa() {
    final itens = [
      ('⭕ Círculo', 'Camadas & Agrupamentos', 'Camadas e elementos dentro de um conjunto ou grupo.', const Color(0xFF06B6D4)),
      ('🟧 Quadrado', 'Quadrantes & Matrizes', 'Quadrantes, checklists ou matrizes de avaliação.', const Color(0xFFF97316)),
      ('▭ Retângulo', 'Etapas do Processo', 'Etapas sequenciais principais do processo.', const Color(0xFF3B82F6)),
      ('▢ Ret. Arredondado', 'Sub-etapas', 'Sub-etapas, validações e desdobramentos.', const Color(0xFF8B5CF6)),
      ('🔺 Triângulo', 'Pirâmides & Tríades', 'Hierarquias verticais, tríades e níveis de evolução.', const Color(0xFFF59E0B)),
      ('🛢️ Cilindro', 'Banco de Dados', 'Persistência, tabelas, schemas e repositórios.', const Color(0xFF10B981)),
    ];

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF070B14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF121B2F),
              borderRadius: BorderRadius.vertical(top: Radius.circular(11)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Text(
                    'Forma Geométrica',
                    style: alnText(11.5, weight: FontWeight.w800, color: Colors.white70),
                  ),
                ),
                Expanded(
                  flex: 6,
                  child: Text(
                    'Melhores Usos',
                    style: alnText(11.5, weight: FontWeight.w800, color: Colors.white70),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < itens.length; i++) ...[
            if (i > 0) const Divider(color: Colors.white10, height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          itens[i].$1,
                          style: alnText(12, weight: FontWeight.w800, color: itens[i].$4),
                        ),
                        Text(
                          itens[i].$2,
                          style: alnText(9.5, color: Colors.white38),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: Text(
                      itens[i].$3,
                      style: alnText(11, color: Colors.white70).copyWith(height: 1.25),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCardFluxogramaPCLR(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1424),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF38BDF8), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'FLUXOGRAMA PCLR & BANCO DE DADOS',
                    style: TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    height: 2,
                    width: 140,
                    color: const Color(0xFF38BDF8),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF38BDF8), width: 1.2),
                ),
                child: const Text(
                  'MODELO 1',
                  style: TextStyle(
                    color: Color(0xFF38BDF8),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Mini Preview da Arquitetura PCLR
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF60A5FA), width: 1.4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Text('🛢️', style: TextStyle(fontSize: 14)),
                  SizedBox(width: 6),
                  Text(
                    'BANCO DE DADOS PCLR (Cilindro)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Center(child: Icon(Icons.arrow_downward, size: 16, color: Color(0xFF38BDF8))),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _formaPillVisual('⭕ Camada 1', 'Coleta', const Color(0xFF06B6D4), isCircle: true),
              _formaPillVisual('⭕ Camada 2', 'Processamento', const Color(0xFF8B5CF6), isCircle: true),
              _formaPillVisual('⭕ Camada 3', 'Distribuição', const Color(0xFF10B981), isCircle: true),
            ],
          ),
          const SizedBox(height: 8),
          const Center(child: Icon(Icons.arrow_downward, size: 16, color: Color(0xFF38BDF8))),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _formaPillVisual('▭ Etapa 1', 'Entrada', const Color(0xFF0284C7)),
              _formaPillVisual('▭ Etapa 2', 'Transformação', const Color(0xFF7C3AED)),
              _formaPillVisual('▭ Etapa 3', 'Saída', const Color(0xFF059669)),
            ],
          ),
          const SizedBox(height: 8),
          const Center(child: Icon(Icons.arrow_downward, size: 16, color: Color(0xFF38BDF8))),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _formaPillVisual('▢ Validação', 'Schema', const Color(0xFF38BDF8), isRounded: true),
              _formaPillVisual('▢ Regras', 'Enriquecimento', const Color(0xFFA78BFA), isRounded: true),
              _formaPillVisual('▢ Gatilhos', 'Notificação', const Color(0xFF34D399), isRounded: true),
            ],
          ),
          const SizedBox(height: 14),

          if (onCriarTemplateFluxogramaPCLR != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onCriarTemplateFluxogramaPCLR,
              icon: const Icon(Icons.alt_route, size: 16),
              label: const Text(
                '⚡ Criar Template: Fluxograma PCLR',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCardTriadeAprendizado(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF181324),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFA855F7), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HIERARQUIA & TRÍADE DO APRENDIZADO',
                      style: TextStyle(
                        color: Color(0xFFA855F7),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      height: 2,
                      width: 150,
                      color: const Color(0xFFA855F7),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFA855F7).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFA855F7), width: 1.2),
                ),
                child: const Text(
                  'MODELO 2',
                  style: TextStyle(
                    color: Color(0xFFA855F7),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Center(
            child: Container(
              width: 220,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white, width: 1.3),
              ),
              child: Column(
                children: const [
                  Text('🔺 NÍVEL 3 (Topo)', style: TextStyle(color: Color(0xFF0F172A), fontSize: 10.5, fontWeight: FontWeight.w900)),
                  Text('MAESTRIA (Criação & Ensinar)', style: TextStyle(color: Color(0xFF0F172A), fontSize: 9.5, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Center(child: Icon(Icons.arrow_upward, size: 16, color: Color(0xFFA855F7))),
          const SizedBox(height: 6),
          Center(
            child: Container(
              width: 260,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white, width: 1.3),
              ),
              child: Column(
                children: const [
                  Text('🔺 NÍVEL 2 (Meio)', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
                  Text('PRÁTICA (Execução & Erros)', style: TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Center(child: Icon(Icons.arrow_upward, size: 16, color: Color(0xFFA855F7))),
          const SizedBox(height: 6),
          Center(
            child: Container(
              width: 300,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white, width: 1.3),
              ),
              child: Column(
                children: const [
                  Text('🔺 NÍVEL 1 (Base)', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
                  Text('FUNDAMENTOS (Conceitos & Teoria)', style: TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (onCriarTemplateTriade != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8B5CF6),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onCriarTemplateTriade,
              icon: const Icon(Icons.change_history, size: 16),
              label: const Text(
                '⚡ Criar Template: Tríade do Aprendizado',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _formaPillVisual(String label, String sub, Color cor, {bool isCircle = false, bool isRounded = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(isCircle ? 999 : (isRounded ? 14 : 4)),
        border: Border.all(color: cor, width: 1.2),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(color: cor, fontSize: 10, fontWeight: FontWeight.w900)),
          Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 8.5)),
        ],
      ),
    );
  }

  /// ── 9. Tipos de MMEs — 4. Brainstorming / Ideação (Divergente & Convergente) ──
  Widget _buildTiposMmeBrainstorming(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF19170E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFACC15).withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('💡', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tipos de MMEs — 4. Brainstorming / Ideação',
                      style: alnText(15.5, weight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      'Pensamento Divergente (Expansão) ➔ Convergente (Ranking, Testes & Aprendizado)',
                      style: alnText(11.5, color: const Color(0xFFFACC15)),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFACC15).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: const Color(0xFFFACC15).withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  'DIV & CONV',
                  style: alnText(9, weight: FontWeight.w800, color: const Color(0xFFFACC15)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),

          // Metodologia dos 7 Passos
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF242010),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFFACC15).withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('⚡', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Metodologia dos 7 Passos para Ideação & Validação',
                            style: alnText(13, weight: FontWeight.bold, color: const Color(0xFFFACC15)),
                          ),
                          const SizedBox(height: 6),
                          _passoIdeacao('1', 'Defina a Ideia / Problema / Solução Central', 'O ponto de partida ou desafio nuclear que você quer superar.'),
                          _passoIdeacao('2', 'Gere Inúmeras Ideias e Oportunidades (Divergente)', 'Expanda todas as hipóteses, formatos, canais e ofertas sem autocrítica.'),
                          _passoIdeacao('3', 'Faça um Ranking das Oportunidades Mais Promissoras 📄 (Convergente)', 'Priorize da 1ª mais promissora para a menos promissora para testar primeiro.'),
                          _passoIdeacao('4', 'Teste a 1ª Ideia e Anote os Resultados ✍🏻', 'Execute o teste de menor atrito e registre as métricas nos nós do mapa.'),
                          _passoIdeacao('5', 'Teste a 2ª Ideia e Anote os Resultados ✍🏻', 'Compare a tração e valide se a hipótese bate com o mercado.'),
                          _passoIdeacao('6', 'Repita para as Melhores Ideias ✍🏻', 'Mantenha o ciclo ativo até encontrar o padrão de máxima conversão.'),
                          _passoIdeacao('7', 'Analise os Resultados e Conclusão Lógica do Padrão ✅', 'Responda as 6 perguntas de ouro para extrair aprendizado definitivo.'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // As 6 Perguntas de Ouro da Conclusão Lógica
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F1A15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF10B981).withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('✅', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'As 6 Perguntas de Ouro da Conclusão Lógica',
                        style: alnText(12.5, weight: FontWeight.w800, color: const Color(0xFF34D399)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _itemPerguntaConclusao('1. O que deu mais certo?', 'Identifique a ação que gerou maior retorno com menor esforço.'),
                _itemPerguntaConclusao('2. O que pode ser melhorado da próxima vez?', 'Ajustes finos em copy, cadência, nicho ou oferta.'),
                _itemPerguntaConclusao('3. O que deu errado?', 'Aponte onde o fluxo travou ou gerou baixa resposta.'),
                _itemPerguntaConclusao('4. Por que deu errado?', 'Causa raiz (canal errado, mensagem longa, falta de qualificação).'),
                _itemPerguntaConclusao('5. O que eu aprendi com isso?', 'O princípio definitivo que agora se torna parte do seu método.'),
                _itemPerguntaConclusao('6. Novas oportunidades antes invisíveis?', 'Insights que surgiram exclusivamente ao colocar a mão na massa.'),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Botões para Instanciação dos Templates
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (onCriarTemplateBrainstorming != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFACC15),
                    foregroundColor: const Color(0xFF1E1700),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: onCriarTemplateBrainstorming,
                  icon: const Icon(Icons.lightbulb, size: 16),
                  label: const Text(
                    '💡 Criar Template: Brainstorming Completo',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                  ),
                ),
              if (onCriarTemplateMaquinaClientes != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF8B5CF6),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: onCriarTemplateMaquinaClientes,
                  icon: const Icon(Icons.rocket_launch, size: 16),
                  label: const Text(
                    '🎯 Criar Template: Máquina de Primeiros Clientes',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _passoIdeacao(String num, String titulo, String desc) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFACC15).withValues(alpha: 0.25),
              shape: BoxShape.circle,
            ),
            child: Text(num, style: const TextStyle(color: Color(0xFFFACC15), fontSize: 10.5, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                children: [
                  TextSpan(text: '$titulo: ', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  TextSpan(text: desc),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemPerguntaConclusao(String pergunta, String explicacao) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(color: Color(0xFF34D399), fontSize: 12, fontWeight: FontWeight.bold)),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 11, color: Colors.white70),
                children: [
                  TextSpan(text: '$pergunta ', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF6EE7B7))),
                  TextSpan(text: '— $explicacao', style: const TextStyle(color: Colors.white60)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal/BottomSheet com visualização limpa e botões de criar mapas estratégicos.
class _ModalMapaMentalEstrategico extends StatelessWidget {
  final VoidCallback? onCriarTemplate;
  final VoidCallback? onCriarTemplateHTC;
  final VoidCallback? onCriarTemplateCicloGanhos;
  final VoidCallback? onCriarTemplateLacuna;
  final VoidCallback? onCriarTemplateFluxogramaPCLR;
  final VoidCallback? onCriarTemplateTriade;
  final VoidCallback? onCriarTemplateBrainstorming;
  final VoidCallback? onCriarTemplateMaquinaClientes;
  final void Function(String tipo)? onInserirNo;

  const _ModalMapaMentalEstrategico({
    this.onCriarTemplate,
    this.onCriarTemplateHTC,
    this.onCriarTemplateCicloGanhos,
    this.onCriarTemplateLacuna,
    this.onCriarTemplateFluxogramaPCLR,
    this.onCriarTemplateTriade,
    this.onCriarTemplateBrainstorming,
    this.onCriarTemplateMaquinaClientes,
    this.onInserirNo,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.4,
      maxChildSize: 0.96,
      builder: (ctx, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF0F1117),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            // Cabeçalho
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  const Text('🧠', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mapa Mental Estratégico x Comum',
                          style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                        ),
                        Text(
                          'Diretrizes de Hierarquia, Palavras-Chave, TED, Sketches e Fluxogramas',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, color: Colors.white60),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            // Corpo com scroll
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.all(20),
                children: [
                  if (onInserirNo != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF161922),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _kCorOuro.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text('⚡', style: TextStyle(fontSize: 16)),
                              const SizedBox(width: 8),
                              Text(
                                'Inserir no Mapa Aberto',
                                style: alnText(13, weight: FontWeight.w800, color: _kCorOuro),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFF59E0B),
                                ),
                                onPressed: () => onInserirNo!('keyword'),
                                icon: const Icon(Icons.label_outline, size: 16),
                                label: const Text('🏷️ Palavra-Chave'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF8B5CF6),
                                ),
                                onPressed: () => onInserirNo!('focus_question'),
                                icon: const Icon(Icons.chat_bubble_outline, size: 16),
                                label: const Text('💬 Pergunta Foco'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF10B981),
                                ),
                                onPressed: () => onInserirNo!('ted'),
                                icon: const Icon(Icons.flash_on, size: 16),
                                label: const Text('⚡ Alavancagem TED'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF06B6D4).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF06B6D4),
                                ),
                                onPressed: () => onInserirNo!('htc_topic'),
                                icon: const Icon(Icons.bookmark_outline, size: 16),
                                label: const Text('📚 Tópico (Nível 2)'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFD946EF).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFD946EF),
                                ),
                                onPressed: () => onInserirNo!('htc_subtopic'),
                                icon: const Icon(Icons.share_outlined, size: 16),
                                label: const Text('🎯 Subtópico (Nível 3)'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF10B981),
                                ),
                                onPressed: () => onInserirNo!('htc_concept'),
                                icon: const Icon(Icons.lightbulb_outline, size: 16),
                                label: const Text('💡 Conceito (Nível 4)'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFACC15).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFFACC15),
                                ),
                                onPressed: () => onInserirNo!('sketch_pill'),
                                icon: const Icon(Icons.brush_outlined, size: 16),
                                label: const Text('🖍️ Pílula Sketch'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFDA4AF).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFFDA4AF),
                                ),
                                onPressed: () => onInserirNo!('sketch_pain'),
                                icon: const Icon(Icons.highlight_alt, size: 16),
                                label: const Text('🏷️ Dor da Lacuna'),
                              ),
                              // 🔀 Formas de Fluxograma
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF3B82F6).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF60A5FA),
                                ),
                                onPressed: () => onInserirNo!('flow_cylinder'),
                                icon: const Icon(Icons.storage_outlined, size: 16),
                                label: const Text('🛢️ Banco de Dados'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF0284C7).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF38BDF8),
                                ),
                                onPressed: () => onInserirNo!('flow_step'),
                                icon: const Icon(Icons.crop_16_9, size: 16),
                                label: const Text('▭ Etapa do Processo'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFA78BFA),
                                ),
                                onPressed: () => onInserirNo!('flow_substep'),
                                icon: const Icon(Icons.rounded_corner, size: 16),
                                label: const Text('▢ Sub-etapa'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF06B6D4).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF22D3EE),
                                ),
                                onPressed: () => onInserirNo!('flow_circle'),
                                icon: const Icon(Icons.circle_outlined, size: 16),
                                label: const Text('⭕ Camada de Grupo'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFFBBF24),
                                ),
                                onPressed: () => onInserirNo!('flow_triangle'),
                                icon: const Icon(Icons.change_history, size: 16),
                                label: const Text('🔺 Tríade / Pirâmide'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFF97316).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFFB923C),
                                ),
                                onPressed: () => onInserirNo!('flow_square'),
                                icon: const Icon(Icons.square_outlined, size: 16),
                                label: const Text('🟧 Matriz / Quadrante'),
                              ),
                              // 💡 Brainstorming & Ideação (Divergente & Convergente)
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFACC15).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFFACC15),
                                ),
                                onPressed: () => onInserirNo!('brainstorm_central'),
                                icon: const Icon(Icons.lightbulb, size: 16),
                                label: const Text('💡 Ideia Central'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF38BDF8).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF38BDF8),
                                ),
                                onPressed: () => onInserirNo!('brainstorm_divergent'),
                                icon: const Icon(Icons.auto_awesome, size: 16),
                                label: const Text('🌌 Hipótese Divergente'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFA855F7).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFA855F7),
                                ),
                                onPressed: () => onInserirNo!('brainstorm_ranking'),
                                icon: const Icon(Icons.format_list_numbered, size: 16),
                                label: const Text('📄 Ranking de Ideias'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFB7185).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFFFB7185),
                                ),
                                onPressed: () => onInserirNo!('brainstorm_test'),
                                icon: const Icon(Icons.edit_note, size: 16),
                                label: const Text('✍🏻 Teste & Resultado'),
                              ),
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF10B981).withValues(alpha: 0.2),
                                  foregroundColor: const Color(0xFF34D399),
                                ),
                                onPressed: () => onInserirNo!('brainstorm_conclusion'),
                                icon: const Icon(Icons.check_circle_outline, size: 16),
                                label: const Text('✅ Conclusão dos Testes'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  ConteudoGuiaMapaEstrategico(
                    onCriarTemplate: onCriarTemplate,
                    onCriarTemplateHTC: onCriarTemplateHTC,
                    onCriarTemplateCicloGanhos: onCriarTemplateCicloGanhos,
                    onCriarTemplateLacuna: onCriarTemplateLacuna,
                    onCriarTemplateFluxogramaPCLR: onCriarTemplateFluxogramaPCLR,
                    onCriarTemplateTriade: onCriarTemplateTriade,
                    onCriarTemplateBrainstorming: onCriarTemplateBrainstorming,
                    onCriarTemplateMaquinaClientes: onCriarTemplateMaquinaClientes,
                  ),
                  const SizedBox(height: 24),
                  if (onCriarTemplate != null ||
                      onCriarTemplateHTC != null ||
                      onCriarTemplateCicloGanhos != null ||
                      onCriarTemplateLacuna != null ||
                      onCriarTemplateFluxogramaPCLR != null ||
                      onCriarTemplateTriade != null ||
                      onCriarTemplateBrainstorming != null ||
                      onCriarTemplateMaquinaClientes != null)
                    Center(
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          if (onCriarTemplate != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: _kCorOuro,
                                foregroundColor: const Color(0xFF1E1700),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onCriarTemplate,
                              icon: const Icon(Icons.flash_on, size: 16),
                              label: Text(
                                '⚡ Criar MME (TED)',
                                style: alnText(12.5, weight: FontWeight.w800, color: const Color(0xFF1E1700)),
                              ),
                            ),
                          if (onCriarTemplateHTC != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: _kCorRoxo,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onCriarTemplateHTC,
                              icon: const Icon(Icons.school, size: 16),
                              label: Text(
                                '📚 Criar HTC (Manual)',
                                style: alnText(12.5, weight: FontWeight.w800, color: Colors.white),
                              ),
                            ),
                          if (onCriarTemplateCicloGanhos != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFDE047),
                                foregroundColor: const Color(0xFF0F172A),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onCriarTemplateCicloGanhos,
                              icon: const Icon(Icons.auto_graph, size: 16, color: Color(0xFF0F172A)),
                              label: const Text(
                                '🎨 Criar Ciclo de Ganhos',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          if (onCriarTemplateLacuna != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFDA4AF),
                                foregroundColor: const Color(0xFF0F172A),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onCriarTemplateLacuna,
                              icon: const Icon(Icons.psychology, size: 16, color: Color(0xFF0F172A)),
                              label: const Text(
                                '🧠 Criar A Lacuna (Gap)',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          if (onCriarTemplateFluxogramaPCLR != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF0284C7),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onCriarTemplateFluxogramaPCLR,
                              icon: const Icon(Icons.alt_route, size: 16),
                              label: const Text(
                                '🔀 Criar Fluxograma PCLR',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          if (onCriarTemplateTriade != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF7C3AED),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onCriarTemplateTriade,
                              icon: const Icon(Icons.change_history, size: 16),
                              label: const Text(
                                '🔺 Criar Tríade do Aprendizado',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          if (onCriarTemplateBrainstorming != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFACC15),
                                foregroundColor: const Color(0xFF0F172A),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onCriarTemplateBrainstorming,
                              icon: const Icon(Icons.lightbulb, size: 16, color: Color(0xFF0F172A)),
                              label: const Text(
                                '💡 Criar Brainstorming / Ideação',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          if (onCriarTemplateMaquinaClientes != null)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onCriarTemplateMaquinaClientes,
                              icon: const Icon(Icons.hub, size: 16),
                              label: const Text(
                                '🚀 Criar Máquina de Clientes',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
