/** Espelho client-side da normalização de status (evita importar convex no browser). */
const STATUS_MAP: Record<string, string> = {
  novo: "novo",
  contatado: "contatado",
  sem_resposta: "sem_resposta",
  respondeu: "respondeu",
  dor_identificada: "dor_identificada",
  pediu_demo: "pediu_demo",
  piloto_aceito: "piloto_aceito",
  acesso_criado: "acesso_criado",
  configuracao_pendente: "configuracao_pendente",
  ct_configurado: "ct_configurado",
  link_enviado_alunos: "link_enviado_alunos",
  alunos_cadastrados: "alunos_cadastrados",
  pix_real: "pix_real",
  cliente_pagante: "cliente_pagante",
  ja_possui_sistema: "ja_possui_sistema",
  sem_interesse: "sem_interesse",
  perdido: "perdido",
  Piloto: "piloto_aceito",
  "piloto aceito": "piloto_aceito",
  Contatado: "contatado",
  "Sem resposta": "sem_resposta",
  "Já possui sistema": "ja_possui_sistema",
  "Sem interesse": "sem_interesse",
  "Não contatado": "novo",
  "Em negociação": "respondeu",
  Fechado: "cliente_pagante",
  ativo: "cliente_pagante",
  conversado: "dor_identificada",
  "piloto oferecido": "pediu_demo",
  "conversa marcada": "pediu_demo",
  "sem prioridade": "perdido",
};

export function normalizeLeadStatus(raw: string): string {
  return STATUS_MAP[raw] ?? STATUS_MAP[raw.toLowerCase()] ?? raw;
}
