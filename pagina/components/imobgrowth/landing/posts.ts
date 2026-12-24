/** Artigos do blog do site comercial (/blog). Para publicar um novo, acrescente um item aqui. */

export type Post = {
  slug: string;
  title: string;
  description: string;
  /** AAAA-MM-DD */
  date: string;
  sections: { heading?: string; paragraphs: string[] }[];
};

export const POSTS: Post[] = [
  {
    slug: "site-proprio-para-corretor-de-imoveis",
    title: "Vale a pena ter site próprio como corretor de imóveis?",
    description: "O que um site com a sua marca resolve, o que ele não resolve e por onde começar.",
    date: "2026-12-24",
    sections: [
      {
        paragraphs: [
          "Rede social mostra o que você postou hoje. O portal mostra o seu imóvel ao lado de dezenas de outros. O site próprio é o único endereço em que o cliente vê só a sua carteira.",
        ],
      },
      {
        heading: "O que o site resolve",
        paragraphs: [
          "Em vez de mandar várias fotos soltas, você envia um link. O cliente filtra por bairro, tipo e valor e abre a página do imóvel que interessou.",
          "O endereço também serve para a placa, o cartão e a bio do Instagram. Quem chega por ali já sabe com quem está falando.",
        ],
      },
      {
        heading: "O que ele não resolve sozinho",
        paragraphs: [
          "Site não traz visita por mágica. Ele precisa ser divulgado: no WhatsApp, nas redes, nos anúncios e nas placas. Os portais continuam úteis para alcançar quem ainda não conhece você.",
        ],
      },
      {
        heading: "Por onde começar",
        paragraphs: [
          "Publique primeiro os imóveis que você tem certeza de que estão disponíveis, com boas fotos, preço e bairro. Um catálogo pequeno e atualizado passa mais confiança do que um grande e desatualizado.",
        ],
      },
    ],
  },
  {
    slug: "como-escrever-anuncio-de-imovel",
    title: "Como escrever um anúncio de imóvel que responde antes de perguntarem",
    description: "Uma ordem simples para descrever o imóvel e reduzir as perguntas repetidas.",
    date: "2026-12-24",
    sections: [
      {
        paragraphs: ["Um bom anúncio poupa o seu tempo: quem chama já sabe o básico e quer saber o próximo passo."],
      },
      {
        heading: "Siga esta ordem",
        paragraphs: [
          "Comece pelo tipo, o bairro e a finalidade: casa à venda no Centro, apartamento para alugar na Aldeota.",
          "Depois os números: quartos, suítes, banheiros, vagas e área. Em seguida o que diferencia o imóvel, como quintal, varanda ou reforma recente.",
          "Feche com os custos além do preço, como condomínio e IPTU, e com o que o interessado deve fazer para visitar.",
        ],
      },
      {
        heading: "Evite",
        paragraphs: [
          "Adjetivos sem informação, como imperdível e maravilhoso. E nunca prometa o que o imóvel não tem: a visita desfaz a promessa e leva junto a confiança.",
        ],
      },
    ],
  },
  {
    slug: "atender-lead-de-imovel-no-whatsapp",
    title: "Lead de imóvel no WhatsApp: o que fazer na primeira conversa",
    description: "Perguntas que qualificam o interessado sem parecer um formulário.",
    date: "2026-12-24",
    sections: [
      {
        paragraphs: [
          "Quem chama sobre um imóvel costuma estar falando com mais de um corretor. Responder cedo e perguntar bem faz diferença.",
        ],
      },
      {
        heading: "Uma pergunta por vez",
        paragraphs: [
          "Descubra se é compra ou aluguel, qual região, quantos quartos, qual faixa de valor e para quando. Faça uma pergunta, espere a resposta e use o que ouviu na próxima.",
        ],
      },
      {
        heading: "Ofereça antes de insistir",
        paragraphs: [
          "Se o imóvel perguntado não serve, mostre outro parecido. O interesse é em morar, não necessariamente naquele anúncio.",
        ],
      },
      {
        heading: "Anote e marque o retorno",
        paragraphs: [
          "Registre o que a pessoa procura e quando você vai voltar a falar. Muitos negócios se perdem no retorno que ninguém fez.",
        ],
      },
    ],
  },
];

export const findPost = (slug: string) => POSTS.find((p) => p.slug === slug);

export const formatPostDate = (date: string) =>
  new Date(`${date}T12:00:00Z`).toLocaleDateString("pt-BR", { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" });
