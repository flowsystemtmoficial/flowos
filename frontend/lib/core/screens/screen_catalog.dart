// Catálogo das telas que podem ser ligadas/desligadas, por produto.
// Única fonte para o editor, os menus e o bloqueio de rota. Início, Perfil e Sair ficam de fora de propósito.

import '../config/app_config.dart';

class AppScreen {
  final String key;
  final String label;
  final String group;
  final List<String> paths;
  const AppScreen(this.key, this.label, this.group, this.paths);
}

/// Chave do produto no backend; `null` = app interno, sem controle de telas.
String? screenAppFor(Flavor flavor) => switch (flavor) {
      Flavor.barber => 'barberflow',
      Flavor.grillflow => 'grillflow',
      Flavor.fitflow => 'fitflow',
      Flavor.autoflow => 'autoflow',
      Flavor.imobgrowth => 'imobgrowth',
      Flavor.tracker => 'tracker',
      _ => null,
    };

const Map<String, List<AppScreen>> kScreenCatalog = {
  'imobgrowth': [
    AppScreen('indicadores', 'Indicadores', 'Geral', ['/imobgrowth/indicadores']),
    // Estatísticas e Importar planilha só existem no painel web.
    AppScreen('estatisticas', 'Estatísticas', 'Geral', []),
    AppScreen('notificacoes', 'Notificações', 'Geral', ['/imobgrowth/notificacoes']),
    AppScreen('atendimentos', 'Atendimentos', 'Atendimentos', ['/imobgrowth/leads']),
    AppScreen('agenda', 'Agenda', 'Atendimentos', ['/imobgrowth/agenda']),
    AppScreen('clientes', 'Clientes', 'Atendimentos', ['/imobgrowth/clientes']),
    AppScreen('transferir', 'Transferir leads', 'Atendimentos', ['/imobgrowth/transferir']),
    AppScreen('whatsapp', 'WhatsApp', 'Atendimentos', ['/imobgrowth/whatsapp']),
    AppScreen('importar', 'Importar planilha', 'Atendimentos', []),
    AppScreen('contratos_digitais', 'Contratos digitais', 'Atendimentos', ['/imobgrowth/contratos-digitais']),
    AppScreen('imoveis', 'Imóveis', 'Imóveis', ['/imobgrowth/imoveis']),
    AppScreen('comunidade', 'Comunidade', 'Imóveis', ['/imobgrowth/comunidade']),
    AppScreen('gestao.painel', 'Painel', 'Gestão', ['/imobgrowth/gestao/painel']),
    AppScreen('gestao.contratos', 'Contratos', 'Gestão', ['/imobgrowth/gestao/contratos']),
    AppScreen('gestao.cobrancas', 'Cobranças', 'Gestão', ['/imobgrowth/gestao/cobrancas']),
    AppScreen('gestao.repasses', 'Repasses', 'Gestão', ['/imobgrowth/gestao/repasses']),
    AppScreen('gestao.financeiro', 'Financeiro', 'Gestão', ['/imobgrowth/gestao/financeiro']),
    AppScreen('gestao.regua', 'Régua de cobrança', 'Gestão', ['/imobgrowth/gestao/regua']),
    AppScreen('gestao.reajustes', 'Reajustes', 'Gestão', ['/imobgrowth/gestao/reajustes']),
    AppScreen('gestao.dre', 'DRE', 'Gestão', ['/imobgrowth/gestao/dre']),
    AppScreen('gestao.conciliacao', 'Conciliação', 'Gestão', ['/imobgrowth/gestao/conciliacao']),
    AppScreen('gestao.fiscal', 'Fiscal', 'Gestão', ['/imobgrowth/gestao/fiscal']),
    AppScreen('gestao.checklists', 'Checklists', 'Gestão', ['/imobgrowth/gestao/checklists']),
    AppScreen('site', 'Meu site', 'Mais', ['/imobgrowth/site']),
    AppScreen('blog', 'Blog e medição', 'Mais', ['/imobgrowth/conteudo']),
    AppScreen('suporte', 'Suporte', 'Mais', ['/imobgrowth/suporte']),
    AppScreen('equipe', 'Equipe', 'Mais', ['/imobgrowth/equipe']),
    AppScreen('plano', 'Meu plano', 'Mais', ['/imobgrowth/plano']),
    AppScreen('configuracoes', 'Configurações', 'Mais', ['/imobgrowth/configuracoes']),
  ],
  'grillflow': [
    AppScreen('caixa', 'Caixa', 'Vendas', ['/grillflow/caixa']),
    AppScreen('balcao', 'Comanda rápida', 'Vendas', ['/grillflow/balcao']),
    AppScreen('mesas', 'Mesas e comandas', 'Vendas', ['/grillflow/mesas']),
    AppScreen('delivery', 'Delivery', 'Vendas', ['/grillflow/delivery']),
    AppScreen('cardapio', 'Cardápio', 'Loja', [
      '/grillflow/cardapio',
      '/grillflow/novo-item',
      '/grillflow/editar-item',
      '/grillflow/produto',
    ]),
    AppScreen('equipe', 'Equipe', 'Loja', ['/grillflow/equipe']),
    AppScreen('estoque', 'Estoque', 'Loja', ['/grillflow/estoque']),
    AppScreen('fiado', 'Fiado', 'Loja', ['/grillflow/fiado']),
    AppScreen('retaguarda', 'Retaguarda PDV', 'Loja', ['/grillflow/retaguarda']),
    AppScreen('financeiro', 'Financeiro e relatórios', 'Gestão', ['/grillflow/financeiro', '/grillflow/relatorio']),
    AppScreen('planos', 'Planos', 'Conta', ['/grillflow/plans']),
    AppScreen('preferencias', 'Preferências', 'Conta', ['/settings/preferences']),
    AppScreen('suporte', 'Suporte', 'Conta', ['/grillflow/suporte']),
  ],
  'barberflow': [
    AppScreen('equipe', 'Equipe', 'Negócio', ['/members', '/barbers/new', '/admins/new']),
    AppScreen('servicos', 'Serviços', 'Negócio', ['/members/services']),
    AppScreen('agendamentos', 'Agendamentos', 'Agenda', ['/appointments', '/dashboard/new']),
    AppScreen('site', 'Site de agendamento', 'Agenda', ['/settings/booking-site']),
    AppScreen('horarios', 'Horário de funcionamento', 'Agenda', ['/settings/business_hours']),
    AppScreen('financeiro', 'Financeiro', 'Gestão', ['/finance']),
    AppScreen('comissoes', 'Comissões', 'Gestão', ['/settings/commissions']),
    AppScreen('notificacoes', 'Notificações', 'Conta', ['/notifications']),
    AppScreen('planos', 'Planos de assinatura', 'Conta', ['/plans']),
    AppScreen('preferencias', 'Preferências', 'Conta', ['/settings/preferences']),
    AppScreen('suporte', 'Suporte', 'Conta', ['/settings/support']),
  ],
  'tracker': [
    AppScreen('mapa', 'Mapa', 'Rastreamento', ['/map']),
    AppScreen('historico', 'Histórico', 'Rastreamento', ['/history']),
    AppScreen('comandos', 'Comandos', 'Rastreamento', ['/commands']),
    AppScreen('cercas', 'Cercas', 'Rastreamento', ['/geofences']),
    AppScreen('veiculos', 'Veículos', 'Rastreamento', ['/vehicles', '/edit-vehicle']),
    AppScreen('planos', 'Planos e faturas', 'Conta', ['/billing']),
    AppScreen('preferencias', 'Preferências', 'Conta', ['/settings/preferences']),
    AppScreen('suporte', 'Suporte', 'Conta', ['/settings/support']),
  ],
  'autoflow': [
    AppScreen('veiculos', 'Veículos', 'Loja', ['/autoflow/veiculos']),
    AppScreen('clientes', 'Clientes', 'Loja', ['/autoflow/clientes']),
    AppScreen('vendas', 'Vendas', 'Loja', ['/autoflow/vendas']),
    AppScreen('financeiro', 'Financeiro', 'Gestão', ['/autoflow/financeiro']),
  ],
  'fitflow': [
    AppScreen('membros', 'Membros', 'Gestão', ['/admin/academia/membros']),
    AppScreen('turmas', 'Turmas e horários', 'Gestão', ['/admin/academia/turmas']),
    AppScreen('planos', 'Planos e cupons', 'Gestão', ['/admin/academia/planos']),
    AppScreen('eventos', 'Eventos e graduações', 'Gestão', ['/admin/academia/eventos']),
    AppScreen('loja', 'Loja online', 'Gestão', ['/admin/academia/loja']),
    AppScreen('patrocinadores', 'Patrocinadores', 'Gestão', ['/admin/academia/patrocinadores']),
    AppScreen('tutoriais', 'Tutoriais e aulas', 'Gestão', ['/admin/academia/tutoriais']),
    AppScreen('financeiro', 'Financeiro', 'Gestão', ['/admin/financeiro']),
    AppScreen('atendimento', 'Atendimento (WhatsApp)', 'Operação',
        ['/admin/painel/operacao/atendimento', '/admin/operacao/atendimento']),
    AppScreen('pipeline', 'Pipeline', 'Operação', ['/admin/painel/operacao/pipeline', '/admin/operacao/pipeline']),
    AppScreen('contatos', 'Contatos', 'Operação', ['/admin/painel/operacao/contatos', '/admin/operacao/contatos']),
    AppScreen('agenda', 'Agenda operacional', 'Operação', ['/admin/painel/operacao/agenda', '/admin/operacao/agenda']),
    AppScreen('config_operacao', 'Configurações da operação', 'Operação',
        ['/admin/painel/operacao/configuracoes', '/admin/operacao/configuracoes']),
    AppScreen('automacao', 'Automação WhatsApp', 'Operação', ['/admin/academia/automacao-whatsapp']),
    AppScreen('evolucao', 'Minha evolução', 'Painel', ['/admin/painel/evolucao']),
    AppScreen('mentor', 'Mentor IA', 'Painel', ['/admin/painel/mentor']),
    AppScreen('memoria', 'Memória da IA', 'Painel', ['/admin/painel/memoria']),
    AppScreen('metricas', 'Visão geral e BI', 'Painel', ['/admin/painel/metricas']),
    AppScreen('notificacoes', 'Notificações', 'Painel', ['/admin/painel/notificacoes']),
    AppScreen('compartilhar', 'Compartilhar portal', 'Painel', ['/admin/painel/compartilhar']),
    AppScreen('aluno.treinar', 'Treinar', 'Aluno', ['/aluno/treinar']),
    AppScreen('aluno.eventos', 'Eventos', 'Aluno', ['/aluno/eventos']),
    AppScreen('aluno.loja', 'Loja', 'Aluno', ['/aluno/loja']),
  ],
};

/// Tela dona do caminho (o prefixo mais longo vence), ou `null` se ela não é controlável.
AppScreen? screenForPath(String app, String path) {
  final clean = path.split('?').first;
  AppScreen? found;
  var length = 0;
  for (final screen in kScreenCatalog[app] ?? const <AppScreen>[]) {
    for (final p in screen.paths) {
      if (p.length > length && (clean == p || clean.startsWith('$p/'))) {
        found = screen;
        length = p.length;
      }
    }
  }
  return found;
}
