export type CrmMessageTemplate = {
  id: string;
  title: string;
  body: string;
};

export const CRM_MESSAGE_TEMPLATES: CrmMessageTemplate[] = [
  {
    id: "primeira_abordagem",
    title: "Primeira abordagem",
    body: `Fala, professor. Tudo certo?

Estou rodando os primeiros pilotos do FitFlow, um sistema simples para Unidades controlarem alunos, mensalidades, descontos, inadimplentes e pagamentos via Pix.

Vi o perfil do seu Unidade e queria te fazer uma pergunta rápida:

hoje vocês controlam as mensalidades por sistema, planilha, caderno ou mais pelo WhatsApp mesmo?`,
  },
  {
    id: "follow_up_sem_resposta",
    title: "Follow-up sem resposta",
    body: `Fala, professor. Tudo certo?

Passando rapidinho para não te incomodar.

Estou conversando com donos de Unidades para entender como estão controlando mensalidades e alunos.

Hoje aí no Unidade vocês usam mais:

1. WhatsApp
2. Planilha
3. Caderno
4. Sistema

Só responde com o número mesmo 🙏`,
  },
  {
    id: "whatsapp_caderno",
    title: "Lead que usa WhatsApp/caderno",
    body: `Entendi.

E hoje você consegue bater o olho e saber certinho quem pagou, quem está devendo e quanto tem em aberto no mês?

Ou ainda fica meio no 'mais ou menos'?`,
  },
  {
    id: "usa_sistema",
    title: "Lead que usa sistema",
    body: `Entendi, professor.

E mesmo usando sistema, você ainda precisa complementar com WhatsApp ou planilha para controlar mensalidade, cobrança ou inadimplentes?

Ou o sistema já resolve tudo bem?`,
  },
  {
    id: "piloto_travado",
    title: "Piloto aceito travado",
    body: `Fala, professor. Tudo certo?

Quero avançar com seu piloto do FitFlow.

Para facilitar, posso deixar a primeira configuração pronta para você.

Só preciso confirmar:

1. turmas/categorias;
2. valores das mensalidades;
3. se tem desconto ou valor diferente;
4. se podemos começar testando com 10 a 20 alunos.

Assim eu deixo o sistema pronto e você só valida antes de mandar para os alunos.`,
  },
  {
    id: "professor_ocupado",
    title: "Professor ocupado",
    body: `Professor, sei que sua rotina é corrida.

Para facilitar, você pode me passar as informações principais do Unidade e eu configuro a primeira parte para você.

Depois te mostro tudo pronto e você só valida.`,
  },
  {
    id: "logo_3d",
    title: "Logo 3D",
    body: `Professor, além do FitFlow, estou fazendo um serviço visual para Unidades.

Eu pego a logo atual do Unidade e transformo em uma versão 3D mais forte para usar no Instagram, WhatsApp, banner e divulgação.

Estou fazendo por R$97 para os primeiros Unidades.

Se quiser, posso fazer uma prévia para você ver como ficaria.`,
  },
];
