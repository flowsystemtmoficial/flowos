export const TITLE = "Quero Mais Salgataria — Salgados, Bolos e Açaí em Itapipoca, CE";
export const DESCRIPTION =
  "Salgateria, boleria e açaiteria em Itapipoca - CE. Salgados fritos e assados, bolos caseiros e açaí na medida certa. Peça pelo WhatsApp.";

export const info = {
  nome: "Quero Mais Salgataria",
  logo: "/logos/queromaissalgateria.jpg",
  capa: "/images/queromais/fachada.jpg",
  heroVideo: "/videos/queromais.mp4",
  endereco: "R. Vicente Siebra, 2015 - Violeta, Itapipoca - CE, 62500-000",
  enderecoCurto: "Violeta, Itapipoca — CE",
  telefone: "(85) 99620-0955",
  telefoneLink: "tel:+5585996200955",
  whatsapp: "https://wa.me/5585996200955",
  instagram: "https://www.instagram.com/queromaiis.oficial/",
  instagramHandle: "@queromaiis.oficial",
  maps:
    "https://www.google.com/maps/place/Quero+mais+salgateria/@-3.4888827,-39.575287,17z/data=!3m1!4b1!4m6!3m5!1s0x7c0491be3e4b573:0x9e7f50a61ca216c7!8m2!3d-3.4888827!4d-39.575287!16s%2Fg%2F11rqls8jsr",
  mapsEmbed: "https://www.google.com/maps?q=-3.4888827,-39.575287&z=17&output=embed",
  // Place ID oficial (formato ChIJ) do local no Google — leva direto para a tela de avaliação.
  avaliar: "https://search.google.com/local/writereview?placeid=ChIJc7Xk4xtJwAcRxxaiHKZQf54",
  nota: 5.0,
  criticas: 1,
  seguidores: 3774,
};

export const pagamentos = ["Pix", "Dinheiro", "Cartão de crédito", "Cartão de débito"];

export const categorias = [
  {
    nome: "Salgateria",
    slug: "salgados",
    capa: "/images/queromais/salgados.png",
    texto: "Salgados fritos e assados, prontos para festas, eventos e o lanche da tarde.",
  },
  {
    nome: "Boleria",
    slug: "bolos",
    capa: "/images/queromais/bolos.png",
    texto: "Bolos caseiros e decorados, do simples ao especial de aniversário.",
  },
  {
    nome: "Açaiteria",
    slug: "acai",
    capa: "/images/queromais/acai.png",
    texto: "Açaí cremoso montado do seu jeito, com os acompanhamentos que você quiser.",
  },
];

export type ItemCardapio = { nome: string; preco: number };

/**
 * Preços ilustrativos (placeholder) para o "Monte seu pedido" — trocar pelos
 * valores reais do cardápio antes de divulgar o site.
 */
export const cardapio: Record<string, ItemCardapio[]> = {
  salgados: [
    { nome: "Coxinha", preco: 6 },
    { nome: "Risole de carne", preco: 6 },
    { nome: "Bolinha de queijo", preco: 6 },
    { nome: "Kibe", preco: 6 },
    { nome: "Croquete", preco: 6 },
  ],
  bolos: [
    { nome: "Bolo de chocolate (fatia)", preco: 8 },
    { nome: "Bolo de cenoura (fatia)", preco: 8 },
    { nome: "Bolo confeitado (encomenda)", preco: 90 },
  ],
  acai: [
    { nome: "Açaí 300ml", preco: 12 },
    { nome: "Açaí 500ml", preco: 18 },
    { nome: "Açaí 700ml", preco: 24 },
  ],
};
