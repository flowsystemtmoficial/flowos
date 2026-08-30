export const evento = {
  nome: "OPEN ITAPIPOCA",
  edicao: "2026",
  tagline: "O maior campeonato de jiu-jitsu do Nordeste",
  data: "15 de Novembro de 2026",
  dataISO: "2026-11-15T07:00:00-03:00",
  local: "Arena Gaúcho",
  cidade: "Itapipoca, Ceará",
  endereco: "Arena Gaúcho — Itapipoca/CE",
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
    imagem: "/assets/on-itapipoca/cat-gi.jpg",
  },
  {
    titulo: "NO-GI",
    faixa: " ",
    desc: "Sem kimono, ritmo alto. Regras submission-only nas finais.",
    imagem: "/assets/on-itapipoca/cat-nogi.jpg",
  },
  {
    titulo: "KIDS",
    faixa: "4 a 15 anos",
    desc: "Áreas exclusivas, arbitragem especializada e medalha para todos.",
    imagem: "/assets/on-itapipoca/cat-kids.jpg",
  },
  {
    titulo: "ABSOLUTO",
    faixa: "Faixa preta",
    desc: "Chave aberta sem limite de peso. O cinturão e R$ 30 mil na mesa.",
    imagem: "/assets/on-itapipoca/cat-absoluto.jpg",
  },
];

export const programacao = [
  {
    dia: "Domingo",
    data: "15 NOV",
    titulo: "Cronograma Oficial",
    itens: [
      "08h — Luta Infantil",
      "10h — Luta Juvenil",
      "12h — Luta Adulto"
    ],
  }
];

export const faq = [
  {
    q: "Preciso ser federado para competir?",
    a: "Não. O OPEN ITAPIPOCA é aberto a qualquer atleta com graduação atestada pelo professor responsável no ato da inscrição.",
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
  email: "inscricoes@onitapipoca.com.br",
};

export const mapa = {
  embed:
    "https://www.google.com/maps?q=Arena%20Gaúcho%20Itapipoca&output=embed",
  rotas:
    "https://www.google.com/maps/dir/?api=1&destination=Arena+Gaucho+Itapipoca+CE",
};

export const horarios = [
  { dia: "Domingo, 15 NOV", horario: "08h — 12h", nota: "Campeonato e Pesagem" },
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

export const categoriasPeso = [
  "Galo",
  "Pluma",
  "Pena",
  "Leve",
  "Médio",
  "Meio-Pesado",
  "Pesado",
  "Super-Pesado",
  "Pesadíssimo",
  "Absoluto",
] as const;

export const patrocinadores = [
  { nome: "Kimono Nordeste", tipo: "Patrocinador master", sigla: "KN", url: "https://example.com", cor: "blood" as const },
  { nome: "Tatame Pro", tipo: "Estrutura oficial", sigla: "TP", url: "https://example.com", cor: "gold" as const },
  { nome: "Fortal Suplementos", tipo: "Nutrição oficial", sigla: "FS", url: "https://example.com", cor: "blood" as const },
  { nome: "Rede Ceará TV", tipo: "Mídia oficial", sigla: "CTV", url: "https://example.com", cor: "gold" as const },
  { nome: "Água Serra Azul", tipo: "Hidratação", sigla: "ASA", url: "https://example.com", cor: "blood" as const },
  { nome: "Academia Base 12", tipo: "Apoio", sigla: "B12", url: "https://example.com", cor: "gold" as const },
];
