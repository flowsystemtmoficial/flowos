import { images } from "./site-data";

export type MenuItem = {
  id: string;
  nome: string;
  descricao: string;
  preco: number;
  img?: string;
  tag?: string;
};

export type MenuCategory = {
  id: string;
  nome: string;
  subtitulo: string;
  itens: MenuItem[];
};

export const MENU_CATEGORIES: MenuCategory[] = [
  {
    id: "brasa",
    nome: "Na Brasa",
    subtitulo: "Carnes no fogo, servidas no capricho",
    itens: [
      {
        id: "mistao",
        nome: "Mistão O Riva",
        descricao: "Picanha, linguiça, frango, farofa, vinagrete e mandioca. Serve 2 pessoas.",
        preco: 94.9,
        img: images.clientesMesa,
        tag: "Mais pedido",
      },
      {
        id: "picanha",
        nome: "Picanha na Brasa",
        descricao: "Fatias grossas no ponto, com manteiga de garrafa e cebola caramelizada.",
        preco: 59.9,
        img: images.salaoFesta,
      },
      {
        id: "costela",
        nome: "Costela Assada",
        descricao: "Costela bovina longa no fogo, macia e suculenta. Porção individual.",
        preco: 52.9,
      },
      {
        id: "linguica",
        nome: "Linguiça Artesanal Grelhada",
        descricao: "Porção generosa com pimenta biquinho, limão e farofa crocante.",
        preco: 34.9,
      },
      {
        id: "frango",
        nome: "Frango Assado na Brasa",
        descricao: "Coxa e sobrecoxa temperada, crocante por fora e suculenta por dentro.",
        preco: 39.9,
      },
      {
        id: "contrafile",
        nome: "Contrafilé na Brasa",
        descricao: "200g de carne nobre com arroz, feijão tropeiro e batata frita.",
        preco: 49.9,
      },
    ],
  },
  {
    id: "pratos",
    nome: "Pratos da Casa",
    subtitulo: "Self-service e pratos servidos na mesa",
    itens: [
      {
        id: "self-service",
        nome: "Self-Service Completo",
        descricao: "Monte seu prato com carnes, saladas, acompanhamentos e sobremesa do dia.",
        preco: 44.9,
        img: images.areaExterna,
        tag: "Custo-benefício",
      },
      {
        id: "baiao",
        nome: "Baião de Dois",
        descricao: "Arroz com feijão de corda, queijo coalho e manteiga de garrafa. Porção individual.",
        preco: 26.9,
      },
      {
        id: "carne-sol",
        nome: "Carne de Sol com Baião",
        descricao: "Carne de sol na manteiga de garrafa com baião de dois cremoso.",
        preco: 45.9,
      },
      {
        id: "prato-feito",
        nome: "Prato Feito Executivo",
        descricao: "Arroz, feijão, salada, carne do dia e batata frita. Ideal no almoço.",
        preco: 32.9,
        img: images.clientesMesa,
      },
    ],
  },
  {
    id: "porcoes",
    nome: "Porções",
    subtitulo: "Para compartilhar na mesa ou na praça",
    itens: [
      {
        id: "fritas",
        nome: "Batata Frita Crocante",
        descricao: "Porção individual crocante, ideal para acompanhar a cerveja.",
        preco: 19.9,
      },
      {
        id: "mandioca",
        nome: "Mandioca Frita",
        descricao: "Palitos de mandioca sequinhos com molho da casa.",
        preco: 17.9,
      },
      {
        id: "calabresa",
        nome: "Calabresa Acebolada",
        descricao: "Rodelas de calabresa com cebola roxa e pimentão na chapa.",
        preco: 29.9,
      },
      {
        id: "torresmo",
        nome: "Torresmo com Rabada",
        descricao: "Porção generosa para dividir — pura tradição nordestina.",
        preco: 38.9,
      },
      {
        id: "salada",
        nome: "Salada Mista da Casa",
        descricao: "Alface, tomate, cebola, cenoura e molho vinagrete.",
        preco: 15.9,
      },
    ],
  },
  {
    id: "marmitas",
    nome: "Marmitas",
    subtitulo: "Take away quentinho para levar",
    itens: [
      {
        id: "marmita-carne",
        nome: "Marmita Carne na Brasa",
        descricao: "Arroz, feijão, salada, farofa e carne do dia. Embalada na hora.",
        preco: 28.9,
        tag: "Take away",
      },
      {
        id: "marmita-frango",
        nome: "Marmita Frango Assado",
        descricao: "Arroz, feijão, legumes e frango assado. Pronta para viagem.",
        preco: 24.9,
      },
      {
        id: "marmita-baiao",
        nome: "Marmita Baião com Carne",
        descricao: "Baião de dois com carne de sol e salada. Quentinha caprichada.",
        preco: 26.9,
      },
    ],
  },
  {
    id: "bebidas",
    nome: "Bebidas",
    subtitulo: "Cerveja gelada e refrescos pra mesa cheia",
    itens: [
      {
        id: "cerveja-lata",
        nome: "Cerveja Lata 350ml",
        descricao: "Gelada na medida. Consulte marcas disponíveis.",
        preco: 6.0,
        tag: "Gelada",
      },
      {
        id: "cerveja-600",
        nome: "Cerveja Long Neck 600ml",
        descricao: "A companheira perfeita do churrasco na praça.",
        preco: 12.0,
      },
      {
        id: "agua",
        nome: "Água Mineral",
        descricao: "Com ou sem gás, 500ml.",
        preco: 4.0,
      },
      {
        id: "refrigerante",
        nome: "Refrigerante Lata",
        descricao: "Coca-Cola, Guaraná ou Fanta.",
        preco: 6.0,
      },
      {
        id: "suco",
        nome: "Suco Natural do Dia",
        descricao: "Maracujá, limão ou caju — feito na hora.",
        preco: 10.0,
      },
      {
        id: "caipirinha",
        nome: "Caipirinha da Casa",
        descricao: "Limão, cachaça e gelo triturado. Pede mais uma rodada.",
        preco: 16.0,
      },
    ],
  },
];

export const MENU_FOOTNOTE =
  "Preços sujeitos a alteração. Entrega sem contato via WhatsApp. Faixa de R$ 40 a R$ 140 por pessoa no salão.";

export const MENU_DESTAQUES = MENU_CATEGORIES.flatMap((cat) =>
  cat.itens.filter((item) => item.img),
).slice(0, 4);
