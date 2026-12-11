import 'package:flutter/material.dart';

import 'business_layers.dart';

/// Campo de um tipo de item. [options] vira seleção; [multiline] vira texto longo.
class LayerItemField {
  final String key;
  final String label;
  final String hint;
  final List<String> options;
  final bool multiline;
  const LayerItemField(this.key, this.label, {this.hint = '', this.options = const [], this.multiline = false});
}

/// Tipo de item do inventário de uma camada.
class LayerItemType {
  final String id;
  final String label;
  final IconData icon;

  /// Índice do item do checklist da camada (`BizLayerSpec.items`) que este tipo cobre.
  final int checklistIndex;
  final List<LayerItemField> fields;
  const LayerItemType(this.id, this.label, this.icon, this.checklistIndex, this.fields);
}

const _simNao = ['Sim', 'Não'];

/// Tipos de item por camada (ids de `bizLayers`).
const kLayerItemTypes = <String, List<LayerItemType>>{
  'dados': [
    LayerItemType('fonte', 'Fonte de dados', Icons.storage_rounded, 0, [
      LayerItemField('origem', 'Origem / sistema', hint: 'Ex.: app ImobGrowth, CRM, planilha, WhatsApp'),
      LayerItemField('tipo_dado', 'Tipo de dado', hint: 'Ex.: cadastro, histórico, mídia, conversa'),
      LayerItemField('frequencia', 'Atualização',
          options: ['Tempo real', 'Diária', 'Semanal', 'Mensal', 'Sob demanda', 'Manual']),
      LayerItemField('dado_pessoal', 'Contém dado pessoal?', options: _simNao),
      LayerItemField('base_legal', 'Base legal (LGPD)',
          options: ['Execução de contrato', 'Consentimento', 'Legítimo interesse', 'Obrigação legal', 'Não se aplica']),
      LayerItemField('retencao', 'Retenção', hint: 'Ex.: enquanto o cliente estiver ativo'),
      LayerItemField('local', 'Onde fica', hint: 'Ex.: PostgreSQL da VPS, uploads, Vercel'),
    ]),
    LayerItemType('integracao_crm', 'Canal / CRM conectado', Icons.hub_outlined, 1, [
      LayerItemField('sistema', 'Sistema'),
      LayerItemField('como', 'Como conecta', options: ['API', 'Webhook', 'Importação', 'Manual']),
      LayerItemField('dado_pessoal', 'Contém dado pessoal?', options: _simNao),
    ]),
    LayerItemType('memoria', 'Memória do negócio', Icons.psychology_alt_outlined, 2, [
      LayerItemField('conteudo', 'O que guarda', multiline: true),
      LayerItemField('onde', 'Onde fica'),
    ]),
    LayerItemType('processo', 'Dado de processo', Icons.timeline_rounded, 3, [
      LayerItemField('evento', 'Evento medido', hint: 'Ex.: imóvel publicado, link compartilhado'),
      LayerItemField('origem', 'Origem'),
    ]),
  ],
  'inteligencia': [
    LayerItemType('agente', 'Agente', Icons.smart_toy_outlined, 0, [
      LayerItemField('papel', 'Papel', hint: 'Ex.: Assistente de anúncios do corretor'),
      LayerItemField('objetivo', 'Objetivo', multiline: true),
      LayerItemField('entradas', 'Entradas (o que recebe)', multiline: true),
      LayerItemField('saidas', 'Saídas (o que entrega)', multiline: true),
      LayerItemField('ferramentas', 'Ferramentas / ações'),
      LayerItemField('gatilho', 'Quando roda (gatilho)'),
      LayerItemField('handoff', 'Quando passa para o humano'),
      LayerItemField('modelo', 'Modelo'),
    ]),
    LayerItemType('conhecimento', 'Base de conhecimento', Icons.menu_book_outlined, 1, [
      LayerItemField('conteudo', 'Conteúdo', multiline: true),
      LayerItemField('fonte', 'Fonte'),
      LayerItemField('atualizacao', 'Atualização', options: ['Contínua', 'Semanal', 'Mensal', 'Manual']),
    ]),
    LayerItemType('prompt', 'Prompt / skill', Icons.code_rounded, 2, [
      LayerItemField('versao', 'Versão', hint: 'Ex.: v1.2'),
      LayerItemField('modelo', 'Modelo'),
      LayerItemField('objetivo', 'Objetivo'),
      LayerItemField('uso', 'Onde é usado'),
      LayerItemField('texto', 'Texto do prompt', multiline: true),
    ]),
    LayerItemType('contexto', 'Contexto do negócio', Icons.info_outline_rounded, 3, [
      LayerItemField('conteudo', 'Contexto', multiline: true),
    ]),
  ],
  'orquestracao': [
    LayerItemType('fluxo', 'Fluxo / gatilho', Icons.account_tree_outlined, 0, [
      LayerItemField('gatilho', 'Gatilho'),
      LayerItemField('passos', 'Passos', multiline: true),
      LayerItemField('fila', 'Fila / agendamento'),
      LayerItemField('ferramenta', 'Ferramenta', hint: 'Ex.: n8n, cron, servidor'),
    ]),
    LayerItemType('integracao', 'Integração', Icons.sync_alt_rounded, 1, [
      LayerItemField('origem', 'Sistema de origem'),
      LayerItemField('destino', 'Sistema de destino'),
      LayerItemField('como', 'Como', options: ['API', 'Webhook', 'Fila', 'Arquivo', 'Manual']),
    ]),
    LayerItemType('sop', 'SOP digital', Icons.checklist_rounded, 2, [
      LayerItemField('passos', 'Passo a passo', multiline: true),
    ]),
    LayerItemType('erro', 'Tratamento de erro', Icons.error_outline_rounded, 3, [
      LayerItemField('falha', 'Falha prevista'),
      LayerItemField('resposta', 'O que acontece', multiline: true),
      LayerItemField('alerta', 'Quem é avisado'),
    ]),
    LayerItemType('handoff', 'Handoff para o humano', Icons.support_agent_rounded, 4, [
      LayerItemField('quando', 'Quando acontece'),
      LayerItemField('para', 'Para quem'),
      LayerItemField('sla', 'Prazo de resposta'),
    ]),
  ],
  'interface': [
    LayerItemType('canal', 'Canal de contato', Icons.forum_outlined, 0, [
      LayerItemField('tipo', 'Tipo', options: ['WhatsApp', 'E-mail', 'Telefone', 'Instagram', 'Outro']),
      LayerItemField('publico', 'Para quem'),
      LayerItemField('ferramenta', 'Ferramenta'),
      LayerItemField('horario', 'Horário'),
    ]),
    LayerItemType('painel', 'CRM / painel do dono', Icons.dashboard_outlined, 1, [
      LayerItemField('onde', 'Onde acessa', hint: 'Ex.: app ImobGrowth'),
      LayerItemField('o_que_ve', 'O que mostra', multiline: true),
    ]),
    LayerItemType('site', 'Site, LP ou formulário', Icons.language_rounded, 2, [
      LayerItemField('url', 'Endereço'),
      LayerItemField('objetivo', 'Objetivo'),
    ]),
    LayerItemType('experiencia', 'Experiência do cliente', Icons.emoji_people_rounded, 3, [
      LayerItemField('momento', 'Momento da jornada'),
      LayerItemField('como_sente', 'Como o cliente sente', multiline: true),
    ]),
  ],
  'governanca': [
    LayerItemType('kpi', 'KPI', Icons.insights_rounded, 0, [
      LayerItemField('meta', 'Meta'),
      LayerItemField('frequencia', 'Frequência', options: ['Diária', 'Semanal', 'Mensal']),
      LayerItemField('fonte', 'Fonte do número'),
    ]),
    LayerItemType('log', 'Log / rastreabilidade', Icons.receipt_long_outlined, 1, [
      LayerItemField('o_que', 'O que é registrado'),
      LayerItemField('onde', 'Onde fica'),
      LayerItemField('retencao', 'Retenção'),
    ]),
    LayerItemType('revisao', 'Revisão humana', Icons.how_to_reg_outlined, 2, [
      LayerItemField('ponto', 'Ponto crítico'),
      LayerItemField('quem', 'Quem revisa'),
    ]),
    LayerItemType('seguranca', 'Segurança / LGPD', Icons.shield_outlined, 3, [
      LayerItemField('controle', 'Controle', multiline: true),
      LayerItemField('risco', 'Risco que cobre'),
    ]),
    LayerItemType('custo', 'Custo por execução', Icons.payments_outlined, 4, [
      LayerItemField('custo', 'Custo (R\$)', hint: 'Ex.: 0,02'),
      LayerItemField('unidade', 'Por', hint: 'Ex.: mensagem, imóvel, chamada de IA'),
      LayerItemField('limite', 'Limite mensal (R\$)'),
    ]),
  ],
};

