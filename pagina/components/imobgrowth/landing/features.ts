import {
  BarChart3,
  Bot,
  FileText,
  KanbanSquare,
  KeyRound,
  Network,
  Rss,
  Sparkles,
  Users,
  type LucideIcon,
} from "lucide-react";

/** Recursos com página própria em /recursos/<slug>. O menu "Soluções" e as páginas leem daqui. */
export type Feature = {
  slug: string;
  icon: LucideIcon;
  group: "Atrair" | "Vender" | "IA e gestão";
  /** Nome e frase curta no menu. */
  label: string;
  menuText: string;
  /** Título e descrição para o Google. */
  seoTitle: string;
  description: string;
  title: string;
  text: string;
  blocks: [title: string, text: string][];
  /** Condição comercial: adicional, plano ou contrato à parte. */
  note?: string;
  /** Ainda não disponível: ganha o selo "Em breve" e o texto fica no futuro. */
  soon?: boolean;
};

export const FEATURES: Feature[] = [
  {
    slug: "portais",
    icon: Rss,
    group: "Atrair",
    label: "Portais",
    soon: true,
    menuText: "ZAP, VivaReal e OLX sem recadastrar",
    seoTitle: "Integração com portais imobiliários (em breve)",
    description: "Em breve: cadastre o imóvel uma vez e envie por feed para ZAP, VivaReal e OLX.",
    title: "Cadastre uma vez, anuncie nos portais.",
    text: "O mesmo cadastro que alimenta o seu site vai poder seguir para os portais por feed, sem digitar tudo de novo.",
    blocks: [
      ["Um cadastro só", "Fotos, valores, características e endereço ficam num lugar e vão servir ao site e ao feed."],
      ["Feed para os principais portais", "O ImobGrowth vai gerar o feed de imóveis para ZAP, VivaReal e OLX."],
      ["Lead direto no funil", "Os contatos do Grupo OLX vão entrar no funil, junto dos que chegam pelo site e pelo WhatsApp."],
      ["Origem de cada contato", "Você vai ver de onde o cliente veio e comparar o que cada canal traz."],
    ],
    note: "Em breve. O contrato com cada portal é feito à parte, e as regras de publicação são as do portal.",
  },
  {
    slug: "comunidade",
    icon: Network,
    group: "Atrair",
    label: "Comunidade",
    menuText: "Parcerias com outros clientes",
    seoTitle: "Parceria entre corretores e imobiliárias",
    description: "Compartilhe imóveis com outros clientes do ImobGrowth e faça parcerias com percentual combinado.",
    title: "Mais imóveis para oferecer, em parceria.",
    text: "Na Comunidade, clientes do ImobGrowth compartilham imóveis entre si. Quem tem o comprador encontra quem tem o imóvel.",
    blocks: [
      ["Você escolhe o que entra", "Só aparece o imóvel que o gestor decidir compartilhar, e ele sai quando o gestor quiser."],
      ["Parceria à vista", "Cada imóvel pode informar o percentual de parceria oferecido."],
      ["Dados sensíveis protegidos", "Endereço, CEP, proprietário e observações internas não são mostrados."],
      ["Contato direto", "Nome, CRECI e WhatsApp de quem anunciou aparecem para você combinar a parceria."],
    ],
  },
  {
    slug: "funil-e-agenda",
    icon: KanbanSquare,
    group: "Vender",
    label: "Funil e agenda",
    menuText: "Cada lead com etapa e retorno",
    seoTitle: "CRM imobiliário com funil e agenda",
    description: "Funil de atendimentos, histórico de cada cliente e agenda de visitas e retornos.",
    title: "Nenhum interessado esquecido.",
    text: "Cada contato fica com nome, imóvel de interesse, etapa e o próximo passo marcado.",
    blocks: [
      ["Funil por etapa", "Novo, em contato, visita, proposta, fechado ou perdido."],
      ["Agenda de visitas e retornos", "O que está marcado para hoje e o que ficou atrasado aparecem para cada corretor."],
      ["Histórico do cliente", "Conversas, visitas e anotações ficam no atendimento, e não só no celular de alguém."],
      ["Imóveis que combinam", "O sistema sugere imóveis da carteira pelo bairro, tipo, quartos e preço que o cliente procura."],
    ],
  },
  {
    slug: "equipe",
    icon: Users,
    group: "Vender",
    label: "Equipe e roleta",
    menuText: "Distribua leads entre corretores",
    seoTitle: "Distribuição de leads para a equipe",
    description: "Roleta de leads, acesso por corretor e ranking da equipe para imobiliárias.",
    title: "Cada lead com um responsável.",
    text: "Cada corretor entra com o próprio acesso, e o gestor enxerga quem está atendendo o quê.",
    blocks: [
      ["Roleta de leads", "O contato novo vai para quem está há mais tempo sem receber."],
      ["Repasse por demora", "A roleta pode passar o lead adiante quando ninguém responde no prazo."],
      ["Visão por perfil", "O corretor vê os próprios atendimentos. O gestor vê todos e pode transferir."],
      ["Ranking da equipe", "Acompanhe quem atende, visita e fecha."],
    ],
  },
  {
    slug: "propostas",
    icon: FileText,
    group: "Vender",
    label: "Propostas e comissões",
    menuText: "Da proposta ao fechamento",
    seoTitle: "Propostas e comissões imobiliárias",
    description: "Registre propostas e contrapropostas junto do imóvel e do lead, com a comissão calculada.",
    title: "Proposta e comissão fora da planilha.",
    text: "O que foi ofertado, o que foi respondido e quanto cada venda paga ficam junto do atendimento.",
    blocks: [
      ["Propostas e contrapropostas", "Cada oferta fica registrada no atendimento, com o imóvel ligado a ela."],
      ["Comissão calculada", "A comissão sai junto da proposta, sem conta por fora."],
      ["Pendências à vista", "Você acompanha as propostas que ainda aguardam decisão."],
      ["Histórico para conferir", "Dá para voltar ao que foi combinado sem procurar em conversa de WhatsApp."],
    ],
  },
  {
    slug: "indicadores",
    icon: BarChart3,
    group: "Vender",
    label: "Indicadores",
    menuText: "O que vende e onde trava",
    seoTitle: "Indicadores para imobiliária",
    description: "Visualizações, origem dos leads, imóveis mais vistos e tempo de resposta da equipe.",
    title: "Saiba o que está trazendo cliente.",
    text: "Números do site e do atendimento para decidir onde anunciar e quem precisa de ajuda.",
    blocks: [
      ["Visualizações do site", "Quantas vezes a página inicial e os imóveis foram vistos no período."],
      ["Imóveis mais vistos", "Quais chamam atenção e quantos contatos cada um gerou."],
      ["Origem e campanha", "De onde vêm os leads e o que cada campanha trouxe."],
      ["Tempo de resposta", "Quanto a equipe demora para responder e quem está sem resposta."],
    ],
  },
  {
    slug: "assistente-whatsapp",
    icon: Bot,
    group: "IA e gestão",
    label: "Assistente no WhatsApp",
    soon: true,
    menuText: "Vai responder quem chama fora de hora",
    seoTitle: "Assistente de IA no WhatsApp para imobiliária (em breve)",
    description: "Em breve: o assistente virtual vai atender o contato novo, entender o que ele procura e passar o resumo ao corretor.",
    title: "Chegou fora de hora? O cliente vai ser atendido.",
    text: "O assistente vai receber o contato novo, perguntar o que ele procura usando os seus imóveis e passar para o corretor com um resumo.",
    blocks: [
      ["Vai se apresentar como virtual", "O cliente vai saber que está falando com um assistente."],
      ["Vai usar a sua carteira", "As perguntas e as respostas vão partir dos imóveis que você cadastrou."],
      ["Não vai negociar nem marcar data", "Preço e visita continuam com o corretor."],
      ["Vai sair quando você entrar", "Assim que alguém da equipe responder, o assistente deixa a conversa."],
    ],
    note: "Em breve, como adicional.",
  },
  {
    slug: "claude-e-chatgpt",
    icon: Sparkles,
    group: "IA e gestão",
    label: "Claude e ChatGPT",
    menuText: "Pergunte sobre os seus dados",
    seoTitle: "Conecte o CRM imobiliário ao Claude e ao ChatGPT",
    description: "Pergunte em português sobre leads, corretores e imóveis, com os dados do seu CRM, pelo padrão MCP.",
    title: "Pergunte à IA sobre a sua imobiliária.",
    text: "Conecte o ImobGrowth à sua conta do Claude ou do ChatGPT. A resposta sai dos dados do seu CRM, pelo padrão MCP.",
    blocks: [
      ["Desempenho dos corretores", "Leads, fechamentos, conversão e tempo de resposta de cada um."],
      ["Origem das vendas", "Quais canais trazem cliente e quais motivos fazem perder."],
      ["Onde o funil trava", "Atendimentos parados, sem retorno agendado e propostas esperando."],
      ["Só leitura", "A IA consulta e não altera nada. Só o gestor gera o endereço de conexão, e desliga quando quiser."],
    ],
    note: "Você usa a sua própria conta do Claude ou do ChatGPT. Os clientes aparecem apenas pelo primeiro nome.",
  },
  {
    slug: "gestao-de-locacao",
    icon: KeyRound,
    group: "IA e gestão",
    label: "Gestão de locação",
    menuText: "Contratos, cobranças e repasses",
    seoTitle: "Sistema de gestão de locação para imobiliárias",
    description: "Contratos de aluguel, boleto e Pix, reajustes, repasses ao proprietário e financeiro.",
    title: "Do contrato ao repasse, no mesmo sistema.",
    text: "A administração dos aluguéis junto do CRM: quem deve, o que venceu e quanto cada proprietário recebe.",
    blocks: [
      ["Contratos e parcelas", "Crie o contrato, gere as parcelas e acompanhe os que estão perto de terminar."],
      ["Cobranças", "Boleto e Pix pela sua conta Asaas, com lembrete por e-mail ao inquilino e controle dos atrasos."],
      ["Reajustes e repasses", "Aplique o reajuste no contrato e gere o demonstrativo de repasse ao proprietário."],
      ["Financeiro", "Contas a pagar e receber, fluxo de caixa, DRE e conciliação bancária."],
    ],
    note: "Incluído no plano. O relatório fiscal serve para conferência do contador e não é o arquivo no leiaute da Receita.",
  },
];

export function findFeature(slug: string) {
  return FEATURES.find((f) => f.slug === slug);
}
