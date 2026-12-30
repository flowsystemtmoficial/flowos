// O que o PDV desktop (grillflow-csharp) oferece, tela por tela. Ao mudar o PDV, atualize aqui.
// O `id` é a chave do status salvo: não renomeie nem reaproveite.
// Só entra o que aparece no PDV: os módulos escondidos ficam em `GrillAccess.HiddenModules`.

/** [id, funcionalidade, onde fica no PDV] */
export type Feature = [string, string, string];
export type FeatureModule = { name: string; features: Feature[] };

/** Um produto que se prova na tela de Funcionalidades (PDV, App, Painel web e Site). */
export type FeatureCatalog = {
  surface: "PDV" | "App" | "Painel" | "Site";
  /** Chave reservada em `product_maps_json`, onde fica o "funciona hoje". */
  storeKey: string;
  modules: FeatureModule[];
  /** Módulos escondidos no produto: ficam no inventário, fora da prova e das contagens. */
  hidden?: Set<string>;
  /** O que trava uma venda real se não funcionar: decide o veredito da tela. */
  critical: Set<string>;
  /** Um dia de restaurante, na ordem em que se prova. `modules` usa os nomes de `modules` do catálogo. */
  stations: { name: string; modules: string[] }[];
};

export const featureModule = (name: string, features: Feature[]): FeatureModule => ({ name, features });
const m = featureModule;

const CRITICAL = new Set([
  "acesso.login",
  "caixa.abrir", "caixa.venda_balcao", "caixa.fechar",
  "mesas.mapa", "mesas.abrir", "mesas.pedido", "mesas.pedir_conta", "mesas.dividir", "mesas.pagamento",
  "comandas.abrir", "comandas.lancar", "comandas.fechar",
  "cardapio.categorias", "cardapio.produtos",
  "loja.mesas",
  "fin.formas",
  "rel.vendas_periodo",
  "sistema.offline", "sistema.impressao_cozinha", "sistema.impressao_conta",
]);

const STATIONS = [
  { name: "Abrir a loja", modules: ["Acesso e usuários", "Início", "Cardápio", "Cadastros da loja"] },
  { name: "Vender no salão", modules: ["Caixa e balcão", "Mesas", "Comandas"] },
  { name: "Fechar as contas", modules: ["Financeiro", "Relatórios"] },
  { name: "Nunca parar", modules: ["Sistema"] },
];

