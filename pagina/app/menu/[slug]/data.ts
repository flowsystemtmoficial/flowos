// ─── Tipos ───────────────────────────────────────────────────────────────────

export type ItemStatus = "disponivel" | "esgotado" | "destaque";

export interface MenuItem {
  id: string;
  nome: string;
  descricao: string;
  preco: number;
  status: ItemStatus;
  badge?: string; // Ex: "🔥 Mais Pedido", "⭐ Chef Indica"
  calorias?: string;
}

export interface MenuCategory {
  id: string;
  nome: string;
  emoji: string;
  itens: MenuItem[];
}

export interface RestauranteInfo {
  slug: string;
  nome: string;
  descricao: string;
  logoEmoji: string;
  mesa: number;
  horarioFuncionamento: string;
}

// ─── Mock Data ────────────────────────────────────────────────────────────────

export const restaurantesMock: Record<string, RestauranteInfo> = {
  "brasa-viva": {
    slug: "brasa-viva",
    nome: "Brasa Viva",
    descricao: "Rodízio Premium de Carnes",
    logoEmoji: "🔥",
    mesa: 12,
    horarioFuncionamento: "Aberto · Fecha às 23h",
  },
  "o-gaucho": {
    slug: "o-gaucho",
    nome: "O Gaúcho",
    descricao: "Churrascaria Gaúcha",
    logoEmoji: "🤠",
    mesa: 7,
    horarioFuncionamento: "Aberto · Fecha às 00h",
  },
};

