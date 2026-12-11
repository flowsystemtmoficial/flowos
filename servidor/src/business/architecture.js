export const AI_FIRST_ARCHITECTURE = {
  version: 1, pattern: 'ai-first',
  outcome: '',
  front_office: '',
  back_office: '',
  context: 'Fontes autorizadas do negócio e do processo, com origem, atualização e isolamento por organização.',
  decisions: 'Agente com papel definido, contexto recuperado e instruções versionadas. Regras verificáveis para decisões determinísticas.',
  actions: 'Ferramentas autorizadas dos serviços do aplicativo; validar identidade, permissão e parâmetros antes de executar.',
  execution: 'Evento persistido → fila → contexto → decisão → validação → ação → resposta → registro do resultado. Deduplicar e limitar tentativas.',
  experience: 'Canais conectados ao mesmo contexto e estado da jornada, com respostas claras e continuidade da conversa.',
  oversight: 'Revisão humana nas decisões críticas; falha, ambiguidade ou indisponibilidade seguem para regra segura ou administrador.',
  measurement: 'Definir KPI de resultado, custo por execução, latência, falhas e versão utilizada; medir antes de expandir.',
  transformation_flow: {},
  ai_use_case: {},
  tech_stack: {},
  core_assets: {},
  client_variables: [],
  deployment_logic: {},
  productization_test: {},
  unique_mechanism: {},
  offer_id: null,
};
export const cleanArchitecture = (input = {}) => {
  const fail = message => { throw Object.assign(new Error(message), {statusCode: 400}); };
  if (!input || typeof input !== 'object' || Array.isArray(input)) fail('Arquitetura deve ser um objeto.');
  if (Object.keys(input).some(key => !Object.hasOwn(AI_FIRST_ARCHITECTURE, key))) fail('Campo de arquitetura inválido.');
  if (input.version !== undefined && input.version !== 1) fail('Versão de arquitetura inválida.');
  if (input.pattern !== undefined && input.pattern !== 'ai-first') fail('Padrão de arquitetura inválido.');
  const result = {...AI_FIRST_ARCHITECTURE};
  for (const key of Object.keys(result).filter(key => !['version','pattern'].includes(key))) {
    if (input[key] === undefined) continue;
    if (key === 'offer_id') {
      result[key] = input[key] ? String(input[key]).trim() : null;
      continue;
    }
    if (['transformation_flow', 'ai_use_case', 'tech_stack', 'core_assets', 'client_variables', 'deployment_logic', 'productization_test', 'unique_mechanism'].includes(key)) {
      if ((typeof input[key] === 'object' && input[key] !== null) || Array.isArray(input[key])) {
        result[key] = input[key];
      }
      continue;
    }
    if (typeof input[key] !== 'string' || input[key].length > 4000) fail(`Campo de arquitetura ${key} inválido.`);
    result[key] = input[key].trim();
  }
  return result;
};