const PDV_MODULES: FeatureModule[] = [
  m("Acesso e usuários", [
    ["acesso.login", "Entrar com usuário ou e-mail e senha", "Login"],
    ["acesso.recuperar_senha", "Recuperar senha com código por e-mail", "Login"],
    ["acesso.trocar_senha", "Trocar a senha (obrigatória no primeiro acesso)", "Perfil"],
    ["acesso.usuarios", "Criar e editar usuários", "Usuários e permissões"],
    ["acesso.permissoes", "Definir o que cada usuário pode acessar", "Usuários e permissões"],
    ["acesso.redefinir_senha", "Redefinir a senha de um funcionário", "Usuários e permissões"],
  ]),
  m("Início", [
    ["inicio.resumo", "Faturamento, ticket médio e pedidos do dia", "Início PDV"],
    ["inicio.graficos", "Vendas por hora, mix do cardápio e horários de pico", "Início PDV"],
    ["inicio.rankings", "Produtos mais vendidos e ranking de garçons", "Início PDV"],
    ["inicio.notificacoes", "Notificações no topo da tela", "Cabeçalho"],
  ]),
  m("Caixa e balcão", [
    ["caixa.abrir", "Abrir o caixa e iniciar o turno", "Caixa & Balcão"],
    ["caixa.sangria", "Sangria (retirada de dinheiro)", "Caixa & Balcão"],
    ["caixa.suprimento", "Suprimento (reforço de dinheiro)", "Caixa & Balcão"],
    ["caixa.transferencia", "Transferência entre caixas", "Menu do caixa"],
    ["caixa.fechar", "Fechar o caixa conferindo os valores", "Caixa & Balcão"],
    ["caixa.venda_balcao", "Venda no balcão", "Caixa & Balcão"],
    ["caixa.frentes", "Consultar as frentes de caixa anteriores", "Financeiro › Frentes de caixas"],
  ]),
  m("Mesas", [
    ["mesas.mapa", "Mapa do salão com a situação das mesas", "Mesas"],
    ["mesas.abrir", "Abrir mesa com identificação, pessoas e garçom", "Mesas"],
    ["mesas.pedido", "Lançar pedido com observação e enviar para a cozinha", "Mesas"],
    ["mesas.alterar_item", "Editar, remover ou reimprimir item já enviado", "Mesas"],
    ["mesas.fundir", "Fundir mesas", "Mesas"],
    ["mesas.pedir_conta", "Pedir a conta e imprimir", "Mesas"],
    ["mesas.dividir", "Dividir a conta por item, quantidade ou valor", "Mesas › Fechar conta"],
    ["mesas.ajustes", "Desconto, acréscimo e taxa de serviço", "Mesas › Fechar conta"],
    ["mesas.pagamento", "Receber com uma ou várias formas de pagamento", "Mesas › Fechar conta"],
    ["mesas.cancelar", "Cancelar a venda da mesa", "Mesas"],
    ["mesas.historico", "Ver mesas finalizadas e canceladas", "Mesas"],
  ]),
  m("Comandas", [
    ["comandas.abrir", "Abrir comanda", "Comandas"],
    ["comandas.lancar", "Lançar itens com variações, adicionais e observação", "Comandas"],
    ["comandas.fechar", "Fechar o pedido da comanda", "Comandas"],
  ]),
  m("Cardápio", [
    ["cardapio.categorias", "Categorias: criar, ordenar e ativar", "Produtos › Categorias"],
    ["cardapio.variacoes", "Variações e tamanhos", "Produtos › Variações & Tamanhos"],
    ["cardapio.opcoes", "Opções e adicionais", "Produtos › Opções"],
    ["cardapio.produtos", "Cadastrar, editar e desativar produtos", "Produtos"],
    ["cardapio.precos_lote", "Alterar preços em lote", "Produtos › Alteração de preços"],
  ]),
  m("Cadastros da loja", [
    ["loja.canais", "Canais de venda", "Opções da loja"],
    ["loja.dados", "Dados da loja", "Opções da loja"],
    ["loja.dados_fiscais", "Cadastro dos dados fiscais (não emite nota)", "Opções da loja"],
    ["loja.garcons", "Garçons e funcionários", "Opções da loja"],
    ["loja.mesas", "Cadastro de mesas", "Opções da loja"],
    ["loja.motivos", "Motivos de cancelamento", "Opções da loja"],
    ["loja.status", "Status da venda", "Opções da loja"],
    ["loja.turnos", "Turnos", "Opções da loja"],
    ["loja.retaguarda", "Taxa de serviço, mesas e setores", "Configurações › Retaguarda"],
  ]),
  m("Financeiro", [
    ["fin.acerto_garcons", "Acerto de garçons", "Financeiro"],
    ["fin.bancos", "Contas bancárias", "Financeiro › Contas"],
    ["fin.contas", "Contas a receber", "Financeiro › Contas"],
    ["fin.categorias", "Categorias e subcategorias de receitas e despesas", "Financeiro › Categorias"],
    ["fin.lancamentos", "Lançamentos de despesa, receita e transferência", "Financeiro › Lançamentos"],
    ["fin.fornecedores", "Fornecedores", "Financeiro"],
    ["fin.formas", "Formas de pagamento com troco e taxa", "Financeiro"],
    ["fin.fiado", "Receber fiado", "Configurações › Fiado"],
    ["fin.cancelar_venda", "Lançar despesa e cancelar venda", "Configurações › Financeiro"],
  ]),
  m("Relatórios", [
    ["rel.vendas_periodo", "Vendas por período, com exportação em CSV", "Relatórios"],
    ["rel.vendas_pagamento", "Vendas por forma de pagamento", "Relatórios"],
    ["rel.itens_vendidos", "Itens vendidos, com exportação para Excel", "Relatórios"],
    ["rel.fluxo_caixa", "Fluxo de caixa", "Relatórios"],
  ]),
  m("Sistema", [
    ["sistema.offline", "Vender sem internet e sincronizar depois", "Todo o PDV"],
    ["sistema.conflitos", "Ver, reenviar ou descartar o que falhou na sincronização", "Configurações › Conflitos de sync"],
    ["sistema.backup", "Backup automático diário e manual", "Configurações › Backup"],
    ["sistema.restaurar", "Restaurar os dados a partir de um backup (só administrador)", "Configurações › Backup"],
    ["sistema.impressao_cozinha", "Impressão automática na cozinha", "Retaguarda"],
    ["sistema.impressao_conta", "Impressão do fechamento da conta", "Mesas"],
    ["sistema.atualizacao", "Atualização automática do PDV (pausada de sexta a domingo)", "Configurações"],
    ["sistema.marca", "Nome e logo do restaurante no PDV", "Login e cabeçalho"],
    ["sistema.atalhos", "Atalhos de teclado (F2 a F4)", "Todo o PDV"],
    ["sistema.suporte", "Falar com o suporte", "Configurações › Suporte"],
  ]),
];

export const PDV_CATALOG: FeatureCatalog = {
  surface: "PDV", storeKey: "pdv_funcionalidades", modules: PDV_MODULES, critical: CRITICAL, stations: STATIONS,
};
