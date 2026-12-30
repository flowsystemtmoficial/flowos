// O que o painel web do dono (`components/restaurante/`) oferece, tela por tela. Ao mudar o painel, atualize aqui.
// O `id` é a chave do status salvo: não renomeie nem reaproveite.
import { featureModule as m, type FeatureCatalog } from "./pdv-features";

export const WEB_CATALOG: FeatureCatalog = {
  surface: "Painel",
  storeKey: "web_funcionalidades",
  // O que trava o dono se não funcionar.
  critical: new Set([
    "web.acesso.login", "web.acesso.senha",
    "web.cardapio.item", "web.cardapio.categorias",
    "web.equipe.cadastrar", "web.equipe.login",
    "web.fin.pagar", "web.fin.lancamentos", "web.fin.formas",
    "web.rel.vendas",
    "web.loja.salao",
    "web.conta.faturas",
  ]),
  stations: [
    { name: "Entrar", modules: ["Acesso", "Visão geral"] },
    { name: "Montar a loja", modules: ["Loja", "Cardápio", "Equipe"] },
    { name: "Gerir o dinheiro", modules: ["Financeiro", "Estoque"] },
    { name: "Acompanhar", modules: ["Relatórios"] },
    { name: "Assinar e pedir ajuda", modules: ["Plano e suporte"] },
  ],
  modules: [
    m("Acesso", [
      ["web.acesso.login", "Entrar só como dono do restaurante", "Login"],
      ["web.acesso.senha", "Trocar a senha provisória no primeiro acesso", "Login"],
      ["web.acesso.recuperar", "Recuperar a senha por código", "Login › Esqueci minha senha"],
      ["web.acesso.instalar", "Instalar o painel como aplicativo (PWA)", "Menu do navegador"],
    ]),
    m("Visão geral", [
      ["web.visao.hoje", "Vendas do dia, mesas, caixas abertos e contas a pagar", "Visão geral"],
    ]),
    m("Cardápio", [
      ["web.cardapio.item", "Cadastrar, editar, pausar e remover item, com custo e estoque", "Cardápio › Itens"],
      ["web.cardapio.foto", "Enviar a foto do item", "Cardápio › Itens"],
      ["web.cardapio.categorias", "Criar, ordenar, ativar e remover categorias", "Cardápio › Categorias"],
      ["web.cardapio.opcoes", "Grupos de adicionais e variações", "Cardápio › Opções"],
      ["web.cardapio.precos", "Mudar preços em lote", "Cardápio › Preços em lote"],
    ]),
    m("Equipe", [
      ["web.equipe.cadastrar", "Cadastrar, editar, desativar e remover funcionário", "Equipe"],
      ["web.equipe.login", "Criar o login e redefinir a senha", "Equipe › Login"],
      ["web.equipe.permissoes", "Definir as permissões de cada um", "Equipe › Permissões"],
    ]),
    m("Financeiro", [
      ["web.fin.pagar", "Contas a pagar e baixa", "Financeiro › Contas a pagar"],
      ["web.fin.lancamentos", "Receitas, despesas e transferências entre contas", "Financeiro › Lançamentos"],
      ["web.fin.fiado", "Receber o fiado", "Financeiro › Fiado"],
      ["web.fin.acerto", "Acertar a taxa de serviço dos garçons", "Financeiro › Acerto de garçons"],
      ["web.fin.fornecedores", "Cadastrar fornecedores", "Financeiro › Fornecedores"],
      ["web.fin.contas", "Cadastrar contas bancárias e caixas", "Financeiro › Contas bancárias"],
      ["web.fin.categorias", "Categorias financeiras e linha no DRE", "Financeiro › Categorias"],
      ["web.fin.formas", "Formas de pagamento, taxas e prazos", "Financeiro › Formas de pagamento"],
    ]),
    m("Relatórios", [
      ["web.rel.vendas", "Vendas por período", "Relatórios › Vendas"],
      ["web.rel.pagamentos", "Vendas por forma de pagamento", "Relatórios › Pagamentos"],
      ["web.rel.itens", "Itens vendidos", "Relatórios › Itens vendidos"],
      ["web.rel.resultado", "Resultado do mês comparado ao anterior", "Relatórios › Resultado do mês"],
      ["web.rel.fluxo", "Fluxo de caixa", "Relatórios › Fluxo de caixa"],
      ["web.rel.dre", "DRE", "Relatórios › DRE"],
      ["web.rel.caixas", "Histórico de caixas", "Relatórios › Caixas"],
      ["web.rel.cancelamentos", "Cancelamentos, com motivo e quem cancelou", "Relatórios › Cancelamentos"],
    ]),
    m("Estoque", [
      ["web.estoque.ingredientes", "Ingredientes, com entrada, saída e contagem", "Estoque › Ingredientes"],
      ["web.estoque.compras", "Lista de compras pelo estoque mínimo", "Estoque › Lista de compras"],
      ["web.estoque.ficha", "Ficha técnica com custo e margem", "Estoque › Ficha técnica"],
      ["web.estoque.notas", "Notas de entrada", "Estoque › Notas de entrada"],
      ["web.estoque.ordens", "Ordens de compra", "Estoque › Ordens de compra"],
      ["web.estoque.movimentos", "Movimentações e consumo por ingrediente", "Estoque › Movimentações e Consumo"],
      ["web.estoque.grupos", "Grupos de ingredientes e CMV", "Estoque › Grupos"],
    ]),
    m("Loja", [
      ["web.loja.dados", "Nome, contato, endereço e horário", "Loja › Dados da loja"],
      ["web.loja.salao", "Taxa de serviço e mesas do salão", "Loja › Salão"],
      ["web.loja.fiscal", "Dados fiscais", "Loja › Dados fiscais"],
      ["web.loja.cadastros", "Motivos de cancelamento, status, turnos e canais de venda", "Loja"],
    ]),
    m("Plano e suporte", [
      ["web.conta.faturas", "Ver o plano e pagar a fatura por Pix", "Plano e suporte › Plano e faturas"],
      ["web.conta.suporte", "Abrir e acompanhar chamados", "Plano e suporte › Suporte"],
    ]),
  ],
};