export const categoriasMock: MenuCategory[] = [
  {
    id: "carnes",
    nome: "Carnes Nobres",
    emoji: "🥩",
    itens: [
      {
        id: "picanha-chapa",
        nome: "Picanha na Chapa",
        descricao: "Corte nobre grelhado no ponto perfeito. Acompanha farofa crocante, vinagrete temperado e arroz.",
        preco: 89.90,
        status: "destaque",
        badge: "🔥 Mais Pedido",
        calorias: "~780 kcal",
      },
      {
        id: "ancho",
        nome: "Ancho Argentino",
        descricao: "Macio e suculento, grelhado na brasa com ervas finas. Acompanha batata rústica.",
        preco: 94.90,
        status: "disponivel",
        badge: "⭐ Chef Indica",
        calorias: "~820 kcal",
      },
      {
        id: "costela-fogo",
        nome: "Costela no Fogo de Chão",
        descricao: "Cozida por 8h na lenha com tempero da casa. Desfia na garfo. Porcão generosa.",
        preco: 79.90,
        status: "disponivel",
        calorias: "~700 kcal",
      },
      {
        id: "maminha",
        nome: "Maminha Grelhada",
        descricao: "Corte magro e saboroso. Acompanha arroz, feijão tropeiro e couve refogada.",
        preco: 69.90,
        status: "disponivel",
        calorias: "~620 kcal",
      },
      {
        id: "t-bone",
        nome: "T-Bone Premium",
        descricao: "Contra-filé e filé mignon numa peça só. Ponto a seu gosto. 400g.",
        preco: 119.90,
        status: "destaque",
        calorias: "~950 kcal",
      },
      {
        id: "fraldinha",
        nome: "Fraldinha ao Alho",
        descricao: "Temperada com alho negro e alecrim. Fatiada na mesa.",
        preco: 74.90,
        status: "esgotado",
        calorias: "~590 kcal",
      },
    ],
  },
  {
    id: "acompanhamentos",
    nome: "Acompanhamentos",
    emoji: "🥗",
    itens: [
      {
        id: "farofa-crocante",
        nome: "Farofa Crocante de Bacon",
        descricao: "Farofa artesanal com bacon defumado, ovos e temperos da casa.",
        preco: 18.90,
        status: "disponivel",
      },
      {
        id: "vinagrete",
        nome: "Vinagrete Especial",
        descricao: "Tomate, cebola, pimentão e tempero da casa. Refrescante e levinho.",
        preco: 12.00,
        status: "disponivel",
      },
      {
        id: "batata-rustica",
        nome: "Batata Rústica Assada",
        descricao: "Assada na manteiga com alecrim e flor de sal. Crocante por fora, macia por dentro.",
        preco: 22.90,
        status: "disponivel",
        badge: "⭐ Chef Indica",
      },
      {
        id: "queijo-coalho",
        nome: "Queijo Coalho Grelhado",
        descricao: "Queijo coalho artesanal grelhado na brasa com mel de engenho e orégano.",
        preco: 24.90,
        status: "destaque",
        badge: "🔥 Mais Pedido",
      },
      {
        id: "pao-alho",
        nome: "Pão de Alho Especial",
        descricao: "Pão brioche com pasta de alho negro e manteiga trufada. 4 unidades.",
        preco: 16.90,
        status: "disponivel",
      },
      {
        id: "salada-caesar",
        nome: "Salada Caesar da Casa",
        descricao: "Alface americana, croutons, parmesão e molho caesar artesanal.",
        preco: 28.90,
        status: "disponivel",
      },
    ],
  },
  {
    id: "bebidas",
    nome: "Bebidas",
    emoji: "🍺",
    itens: [
      {
        id: "heineken-600",
        nome: "Heineken 600ml",
        descricao: "Gelada. Temperatura garantida até o último gole.",
        preco: 16.90,
        status: "disponivel",
        badge: "🔥 Mais Pedido",
      },
      {
        id: "coca-lata",
        nome: "Coca-Cola Lata 350ml",
        descricao: "Bem gelada, do jeito que você gosta.",
        preco: 8.00,
        status: "disponivel",
      },
      {
        id: "agua-mineral",
        nome: "Água Mineral 500ml",
        descricao: "Com ou sem gás.",
        preco: 6.00,
        status: "disponivel",
      },
      {
        id: "caipirinha-classica",
        nome: "Caipirinha de Limão",
        descricao: "Cachaça artesanal, limão tahiti, açúcar e gelo. Receita original.",
        preco: 24.00,
        status: "disponivel",
        badge: "⭐ Chef Indica",
      },
      {
        id: "suco-laranja",
        nome: "Suco de Laranja Natural",
        descricao: "Espremido na hora. 400ml. Sem adição de açúcar.",
        preco: 14.00,
        status: "disponivel",
      },
      {
        id: "vinho-taca",
        nome: "Vinho Tinto Malbec (Taça)",
        descricao: "Argentino, encorpado. Harmoniza perfeitamente com as carnes nobres.",
        preco: 32.00,
        status: "disponivel",
      },
      {
        id: "refrigerante-lata",
        nome: "Refrigerante Lata Variado",
        descricao: "Guaraná, Fanta Laranja, Sprite — pergunte ao garçom a disponibilidade.",
        preco: 7.00,
        status: "disponivel",
      },
    ],
  },
  {
    id: "sobremesas",
    nome: "Sobremesas",
    emoji: "🍮",
    itens: [
      {
        id: "pudim-leite",
        nome: "Pudim de Leite Condensado",
        descricao: "Receita da casa, feito no dia. Cremoso e com calda de caramelo.",
        preco: 18.90,
        status: "destaque",
        badge: "🔥 Mais Pedido",
      },
      {
        id: "sorvete-creme",
        nome: "Sorvete de Creme com Calda",
        descricao: "Duas bolas de creme com calda de chocolate quente e farofa doce.",
        preco: 16.90,
        status: "disponivel",
      },
      {
        id: "brigadeiro-gourmet",
        nome: "Brigadeiro Gourmet (3 un.)",
        descricao: "Brigadeiro artesanal com cobertura de chocolate belga. Sem lactose disponível.",
        preco: 14.90,
        status: "disponivel",
      },
    ],
  },
];
