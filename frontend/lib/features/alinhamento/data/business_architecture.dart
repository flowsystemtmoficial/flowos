const bizArchitectureFields = {
  'outcome': 'Resultado esperado e critério de sucesso',
  'front_office': 'Front Office · Linha de frente, canais de contato e experiência do cliente',
  'back_office': 'Back Office · Sala de máquinas, automações internas, dados e governança',
  'context': 'Contexto e fontes de dados · Dados',
  'decisions': 'Papel do agente e decisões · Inteligência',
  'actions': 'Ações e permissões · Orquestração',
  'execution': 'Fluxo de execução · Orquestração',
  'experience': 'Jornada e canais · Interface',
  'oversight': 'Revisão, limites e contingência · Governança',
  'measurement': 'KPIs, custo e avaliação · Governança',
};
const bizArchitectureDefaults = {
  'outcome': '',
  'front_office':
      'Linha de frente: canais de contato (WhatsApp, Web, App), agentes de atendimento/vendas, captação de leads e experiência do usuário.',
  'back_office':
      'Sala de máquinas: CRM, regras internas, esteiras assíncronas de automação, banco de dados, auditoria e controle de custos de IA.',
  'context':
      'Fontes autorizadas do negócio e do processo, com origem, atualização e isolamento por organização.',
  'decisions':
      'Agente com papel definido, contexto recuperado e instruções versionadas. Regras verificáveis para decisões determinísticas.',
  'actions':
      'Ferramentas autorizadas dos serviços do aplicativo; validar identidade, permissão e parâmetros antes de executar.',
  'execution':
      'Evento persistido → fila → contexto → decisão → validação → ação → resposta → registro do resultado. Deduplicar e limitar tentativas.',
  'experience':
      'Canais conectados ao mesmo contexto e estado da jornada, com respostas claras e continuidade da conversa.',
  'oversight':
      'Revisão humana nas decisões críticas; falha, ambiguidade ou indisponibilidade seguem para regra segura ou administrador.',
  'measurement':
      'Definir KPI de resultado, custo por execução, latência, falhas e versão utilizada; medir antes de expandir.',
};
Map<String, String> bizArchitectureFromJson(Map? value, [Map? fallbackKpi]) => {
  for (final field in bizArchitectureFields.keys)
    field: (value?[field] ?? fallbackKpi?[field] ?? bizArchitectureDefaults[field]).toString(),
};
