// O que o app Flutter do garçom (flavor `grillflow`) oferece, tela por tela. Ao mudar o app, atualize aqui.
// O `id` é a chave do status salvo: não renomeie nem reaproveite.
import { featureModule as m, type FeatureCatalog } from "./pdv-features";

export const APP_CATALOG: FeatureCatalog = {
  surface: "App",
  storeKey: "app_funcionalidades",
  // O que trava o atendimento se não funcionar.
  critical: new Set([
    "app.acesso.login",
    "app.mesas.mapa", "app.mesas.abrir", "app.mesas.pedido", "app.mesas.remover_item", "app.mesas.pedir_conta",
    "app.sistema.offline", "app.sistema.impressao_cozinha", "app.sistema.impressao_conta",
  ]),
  stations: [
    { name: "Entrar", modules: ["Acesso e perfis"] },
    { name: "Atender a mesa", modules: ["Mesas"] },
    { name: "Nunca parar", modules: ["Sistema"] },
  ],
  modules: [
    m("Acesso e perfis", [
      ["app.acesso.login", "Entrar com usuário ou e-mail e senha", "Login"],
      ["app.acesso.troca_senha", "Trocar a senha obrigatória no primeiro acesso", "Login"],
      ["app.acesso.perfil", "Ver e editar o próprio perfil", "Mesas › menu do garçom"],
      ["app.acesso.garcom", "Entrar direto nas mesas (garçom, cozinha e dono)", "Modo garçom"],
      ["app.acesso.aviso_dono", "Avisar o dono de que a gestão é no painel web", "Mesas › faixa do topo"],
      ["app.acesso.aviso_caixa", "Mandar o caixa usar o PDV no computador", "Perfil Caixa"],
    ]),
    m("Mesas", [
      ["app.mesas.mapa", "Mapa do salão com a situação das mesas", "Mesas"],
      ["app.mesas.abrir", "Abrir a mesa em nome do próprio garçom", "Mesas › comanda da mesa"],
      ["app.mesas.pedido", "Lançar pedido com observação e enviar para a cozinha", "Mesas › Adicionar Item"],
      ["app.mesas.remover_item", "Remover um item já lançado na mesa", "Mesas › comanda da mesa"],
      ["app.mesas.pedir_conta", "Pedir a conta ao caixa", "Mesas › Pediu Conta"],
    ]),
    m("Sistema", [
      ["app.sistema.offline", "Atender sem internet e sincronizar depois", "Mesas e pedidos"],
      ["app.sistema.conflitos", "Ver o que falhou na sincronização", "Conflitos de sync"],
      ["app.sistema.impressao_cozinha", "Imprimir o pedido na cozinha", "Mesas › Imprimir cozinha"],
      ["app.sistema.impressao_conta", "Mandar a conta para a impressora do computador", "Mesas › Imprimir no computador"],
      ["app.sistema.marca", "Nome e logo do restaurante no app", "Login e cabeçalho"],
    ]),
  ],
};
