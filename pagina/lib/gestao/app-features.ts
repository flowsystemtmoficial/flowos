// O que o app Flutter do restaurante (flavor `grillflow`) oferece, tela por tela. Ao mudar o app, atualize aqui.
// O `id` é a chave do status salvo: não renomeie nem reaproveite.
import { featureModule as m, type FeatureCatalog } from "./pdv-features";

export const APP_CATALOG: FeatureCatalog = {
  surface: "App",
  storeKey: "app_funcionalidades",
  // Telas desligadas por padrão no app (`DEFAULT_HIDDEN` em `screen_access.js`).
  hidden: new Set(["Balcão", "Delivery"]),
  // O que trava uma venda real se não funcionar.
  critical: new Set([
    "app.acesso.login",
    "app.cardapio.item",
    "app.mesas.mapa", "app.mesas.abrir", "app.mesas.pedido", "app.mesas.remover_item", "app.mesas.pedir_conta", "app.mesas.pagamento",
    "app.comandas.abrir", "app.comandas.lancar", "app.comandas.fechar",
    "app.caixa.abrir", "app.balcao.venda", "app.caixa.fechar",
    "app.delivery.pedido", "app.delivery.andamento",
    "app.sistema.offline", "app.sistema.impressao_cozinha", "app.sistema.impressao_conta", "app.sistema.qtd_mesas",
  ]),
  stations: [
    { name: "Entrar e preparar", modules: ["Acesso e perfis", "Central de comando", "Cardápio", "Equipe"] },
    { name: "Vender no salão", modules: ["Mesas", "Comandas"] },
    { name: "Vender fora do salão", modules: ["Caixa", "Balcão", "Delivery"] },
    { name: "Gerir o negócio", modules: ["Financeiro", "Relatórios", "Retaguarda, fiado e estoque"] },
    { name: "Nunca parar", modules: ["Sistema"] },
  ],
  modules: [
    m("Acesso e perfis", [
      ["app.acesso.login", "Entrar com usuário ou e-mail e senha", "Login"],
      ["app.acesso.troca_senha", "Trocar a senha obrigatória no primeiro acesso", "Login"],
      ["app.acesso.perfil", "Ver e editar o próprio perfil", "Meu Perfil"],
      ["app.acesso.garcom", "Garçom entra direto nas mesas e não vê o resto", "Modo garçom"],
      ["app.acesso.caixa", "Caixa vê só caixa, balcão e mesas", "Perfil Caixa"],
    ]),
    m("Central de comando", [
      ["app.central.modulos", "Atalhos para os módulos liberados ao perfil", "Central de comando"],
      ["app.central.indicadores", "Faturamento, mesas ocupadas, ticket médio e alertas de estoque", "Central de comando › carrossel"],
    ]),
    m("Cardápio", [
      ["app.cardapio.item", "Cadastrar item com preço, categoria e foto", "Cardápio › Novo item"],
      ["app.cardapio.editar", "Editar e excluir item", "Cardápio › detalhe do item"],
      ["app.cardapio.categorias", "Criar, renomear e excluir categorias", "Cardápio › Categorias"],
      ["app.cardapio.biblioteca", "Adicionar item pronto da biblioteca, com estoque inicial", "Cardápio › Biblioteca de itens"],
    ]),
    m("Equipe", [
      ["app.equipe.cadastrar", "Cadastrar funcionário já com usuário de acesso", "Equipe › Novo funcionário"],
      ["app.equipe.editar", "Editar, desativar e excluir funcionário", "Equipe › Detalhes"],
      ["app.equipe.buscar", "Buscar e filtrar funcionários por função", "Equipe"],
      ["app.equipe.desempenho", "Ver a operação de cada garçom e caixa", "Equipe › Detalhes"],
    ]),
    m("Mesas", [
      ["app.mesas.mapa", "Mapa do salão com a situação das mesas", "Mesas › Mapa do Salão"],
      ["app.mesas.abrir", "Abrir mesa escolhendo o garçom", "Mesas › comanda da mesa"],
      ["app.mesas.pedido", "Lançar pedido com observação e enviar para a cozinha", "Mesas › Adicionar Item"],
      ["app.mesas.remover_item", "Remover um item já lançado na mesa", "Mesas › comanda da mesa"],
      ["app.mesas.juntar", "Juntar mesas", "Mesas › Juntar"],
      ["app.mesas.pedir_conta", "Pedir a conta", "Mesas › Pediu Conta"],
      ["app.mesas.pagamento", "Receber e fechar a mesa, com desconto e taxa de serviço", "Mesas › Pagar"],
      ["app.mesas.historico", "Ver as vendas finalizadas e canceladas", "Mesas › Histórico"],
      ["app.mesas.editar_venda", "Corrigir ou cancelar uma venda fechada", "Mesas › Histórico"],
    ]),
    m("Comandas", [
      ["app.comandas.abrir", "Abrir comanda avulsa com o nome do cliente", "Mesas › Comandas Avulsas"],
      ["app.comandas.lancar", "Lançar itens na comanda", "Comandas Avulsas › Lançar Itens"],
      ["app.comandas.fechar", "Fechar e receber a comanda", "Comandas Avulsas › Fechar / Pagar"],
    ]),
    m("Caixa", [
      ["app.caixa.abrir", "Abrir o turno de caixa com fundo de troco", "Caixa & Balcão"],
      ["app.caixa.sangria", "Sangria (retirada de dinheiro)", "Caixa & Balcão"],
      ["app.caixa.suprimento", "Suprimento (reforço de dinheiro)", "Caixa & Balcão"],
      ["app.caixa.movimentos", "Ver saldo, vendas e movimentos do turno", "Caixa & Balcão"],
      ["app.caixa.fechar", "Encerrar o turno de caixa", "Caixa & Balcão"],
      ["app.caixa.historico", "Consultar os turnos anteriores", "Caixa & Balcão › Histórico"],
    ]),
    m("Balcão", [
      ["app.balcao.venda", "Venda no balcão com pagamento imediato", "Comanda Rápida"],
      ["app.balcao.busca", "Buscar no cardápio e montar o pedido", "Comanda Rápida"],
    ]),
    m("Delivery", [
      ["app.delivery.pedido", "Criar pedido com cliente, endereço e taxa de entrega", "Delivery › Novo Pedido"],
      ["app.delivery.andamento", "Mudar para preparando, saiu e entregue", "Delivery › toque no pedido"],
      ["app.delivery.recebimento", "Registrar o pagamento ao marcar como entregue", "Delivery"],
    ]),
    m("Financeiro", [
      ["app.fin.indicadores", "Indicadores do dia e resumo do mês", "Financeiro"],
      ["app.fin.graficos", "Vendas por hora, por categoria e receitas x despesas", "Financeiro"],
      ["app.fin.transacoes", "Ver as transações recentes", "Financeiro"],
      ["app.fin.resultado", "Resultado do mês comparado ao anterior", "Financeiro › Resultado do mês"],
    ]),
    m("Relatórios", [
      ["app.rel.vendas", "Vendas por período", "Financeiro › Vendas"],
      ["app.rel.produtos_vendidos", "Vendas por produto e curva ABC", "Financeiro › Por Produto e Curva ABC"],
      ["app.rel.cancelamentos", "Cancelamentos", "Financeiro › Cancelamentos"],
      ["app.rel.pagamentos", "Vendas por forma de pagamento", "Financeiro › Pagamentos"],
      ["app.rel.caixa", "Turnos de caixa", "Financeiro › Caixa"],
      ["app.rel.taxas", "Taxas por funcionário", "Financeiro › Taxas Funcionário"],
      ["app.rel.mapa", "Mapa de vendas por dia e horário", "Financeiro › Mapa de Vendas"],
      ["app.rel.estoque_produtos", "Lista de produtos", "Financeiro › Produtos"],
    ]),
    m("Retaguarda, fiado e estoque", [
      ["app.loja.formas", "Cadastrar formas de pagamento", "Ajustes › Retaguarda PDV"],
      ["app.loja.taxa", "Definir a taxa de serviço", "Ajustes › Retaguarda PDV"],
      ["app.loja.setores", "Cadastrar setores", "Ajustes › Retaguarda PDV"],
      ["app.loja.clientes", "Cadastrar clientes", "Ajustes › Retaguarda PDV"],
      ["app.fiado.quitar", "Ver contas a receber e quitar o fiado", "Financeiro › Fiado"],
      ["app.estoque.ajustar", "Ajustar estoque e ver alertas de mínimo", "Financeiro › Estoque"],
    ]),
    m("Sistema", [
      ["app.sistema.offline", "Vender sem internet e sincronizar depois", "Mesas, comandas, balcão, caixa e delivery"],
      ["app.sistema.impressao_cozinha", "Imprimir o pedido na cozinha", "Mesas › Imprimir cozinha"],
      ["app.sistema.impressao_conta", "Mandar a conta para a impressora do computador", "Mesas › Imprimir no computador"],
      ["app.sistema.conta_pdf", "Compartilhar a conta em PDF", "Mesas e comandas"],
      ["app.sistema.plano", "Ver e renovar a assinatura pelo PIX", "Ajustes › Planos"],
      ["app.sistema.preferencias", "Ajustar notificações e preferências", "Ajustes › Preferências"],
      ["app.sistema.qtd_mesas", "Definir a quantidade de mesas do salão", "Ajustes › Preferências"],
      ["app.sistema.previa_cupom", "Ver a prévia do cupom de fechamento e do ticket de cozinha", "Ajustes › Preferências"],
      ["app.sistema.atualizacao", "Atualizar o app no Windows", "Ajustes › Atualizações"],
      ["app.sistema.suporte", "Abrir chamado e falar com o suporte", "Ajustes › Suporte"],
      ["app.sistema.marca", "Nome e logo do restaurante no app", "Login e cabeçalho"],
    ]),
  ],
};
