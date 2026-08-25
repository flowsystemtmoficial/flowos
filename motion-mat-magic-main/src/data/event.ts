export const evento = {
  nome: "GUARDA ABERTA",
  edicao: "OPEN 2026",
  tagline: "O maior campeonato de jiu-jitsu do Nordeste",
  data: "14 & 15 de Novembro de 2026",
  dataISO: "2026-11-14T09:00:00-03:00",
  local: "Centro de Formação Olímpica",
  cidade: "Fortaleza, Ceará",
  endereco: "Av. Alberto Craveiro, 1300 — Castelão, Fortaleza/CE",
};

export const numeros = [
  { valor: 2400, sufixo: "+", label: "Atletas inscritos" },
  { valor: 180, sufixo: "", label: "Academias" },
  { valor: 12, sufixo: "", label: "Tatames simultâneos" },
  { valor: 150, prefixo: "R$ ", sufixo: "mil", label: "Em premiação" },
];

export const categorias = [
  {
    titulo: "GI",
    faixa: "Branca → Preta",
    desc: "Kimono tradicional. Todas as faixas e pesos, do galo ao pesadíssimo.",
  },
  {
    titulo: "NO-GI",
    faixa: "Iniciante → Avançado",
    desc: "Sem kimono, ritmo alto. Regras submission-only nas finais.",
  },
  {
    titulo: "KIDS",
    faixa: "4 a 15 anos",
    desc: "Áreas exclusivas, arbitragem especializada e medalha para todos.",
  },
  {
    titulo: "ABSOLUTO",
    faixa: "Faixa preta",
    desc: "Chave aberta sem limite de peso. O cinturão e R$ 30 mil na mesa.",
  },
  {
    titulo: "MASTER",
    faixa: "30+ anos",
    desc: "Master 1 a 5, gi e no-gi, com chaves separadas por década.",
  },
  {
    titulo: "SUPERLUTAS",
    faixa: "Convidados",
    desc: "Seis duelos casados de 10 minutos fechando a noite de sábado.",
  },
];

export const programacao = [
  {
    dia: "Sexta",
    data: "13 NOV",
    titulo: "Pesagem & Check-in",
    itens: ["14h — Abertura do check-in", "16h — Pesagem oficial gi", "20h — Congresso técnico"],
  },
  {
    dia: "Sábado",
    data: "14 NOV",
    titulo: "Dia 1 — Gi",
    itens: ["08h — Kids e juvenil", "12h — Adulto faixas coloridas", "17h — Faixa preta", "21h — Superlutas"],
  },
  {
    dia: "Domingo",
    data: "15 NOV",
    titulo: "Dia 2 — No-Gi",
    itens: ["09h — Chaves no-gi", "14h — Master", "18h — Absoluto", "20h — Pódio e premiação"],
  },
  {
    dia: "Depois",
    data: "15 NOV",
    titulo: "Open Mat & Festa",
    itens: ["22h — Open mat aberto", "23h — Festa dos campeões"],
  },
];

export const lotes = [
  {
    nome: "1º Lote",
    preco: "R$ 149",
    status: "Esgotado",
    vagas: 100,
    destaque: false,
    inclui: ["Uma categoria", "Camisa oficial", "Kit atleta"],
  },
  {
    nome: "2º Lote",
    preco: "R$ 199",
    status: "78% preenchido",
    vagas: 78,
    destaque: true,
    inclui: ["Uma categoria", "Absoluto grátis", "Camisa oficial", "Kit atleta", "2 ingressos convidado"],
  },
  {
    nome: "3º Lote",
    preco: "R$ 259",
    status: "Abre em outubro",
    vagas: 0,
    destaque: false,
    inclui: ["Uma categoria", "Camisa oficial"],
  },
];

export const faq = [
  {
    q: "Preciso ser federado para competir?",
    a: "Não. O Guarda Aberta Open é aberto a qualquer atleta com graduação atestada pelo professor responsável no ato da inscrição.",
  },
  {
    q: "Posso competir no gi e no no-gi?",
    a: "Sim. A segunda modalidade tem 40% de desconto e é adicionada direto no checkout da inscrição.",
  },
  {
    q: "Como funciona a pesagem?",
    a: "A pesagem é feita com kimono na sexta-feira e novamente por amostragem antes de cada luta. Tolerância zero acima do limite da categoria.",
  },
  {
    q: "E se minha chave tiver poucos atletas?",
    a: "Chaves com menos de 3 atletas são mescladas com a faixa etária ou peso mais próximo, sempre com aviso por e-mail 48h antes.",
  },
  {
    q: "Quanto custa o ingresso para assistir?",
    a: "R$ 40 por dia ou R$ 60 o passaporte dos dois dias. Crianças até 10 anos não pagam.",
  },
];

export const contato = {
  whatsapp: "5585999990000",
  whatsappLabel: "(85) 99999-0000",
  email: "inscricoes@guardaaberta.com.br",
};

export const mapa = {
  embed:
    "https://www.google.com/maps?q=Centro%20de%20Formação%20Olímpica%20Fortaleza&output=embed",
  rotas:
    "https://www.google.com/maps/dir/?api=1&destination=Centro+de+Formacao+Olimpica+Fortaleza+CE",
};

export const horarios = [
  { dia: "Sexta, 13 NOV", horario: "14h — 22h", nota: "Check-in e pesagem" },
  { dia: "Sábado, 14 NOV", horario: "07h — 23h", nota: "Dia 1 — Gi" },
  { dia: "Domingo, 15 NOV", horario: "08h — 22h", nota: "Dia 2 — No-Gi" },
  { dia: "Secretaria do evento", horario: "Seg a Sex, 09h — 18h", nota: "Atendimento por WhatsApp" },
];

export const modalidadesInscricao = [
  "GI",
  "NO-GI",
  "GI + NO-GI",
  "KIDS",
  "MASTER",
  "ABSOLUTO",
] as const;

export const patrocinadores = [
  { nome: "Kimono Nordeste", tipo: "Patrocinador master", sigla: "KN", url: "https://example.com", cor: "blood" as const },
  { nome: "Tatame Pro", tipo: "Estrutura oficial", sigla: "TP", url: "https://example.com", cor: "gold" as const },
  { nome: "Fortal Suplementos", tipo: "Nutrição oficial", sigla: "FS", url: "https://example.com", cor: "blood" as const },
  { nome: "Rede Ceará TV", tipo: "Mídia oficial", sigla: "CTV", url: "https://example.com", cor: "gold" as const },
  { nome: "Água Serra Azul", tipo: "Hidratação", sigla: "ASA", url: "https://example.com", cor: "blood" as const },
  { nome: "Academia Base 12", tipo: "Apoio", sigla: "B12", url: "https://example.com", cor: "gold" as const },
];
