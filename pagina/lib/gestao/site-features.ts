// O que os sites de restaurante (`app/(sites)/riva`, `miraima` e `crush-burger`) têm. Ao mudar os sites, atualize aqui.
// O `id` é a chave do status salvo: não renomeie nem reaproveite.
import { featureModule as m, type FeatureCatalog } from "./pdv-features";

export const SITE_CATALOG: FeatureCatalog = {
  surface: "Site",
  storeKey: "site_funcionalidades",
  // O que faz o restaurante perder cliente se não funcionar.
  critical: new Set([
    "site.apresentacao.inicio",
    "site.cardapio.lista",
    "site.pedido.whatsapp",
    "site.contato.local",
    "site.publicacao.no_ar", "site.publicacao.celular",
  ]),
  stations: [
    { name: "Chamar a atenção", modules: ["Apresentação"] },
    { name: "Dar água na boca", modules: ["Cardápio"] },
    { name: "Trazer o cliente", modules: ["Pedido", "Localização e contato"] },
    { name: "Ficar no ar", modules: ["Publicação"] },
  ],
  modules: [
    m("Apresentação", [
      ["site.apresentacao.inicio", "Primeira tela com nome, foto e chamada", "Início do site"],
      ["site.apresentacao.sobre", "História e diferenciais da casa", "Sobre"],
      ["site.apresentacao.galeria", "Galeria de fotos", "Galeria"],
      ["site.apresentacao.avaliacoes", "Depoimentos e avaliações de clientes", "Depoimentos"],
    ]),
    m("Cardápio", [
      ["site.cardapio.destaques", "Pratos em destaque na página inicial", "Início do site"],
      ["site.cardapio.lista", "Cardápio digital por categoria, com preços", "Cardápio"],
    ]),
    m("Pedido", [
      ["site.pedido.carrinho", "Montar o pedido em um carrinho", "Crush Burger"],
      ["site.pedido.whatsapp", "Chamar ou pedir pelo WhatsApp", "Botões do site"],
    ]),
    m("Localização e contato", [
      ["site.contato.local", "Endereço, horário e mapa", "Visite"],
      ["site.contato.redes", "Link para o Instagram", "Rodapé"],
    ]),
    m("Publicação", [
      ["site.publicacao.no_ar", "Site publicado e respondendo no endereço", "sites.fgaos.com.br"],
      ["site.publicacao.celular", "Abre bem no celular", "Todo o site"],
      ["site.publicacao.desligar", "Tirar do ar e religar sem publicar de novo", "Triforce › Sites"],
    ]),
  ],
};