List<LayerItemType> layerItemTypes(String layerId) => kLayerItemTypes[layerId] ?? const [];

LayerItemType? layerItemType(String layerId, String typeId) =>
    layerItemTypes(layerId).where((t) => t.id == typeId).firstOrNull;

/// Sugestões prontas da camada Dados para o ImobGrowth (o que o produto realmente consome).
const kImobDataSuggestions = <BizLayerItem>[
  BizLayerItem(type: 'fonte', name: 'Cadastro de imóveis', status: 'ativo', attrs: {
    'origem': 'App ImobGrowth (corretor)',
    'tipo_dado': 'Título, finalidade, tipo, preço, áreas, cômodos, endereço, descrição',
    'frequencia': 'Tempo real',
    'dado_pessoal': 'Não',
    'base_legal': 'Não se aplica',
    'local': 'PostgreSQL da VPS (ig_properties)',
  }),
  BizLayerItem(type: 'fonte', name: 'Perfil do corretor', status: 'ativo', attrs: {
    'origem': 'Triforce (cadastro) e app ImobGrowth (perfil)',
    'tipo_dado': 'Nome, e-mail, WhatsApp, CRECI, cidade, logo, cor, sobre',
    'frequencia': 'Sob demanda',
    'dado_pessoal': 'Sim',
    'base_legal': 'Execução de contrato',
    'retencao': 'Enquanto o cliente estiver ativo',
    'local': 'PostgreSQL da VPS (ig_tenants)',
  }),
  BizLayerItem(type: 'fonte', name: 'Fotos dos imóveis', status: 'ativo', attrs: {
    'origem': 'App ImobGrowth (upload)',
    'tipo_dado': 'Imagens',
    'frequencia': 'Tempo real',
    'dado_pessoal': 'Não',
    'base_legal': 'Não se aplica',
    'local': 'Uploads da API (/uploads)',
  }),
  BizLayerItem(type: 'processo', name: 'Catálogo público acessado', status: 'planejado', attrs: {
    'evento': 'Visita ao site-catálogo e ao detalhe do imóvel',
    'origem': 'pagina (Next.js) /imoveis',
  }),
  BizLayerItem(type: 'integracao_crm', name: 'WhatsApp do corretor', status: 'ativo', attrs: {
    'sistema': 'WhatsApp (link wa.me)',
    'como': 'Manual',
    'dado_pessoal': 'Sim',
  }),
];
