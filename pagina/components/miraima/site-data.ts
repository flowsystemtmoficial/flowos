export const TITLE = "Barraca O Miraíma — Churrascaria em Itapipoca-CE";
export const DESCRIPTION =
  "Há mais de 28 anos na Praça da Prefeitura, em Itapipoca-CE: churrasco na brasa, carne de sol, baião e cerveja gelada. Salão, take away e delivery.";
export const WHATSAPP = "https://wa.me/5588999039461";
export const MAPS =
  "https://maps.google.com/?q=Barraca+O+Mira%C3%ADma,+Av.+Anast%C3%A1cio+Braga,+200+-+S%C3%A3o+Sebasti%C3%A3o,+Itapipoca+-+CE";

export const images = {
  placa: "/images/miraima/placa.jpg",
  fachadaNoite: "/images/miraima/fachada-noite.png",
  equipe: "/images/miraima/equipe.png",
  peixeFrito: "/images/miraima/peixe-frito.png",
  carneBaiao: "/images/miraima/carne-baiao.png",
  mistao: "/images/miraima/mistao.png",
  salaoNoite: "/images/miraima/salao-noite.png",
  peixeAssado: "/images/miraima/peixe-assado.png",
  salaoDia: "/images/miraima/salao-dia.png",
  praca: "/images/miraima/praca.png",
} as const;

export const pratos = [
  { nome: "Mistão na Brasa", desc: "Picanha, linguiça, frango e acompanhamentos para dividir.", img: images.mistao },
  { nome: "Carne de Sol com Baião", desc: "O clássico do sertão, na manteiga de garrafa.", img: images.carneBaiao },
  { nome: "Peixe Frito Completo", desc: "Peixe fresco, fritas, salada e aquele molho da casa.", img: images.peixeFrito },
  { nome: "Peixe Assado na Brasa", desc: "Assado inteiro, tempero da casa e arroz de castanha.", img: images.peixeAssado },
] as const;

export const avaliacoes = [
  { nome: "Cynthia Isabelly", texto: "Lugar excelente, a comida é ótima, o atendimento é rápido, várias variedades de comida." },
  { nome: "Visitante do Google", texto: "Ótimo restaurante local de ótimo acesso, localizado no centro de Itapipoca." },
  { nome: "Cliente Miraíma", texto: "Venha conhecer o melhor baião da cidade com aquela carne de sol!" },
  { nome: "Jonathan Wesley", texto: "Top. Churrasco bom e cerveja sempre gelada." },
] as const;
