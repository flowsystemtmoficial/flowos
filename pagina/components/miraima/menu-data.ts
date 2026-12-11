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
    subtitulo: "Carnes no fogo, do jeito da casa",
    itens: [
      {
        id: "mistao",
        nome: "Mistão Miraíma",
        descricao: "Picanha, linguiça, frango, farofa, vinagrete e mandioca. Serve 2 pessoas.",
        preco: 89.9,
        img: images.mistao,
        tag: "Mais pedido",
      },
      {
        id: "picanha",
        nome: "Picanha na Chapa",
        descricao: "Fatias grossas na brasa, com manteiga de garrafa e cebola caramelizada.",
        preco: 54.9,
        img: images.mistao,
      },
      {
        id: "linguica",
        nome: "Linguiça Toscana Grelhada",
        descricao: "Porção generosa com pimenta biquinho e limão.",
        preco: 32.9,
      },
      {
        id: "frango",
        nome: "Frango Assado na Brasa",
        descricao: "Coxa e sobrecoxa temperada, crocante por fora e suculenta por dentro.",
        preco: 38.9,
      },
      {
        id: "contrafile",
        nome: "Contrafilé na Brasa",
        descricao: "200g de carne nobre com arroz, feijão tropeiro e fritas.",
        preco: 48.9,
      },
    ],
  },
  {
    id: "sertao",
    nome: "Do Sertão",
    subtitulo: "Quiosque Sertão — o melhor baião da região",
    itens: [
      {
        id: "carne-baiao",
        nome: "Carne de Sol com Baião",
        descricao: "O clássico: carne de sol na manteiga de garrafa com baião de dois cremoso.",
        preco: 42.9,
        img: images.carneBaiao,
        tag: "Ícone da casa",
      },
      {
        id: "baiao",
        nome: "Baião de Dois",
        descricao: "Arroz com feijão de corda, queijo coalho e manteiga de garrafa. Porção individual.",
        preco: 24.9,
        img: images.carneBaiao,
      },
      {
        id: "carne-sol",
        nome: "Carne de Sol Frita",
        descricao: "Porção de carne de sol em cubos, acompanhada de mandioca cozida.",
        preco: 46.9,
      },
      {
        id: "macaxeira",
        nome: "Macaxeira com Carne de Sol",
        descricao: "Macaxeira frita dourada com tiras de carne de sol e manteiga derretida.",
        preco: 39.9,
      },
    ],
  },
  {
    id: "peixes",
    nome: "Peixes",
    subtitulo: "Fresco do litoral, tempero da casa",
    itens: [
      {
        id: "peixe-frito",
        nome: "Peixe Frito Completo",
        descricao: "Peixe inteiro frito, arroz, salada, fritas e molho especial.",
        preco: 52.9,
        img: images.peixeFrito,
        tag: "Favorito",
      },
      {
        id: "peixe-assado",
        nome: "Peixe Assado na Brasa",
        descricao: "Assado inteiro com tempero de ervas, arroz de castanha e legumes.",
        preco: 58.9,
        img: images.peixeAssado,
      },
      {
        id: "file-peixe",
        nome: "Filé de Peixe Grelhado",
        descricao: "Filé suculento com molho de camarão e purê de mandioca.",
        preco: 44.9,
        img: images.peixeAssado,
      },
      {
        id: "camarao",
        nome: "Camarão na Moranga",
        descricao: "Camarões refogados servidos na moranga com arroz branco.",
        preco: 64.9,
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
        preco: 18.9,
      },
      {
        id: "mandioca",
        nome: "Mandioca Frita",
        descricao: "Palitos de mandioca sequinhos com molho da casa.",
        preco: 16.9,
      },
      {
        id: "calabresa",
        nome: "Calabresa Acebolada",
        descricao: "Rodelas de calabresa com cebola roxa e pimentão na chapa.",
        preco: 28.9,
      },
      {
        id: "torresmo",
        nome: "Torresmo com Rabada",
        descricao: "Porção generosa para dividir — pura tradição nordestina.",
        preco: 36.9,
      },
      {
        id: "salada",
        nome: "Salada Mista da Casa",
        descricao: "Alface, tomate, cebola, cenoura e molho vinagrete.",
        preco: 14.9,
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
  "Preços sujeitos a alteração. Taxa de entrega a combinar no WhatsApp. Média de R$ 20 a R$ 40 por pessoa no salão.";
