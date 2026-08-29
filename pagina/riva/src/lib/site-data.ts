import logo from "@/assets/logo.jpg.asset.json";
import fachadaVermelha from "@/assets/fachada-vermelha.png.asset.json";
import clientesMesa from "@/assets/clientes-mesa.png.asset.json";
import salaoFesta from "@/assets/salao-festa.png.asset.json";
import fachadaVerde from "@/assets/fachada-verde.png.asset.json";
import fachadaVerde2 from "@/assets/fachada-verde-2.png.asset.json";
import areaExterna from "@/assets/area-externa.png.asset.json";

export const info = {
  nome: "Churrascaria O Riva",
  endereco: "R. Caio Prado, 722 - Centro, Itapipoca - CE, 62500-000",
  enderecoCurto: "Praça da Prefeitura — Centro, Itapipoca/CE",
  telefone: "(88) 99993-3484",
  telefoneLink: "tel:+5588999933484",
  whatsapp: "https://wa.me/5588999933484",
  instagram: "https://instagram.com/churrascariaoriva",
  maps: "https://maps.google.com/?q=Rua%20Caio%20Prado,%20722%20-%20Centro,%20Itapipoca%20-%20Cear%C3%A1",
  mapsEmbed:
    "https://www.google.com/maps?q=Rua+Caio+Prado,+722+-+Centro,+Itapipoca+-+CE&output=embed",
  nota: 3.9,
  criticas: 11,
  faixaPreco: "R$ 40 – 140 por pessoa",
  horario: "Todos os dias, das 09:00 às 23:30",
};

export const images = {
  logo: logo.url,
  fachadaVermelha: fachadaVermelha.url,
  clientesMesa: clientesMesa.url,
  salaoFesta: salaoFesta.url,
  fachadaVerde: fachadaVerde.url,
  fachadaVerde2: fachadaVerde2.url,
  areaExterna: areaExterna.url,
};

export const galeria = [
  { src: images.fachadaVerde, alt: "Fachada da Churrascaria O Riva com toldo verde" },
  { src: images.clientesMesa, alt: "Clientes almoçando à mesa na Churrascaria O Riva" },
  { src: images.salaoFesta, alt: "Salão coberto lotado e decorado com bandeirinhas coloridas" },
  { src: images.fachadaVermelha, alt: "Fachada vermelha da churrascaria em frente à praça" },
  { src: images.fachadaVerde2, alt: "Área de mesas ao ar livre sob o toldo verde" },
  { src: images.areaExterna, alt: "Área externa com mesas, telhado de telha e cadeiras vermelhas" },
];

export const diferenciais = [
  {
    titulo: "Comer no local",
    texto: "Salão amplo, coberto e bem ventilado — no melhor ponto do Centro de Itapipoca.",
  },
  {
    titulo: "Take away",
    texto: "Marmita pronta e embalada na hora para você levar quentinha para casa.",
  },
  {
    titulo: "Entrega sem contato",
    texto: "Peça pelo WhatsApp e receba com segurança, sem precisar de contato direto.",
  },
  {
    titulo: "Pix e cartão",
    texto: "Aceitamos Pix, cartão de crédito e débito. Rápido na hora de fechar a conta.",
  },
  {
    titulo: "Grupos e eventos",
    texto: "Espaço que comporta motoclubes, times e famílias grandes sem aperto.",
  },
  {
    titulo: "Custo-benefício",
    texto: "De R$ 40 a R$ 140 por pessoa, com prato servido no capricho.",
  },
];

export const depoimentos = [
  {
    nome: "Celeste Sousa",
    meta: "2 críticas · 1 foto",
    texto:
      "Ótimo local, é bem ventilado, a gente é bem recebido e a comida é muito muito muito maravilhosa. É um local que, se eu pudesse, eu avaliava 5 estrelas várias vezes.",
    estrelas: 5,
  },
  {
    nome: "Cliente do Google",
    meta: "Avaliação verificada",
    texto: "Custo benefício maravilhoso.",
    estrelas: 5,
  },
  {
    nome: "Frequentador da praça",
    meta: "Avaliação verificada",
    texto:
      "Ponto certo do churrasco em Itapipoca: mesa na sombra, carne no ponto e movimento bom no almoço.",
    estrelas: 4,
  },
];

export const sabores = [
  "Picanha na brasa",
  "Frango assado",
  "Costela",
  "Linguiça artesanal",
  "Self-service",
  "Baião de dois",
  "Pix e cartão",
  "Cerveja gelada",
];
