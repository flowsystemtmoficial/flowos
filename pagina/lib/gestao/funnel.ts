// Funil de vendas (`alinhamento:listFunis|saveFunil|deleteFunil`). Espelha data/funil_vendas.dart.
import { P } from "@/lib/gestao/product";
import { money } from "@/lib/gestao/tenants";

export type CheckItem = { t: string; ok: boolean };
export type Stage = {
  id: string; nome: string; medida: string; taxa: number | null; real: number | null; venda: boolean; lead: boolean;
  fixa: number | null; dias: number; checklist: CheckItem[]; link: string; notas: string; tarefa: boolean;
};
export type Funnel = {
  id: string; kind: string; infra: string; nome: string; estrategia: string; descricao: string; status: string; dataD: string;
  vendas: number; ticket: number; investimento: number; investimentoReal: number; proximoId: string; funcionou: string; mudar: string;
  etapas: Stage[];
};

export const STATUS: Record<string, string> = { rascunho: "Rascunho", rodando: "Rodando", encerrado: "Encerrado" };
export const STATUS_COLOR: Record<string, string> = { rascunho: "#94A3B8", rodando: "#10B981", encerrado: "#38BDF8" };

export const newStage = (nome: string, extra: Partial<Stage> = {}): Stage => ({
  id: `e${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`,
  nome, medida: "", taxa: null, real: null, venda: false, lead: false, fixa: null, dias: 0, checklist: [], link: "", notas: "", tarefa: false,
  ...extra,
});

const num = (v: unknown) => (v === null || v === undefined || v === "" || Number.isNaN(Number(v)) ? null : Number(v));

export function parseFunnel(j: Record<string, unknown>): Funnel {
  const s = (k: string, d = "") => String(j[k] ?? d);
  return {
    id: s("id"), kind: s("kind", "funil"), infra: s("infra"), nome: s("nome"), estrategia: s("estrategia", "custom"), descricao: s("descricao"),
    status: s("status") in STATUS ? s("status") : "rascunho", dataD: s("dataD"), vendas: num(j.vendas) ?? 0, ticket: num(j.ticket) ?? 0,
    investimento: num(j.investimento) ?? 0, investimentoReal: num(j.investimentoReal) ?? 0, proximoId: s("proximoId"),
    funcionou: s("funcionou"), mudar: s("mudar"),
    etapas: ((j.etapas as Record<string, unknown>[] | undefined) ?? []).map((e) => newStage(String(e.nome ?? ""), {
      id: String(e.id ?? ""), medida: String(e.medida ?? ""), taxa: num(e.taxa), real: num(e.real), venda: e.venda === true, lead: e.lead === true,
      fixa: num(e.fixa), dias: num(e.dias) ?? 0, link: String(e.link ?? ""), notas: String(e.notas ?? ""), tarefa: e.tarefa === true,
      checklist: ((e.checklist as CheckItem[] | undefined) ?? []).map((c) => ({ t: String(c.t ?? ""), ok: c.ok === true })),
    })),
  };
}

export function toPayload(f: Funnel) {
  const { id, ...rest } = f;
  return {
    ...rest,
    ...(id ? { id } : {}),
    nome: f.nome.trim() || "Funil sem nome",
    etapas: f.etapas.map((e) => ({ ...e, nome: e.nome.trim() || "Etapa", checklist: e.checklist.filter((c) => c.t.trim()) })),
  };
}

/** Cópia sem resultados: números reais, tarefas e marcações zerados. */
export const copyFunnel = (f: Funnel, patch: Partial<Funnel>): Funnel => ({
  ...f, id: "", kind: "funil", status: "rascunho", dataD: "", investimentoReal: 0, proximoId: "", funcionou: "", mudar: "",
  etapas: f.etapas.map((e) => newStage(e.nome, { ...e, id: newStage("").id, real: null, tarefa: false, checklist: e.checklist.map((c) => ({ t: c.t, ok: false })) })),
  ...patch,
});

export const saleIndex = (f: Funnel) => {
  const i = f.etapas.findIndex((e) => e.venda);
  if (i >= 0) return i;
  const last = f.etapas.map((e) => e.fixa == null).lastIndexOf(true);
  return last >= 0 ? last : f.etapas.length - 1;
};

/** Meta reversa: quanto precisa entrar em cada etapa para chegar nas vendas desejadas. */
export function targets(f: Funnel) {
  const r: (number | null)[] = f.etapas.map(() => null);
  const s = saleIndex(f);
  if (s >= 0 && f.vendas > 0) {
    let v = f.vendas;
    r[s] = v;
    for (let i = s; i > 0; i--) {
      const rate = f.etapas[i].taxa ?? 100;
      v = v / ((rate <= 0 ? 100 : rate) / 100);
      r[i - 1] = Math.ceil(v);
    }
    v = f.vendas;
    for (let i = s + 1; i < f.etapas.length; i++) {
      v = (v * (f.etapas[i].taxa ?? 100)) / 100;
      r[i] = Math.ceil(v);
    }
  }
  return r.map((v, i) => f.etapas[i].fixa ?? v);
}

export function realRate(f: Funnel, i: number) {
  if (i <= 0 || f.etapas[i].fixa != null) return null;
  const before = f.etapas[i - 1].real, now = f.etapas[i].real;
  return before == null || now == null || before <= 0 ? null : (now / before) * 100;
}

export function bottleneck(f: Funnel) {
  let worst: number | null = null, lowest = 1;
  for (let i = 1; i < f.etapas.length; i++) {
    const real = realRate(f, i), rate = f.etapas[i].taxa;
    if (real == null || rate == null || rate <= 0) continue;
    if (real / rate < lowest) {
      lowest = real / rate;
      worst = i;
    }
  }
  return worst;
}

export const realSales = (f: Funnel) => f.etapas[saleIndex(f)]?.real ?? 0;

/** Data da etapa: dia D + dias (AAAA-MM-DD). */
export function stageDate(f: Funnel, e: Stage) {
  if (!f.dataD) return "";
  const d = new Date(`${f.dataD}T12:00:00`);
  d.setDate(d.getDate() + e.dias);
  return d.toLocaleDateString("sv-SE");
}

export type Phase = "atrair" | "vender" | "reter";

/** As três fases da máquina; `seed` é a estratégia sugerida quando a fase está vazia. */
export const PHASES: Record<Phase, { nome: string; pergunta: string; seed: string }> = {
  atrair: { nome: "Atrair", pergunta: "Como o cliente chega?", seed: "prospeccao" },
  vender: { nome: "Vender", pergunta: "Onde o dinheiro entra?", seed: "lowticket" },
  reter: { nome: "Reter e indicar", pergunta: "Por que ele fica e traz outro?", seed: "renovacao" },
};

export const phaseOf = (f: Funnel): Phase =>
  f.estrategia === "renovacao" ? "reter" : ["webinario", "lowticket", "aplicacao"].includes(f.estrategia) ? "vender" : "atrair";

export const strategyColor = (f: Funnel) => STRATEGIES[f.estrategia]?.cor ?? "#A78BFA";

/** Dias que faltam para o dia D (negativo: já passou). */
export function daysToD(f: Funnel) {
  if (!f.dataD) return null;
  const today = new Date();
  today.setHours(12, 0, 0, 0);
  return Math.round((new Date(`${f.dataD}T12:00:00`).getTime() - today.getTime()) / 86_400_000);
}

export const countdown = (days: number) => (days === 0 ? "Dia D é hoje" : days > 0 ? `D-${days}` : `D+${-days}`);

/** Primeiro item aberto do checklist, na ordem do cronograma. */
export function nextTask(f: Funnel) {
  for (const stage of [...f.etapas].sort((a, b) => a.dias - b.dias)) {
    const item = stage.checklist.find((c) => !c.ok);
    if (item) return { stage, task: item.t };
  }
  return null;
}

export type Move = { id: string | null; titulo: string; detalhe: string; botao: string; alerta?: boolean };

/** A próxima jogada: atacar gargalo, executar o que está rodando ou ligar o rascunho mais barato. */
export function nextMove(funnels: Funnel[]): Move {
  const running = funnels.filter((f) => f.status === "rodando");
  for (const f of running) {
    const i = bottleneck(f);
    if (i == null) continue;
    return {
      id: f.id, alerta: true, botao: "Atacar o gargalo",
      titulo: `Destrave "${f.etapas[i].nome}" em ${f.nome}`,
      detalhe: `Converteu ${Math.round(realRate(f, i)!)}% e o esperado era ${Math.round(f.etapas[i].taxa!)}%.`,
    };
  }
  if (running.length) {
    // O dia D mais próximo que ainda não passou vem primeiro.
    const rank = (f: Funnel) => {
      const d = daysToD(f);
      return d == null ? Number.MAX_SAFE_INTEGER : d >= 0 ? d : 100_000 - d;
    };
    const f = [...running].sort((a, b) => rank(a) - rank(b))[0];
    const next = nextTask(f);
    const d = daysToD(f);
    return {
      id: f.id, botao: "Executar agora",
      titulo: next ? next.task : `Atualize os números reais de ${f.nome}`,
      detalhe: [f.nome, next?.stage.nome, d != null && countdown(d)].filter(Boolean).join(" · "),
    };
  }
  const drafts = funnels.filter((f) => f.status === "rascunho");
  if (drafts.length) {
    const f = [...drafts].sort((a, b) => a.investimento - b.investimento || b.vendas * b.ticket - a.vendas * a.ticket)[0];
    return {
      id: f.id, botao: "Ligar este funil",
      titulo: `Ligue "${f.nome}"`,
      detalhe: `É o rascunho de menor investimento (${money(f.investimento)}) e pode trazer ${money(f.vendas * f.ticket)}. Defina o Dia D e mude para Rodando.`,
    };
  }
  if (funnels.length) {
    return { id: funnels[0].id, botao: "Rodar de novo", titulo: `Abra uma nova edição de "${funnels[0].nome}"`, detalhe: "Todos os funis estão encerrados." };
  }
  return { id: null, botao: "Criar funil", titulo: "Monte o primeiro funil", detalhe: "Escolha uma estratégia pronta e diga quantas vendas quer." };
}

type Seed = [string, string, Partial<Stage>, string[]];
type Strategy = { nome: string; descricao: string; cor: string; etapas: () => Stage[] };

const strategy = (nome: string, descricao: string, cor: string, seeds: Seed[]): Strategy => ({
  nome, descricao, cor,
  etapas: () => seeds.map(([n, medida, extra, todo]) => newStage(n, { medida, ...extra, checklist: todo.map((t) => ({ t, ok: false })) })),
});

export const STRATEGIES: Record<string, Strategy> = {
  webinario: strategy("Webinário", "Enche um grupo, entrega ao vivo, vende um low ticket e colhe cases.", "#8B5CF6", [
    ["Criativos", "cliques", { dias: -12 }, ["Escrever 3 ganchos", "Gravar os vídeos", "Subir os anúncios"]],
    ["LP de inscrição", "inscritos", { taxa: 25, dias: -14, lead: true }, ["Promessa e data na primeira dobra", "Formulário com WhatsApp", "Testar no celular"]],
    ["Grupo de WhatsApp", "entraram no grupo", { taxa: 60, dias: -10 }, ["Mensagem de boas-vindas", "Aquecimento diário", "Lembretes de 24h e 1h antes"]],
    ["Ao vivo", "assistiram", { taxa: 35 }, ["Roteiro do conteúdo", "Testar áudio e link", "Gravar a transmissão"]],
    ["Pitch (low ticket)", "compras", { taxa: 5, venda: true }, ["Oferta e bônus de quem está ao vivo", "Checkout testado", "Prazo da oferta"]],
    ["Selecionar 3 para cases", "cases", { fixa: 3, dias: 14 }, ["Escolher 3 compradores", "Acompanhar de perto", "Registrar antes e depois"]],
  ]),
  renovacao: strategy("Renovação", "Mostra o resultado antes de o contrato vencer e pede indicação depois.", "#10B981", [
    ["Clientes a vencer", "clientes", { dias: -30 }, ["Listar quem vence no período", "Marcar quem está em risco"]],
    ["Balanço de resultados", "balanços enviados", { taxa: 100, dias: -25 }, ["Juntar números do cliente", "Enviar resumo de 1 página"]],
    ["Convite para conversa", "responderam", { taxa: 70, dias: -20 }, ["Mensagem pessoal com 2 horários"]],
    ["Conversa de renovação", "conversas", { taxa: 80, dias: -15 }, ["Ouvir o que faltou", "Apresentar o próximo ciclo"]],
    ["Renovado", "renovações", { taxa: 75, dias: -7, venda: true }, ["Bônus de fidelidade", "Novo contrato"]],
    ["Pedir indicação", "indicações", { taxa: 30, dias: 7 }, ["Pedir 2 nomes", "Agradecer quem indicou"]],
  ]),
  captacao: strategy("Captação de lead", "Troca uma isca pelo contato e aquece até o lead ficar pronto.", "#38BDF8", [
    ["Criativos", "cliques", { dias: -7 }, ["3 ganchos sobre a dor", "Subir os anúncios"]],
    ["LP com isca", "leads", { taxa: 30, dias: -10, lead: true }, ["Criar a isca digital", "Montar a página de captura"]],
    ["Obrigado + WhatsApp", "no WhatsApp", { taxa: 60, dias: -10 }, ["Entregar a isca", "Chamar para o WhatsApp"]],
    ["Nutrição", "responderam", { taxa: 40, dias: 3 }, ["Sequência de 5 mensagens", "Um caso real"]],
    ["Lead qualificado", "qualificados", { taxa: 30, dias: 7, venda: true }, ["Definir o que é qualificado", "Passar para a venda"]],
  ]),
  lowticket: strategy("Funil de low ticket", "Oferta barata que paga o anúncio e leva à oferta principal.", "#F59E0B", [
    ["Criativos", "cliques", { dias: -7 }, ["Mostrar o produto em uso", "Subir os anúncios"]],
    ["Página de vendas", "visitas", { taxa: 80, dias: -10 }, ["Promessa, prova e garantia", "Medir carregamento no celular"]],
    ["Checkout", "checkouts iniciados", { taxa: 10, dias: -10, lead: true }, ["Pix e cartão", "Recuperar checkout abandonado"]],
    ["Compra", "compras", { taxa: 50, venda: true }, ["Entrega automática", "Mensagem de boas-vindas"]],
    ["Order bump / Upsell", "adicionais", { taxa: 25 }, ["Item que completa a compra"]],
    ["Oferta principal", "vendas da principal", { taxa: 5, dias: 14 }, ["Convite após o primeiro resultado"]],
  ]),
  prospeccao: strategy("Prospecção ativa", "Você vai atrás: lista certa, abordagem, diagnóstico e proposta.", "#EC4899", [
    ["Lista (ICP)", "contatos", { dias: -7 }, ["Definir o cliente ideal", "Montar a lista (ex.: Google Maps)"]],
    ["Abordagem", "abordados", { taxa: 100 }, ["Mensagem curta sobre a dor", "Ritmo diário"]],
    ["Resposta", "responderam", { taxa: 20, dias: 2, lead: true }, ["Follow-up em 2 e 5 dias"]],
    ["Diagnóstico", "reuniões", { taxa: 40, dias: 5 }, ["Perguntas do diagnóstico", "Anotar a dor nas palavras da pessoa"]],
    ["Proposta", "propostas", { taxa: 70, dias: 7 }, ["Enviar em até 24h"]],
    ["Fechamento", "clientes", { taxa: 25, dias: 14, venda: true }, ["Tratar objeções", "Assinar e iniciar"]],
  ]),
  presencial: P.id === "fightgrowth" ? strategy("Prospecção presencial", "Abordagem no WhatsApp e conversa com o mestre na academia, fora do horário de treino.", "#F97316", [
    ["Lista", "academias com WhatsApp", { dias: -14 }, ["Varrer território em CRM › Leads", "Completar com Instagram e federações locais"]],
    ["Abordagem", "mensagens enviadas", {
      taxa: 100, dias: -7,
      notas: "Oi, [nome], sou o Gabriel. Tenho um sistema para academia de luta: alunos, graduação e mensalidades no celular. Posso mostrar em 15 minutos, fora do horário de treino?",
    }, ["15 a 20 mensagens por dia"]],
    ["Resposta", "responderam", { taxa: 20, dias: -5, lead: true }, ["Retorno em 2 e 5 dias", "Marcar a visita"]],
    ["Visita com demonstração", "visitas", { taxa: 40 }, ["Mostrar uma cobrança do começo ao fim", "Anotar as objeções"]],
    ["Piloto", "academias em piloto", { taxa: 60 }, ["Cadastrar turmas e alunos junto", "Acompanhar a primeira mensalidade"]],
    ["Pagamento", "clientes", { taxa: 50, dias: 7, venda: true }, ["Cobrar quem está no piloto", "Enviar o Pix"]],
    ["Indicação", "nomes indicados", { taxa: 40, dias: 14 }, ["Pedir 2 nomes", "Agradecer quem indicou"]],
  ]) : P.id === "chefgrowth" ? strategy("Prospecção presencial", "Abordagem no WhatsApp e demonstração no salão, fora do horário de pico.", "#F97316", [
    ["Lista", "restaurantes com WhatsApp", { dias: -14 }, ["Varrer território em CRM › Leads", "Completar com Instagram e iFood"]],
    ["Abordagem", "mensagens enviadas", {
      taxa: 100, dias: -7,
      notas: "Oi, [nome], sou o Gabriel. Tenho um sistema de caixa e pedidos para restaurante. Posso mostrar em 15 minutos, fora do horário de movimento?",
    }, ["15 a 20 mensagens por dia, entre o almoço e o jantar"]],
    ["Resposta", "responderam", { taxa: 20, dias: -5, lead: true }, ["Retorno em 2 e 5 dias", "Marcar a visita"]],
    ["Visita com demonstração", "visitas", { taxa: 40 }, ["Mostrar um pedido do salão até o caixa", "Anotar as objeções"]],
    ["Teste", "restaurantes testando", { taxa: 60 }, ["Cadastrar o cardápio junto", "Acompanhar o primeiro dia de vendas"]],
    ["Pagamento", "clientes", { taxa: 50, dias: 7, venda: true }, ["Cobrar quem está no teste", "Enviar o Pix"]],
    ["Indicação", "nomes indicados", { taxa: 40, dias: 14 }, ["Pedir 2 nomes", "Agradecer quem indicou"]],
  ]) : strategy("Prospecção presencial", "Catálogo pronto em 20 minutos: abordagem no WhatsApp e demonstração no fim de semana.", "#F97316", [
    ["Lista", "corretores com WhatsApp", { dias: -14 }, ["Varrer território em CRM › Leads", "Completar com Instagram e plantões de loteamento", "Se faltar gente, incluir imobiliárias pequenas e cidades vizinhas"]],
    ["Abordagem", "mensagens enviadas", {
      taxa: 100, dias: -7,
      notas: "Oi, [nome], sou o Gabriel, aqui de Itapipoca. Vi que você trabalha com [lotes/casas]. Monto um catálogo com seu nome e Creci, com seus imóveis num link só. Posso te mostrar no sábado, 20 minutos?",
    }, ["Sexta à noite: 15 a 20 mensagens"]],
    ["Resposta", "responderam", {
      taxa: 30, dias: -5, lead: true,
      notas: "Retorno em 2 e 5 dias: [nome], montei um exemplo de como fica. Quer ver?\n\nMenos de 3 respostas em 20 abordagens: trocar a mensagem.",
    }, ["Retorno em 2 e 5 dias", "Confirmar a visita na sexta"]],
    ["Visita com demonstração", "visitas", {
      taxa: 40,
      notas: "Não prometer assistente de WhatsApp nem portais. 5 visitas sem teste: o problema é a oferta, anotar a objeção nas palavras do corretor.",
    }, ["Sábado: 2 ou 3 visitas", "Levar um catálogo de exemplo", "Anotar as objeções"]],
    ["Teste de 7 dias", "catálogos no ar", { taxa: 70 }, ["Converter em cliente em CRM > Leads", "Cadastrar 5 imóveis junto", "Marca e Creci no catálogo"]],
    ["Pagamento", "pagaram implantação e 1º mês", {
      taxa: 50, dias: 7, venda: true,
      notas: "Seu catálogo está no ar com [n] imóveis. Para continuar são R$ 97 uma vez e R$ 67 por mês. Te mando o Pix?",
    }, ["Cobrar quem está no teste", "Enviar o Pix"]],
    ["Indicação", "nomes indicados", {
      taxa: 40, dias: 14,
      notas: "Quais dois colegas também vendem lote e poderiam usar?",
    }, ["Pedir 2 nomes", "Agradecer quem indicou"]],
  ]),
  aplicacao: strategy("Aplicação direta", "O interessado se candidata; você só conversa com quem passa na triagem.", "#14B8A6", [
    ["Criativos", "cliques", { dias: -7 }, ["Dizer para quem é e para quem não é", "Subir os anúncios"]],
    ["Página de aplicação", "visitas", { taxa: 85, dias: -10 }, ["Critérios e resultado esperado"]],
    ["Aplicação enviada", "aplicações", { taxa: 10, lead: true }, ["Formulário com perguntas de corte"]],
    ["Triagem", "aprovados", { taxa: 40, dias: 2 }, ["Responder todos em 48h"]],
    ["Call", "calls", { taxa: 70, dias: 4 }, ["Confirmar no dia", "Roteiro da call"]],
    ["Fechamento", "clientes", { taxa: 25, dias: 7, venda: true }, ["Proposta e prazo"]],
  ]),
};

export function aiPrompt(f: Funnel) {
  const s = STRATEGIES[f.estrategia];
  return [
    "Atue como estrategista de marketing de resposta direta e vendas no Brasil.",
    "Melhore o funil de vendas abaixo: seja específico, escreva a copy de cada etapa e aponte o que falta.",
    "",
    `FUNIL: ${f.nome}`,
    `Estratégia: ${s ? `${s.nome}. ${s.descricao}` : "personalizada"}`,
    `Produto: ${P.name} (${P.sectorBr}; cliente: ${P.audience}).`,
    `Contexto: ${f.descricao || "não descrito."}`,
    `Meta: ${Math.round(f.vendas)} vendas, ticket R$ ${f.ticket}, investimento R$ ${f.investimento}.`,
    f.dataD && `Dia D: ${f.dataD}.`,
    f.funcionou && `No ciclo anterior funcionou: ${f.funcionou}`,
    f.mudar && `Precisa mudar: ${f.mudar}`,
    "",
    "ETAPAS ATUAIS (na ordem do caminho do cliente):",
    ...f.etapas.map((e, i) => {
      const real = realRate(f, i);
      return `${i + 1}. ${e.nome} | conta: ${e.medida} | taxa esperada: ${e.taxa ?? "—"}% | D${e.dias >= 0 ? "+" : ""}${e.dias}${real == null ? "" : ` | conversão real: ${real.toFixed(1)}%`}`;
    }),
    "",
    "Responda SOMENTE com JSON neste formato, mantendo os nomes das etapas que continuarem:",
    '{"descricao":"a estratégia em 2 frases","etapas":[{"nome":"","medida":"o que se conta","taxa":25,"dias":-10,"venda":false,"lead":false,"checklist":["tarefa curta"],"copy":"texto pronto para usar"}]}',
    '"taxa" é a conversão (%) vinda da etapa anterior; "dias" é em relação ao dia D; "venda" só na etapa em que o dinheiro entra.',
  ].join("\n");
}

/** Etapas vindas da IA; ignora as sem nome. */
export const parseStages = (raw: Record<string, unknown>[]): Stage[] =>
  raw.filter((e) => String(e?.nome ?? "").trim()).slice(0, 30).map((e) => newStage(String(e.nome).trim(), {
    medida: String(e.medida ?? "").trim(),
    taxa: typeof e.taxa === "number" ? Math.min(100, Math.max(0, e.taxa)) : null,
    dias: typeof e.dias === "number" ? Math.trunc(Math.min(365, Math.max(-365, e.dias))) : 0,
    venda: e.venda === true, lead: e.lead === true,
    checklist: (Array.isArray(e.checklist) ? e.checklist : []).map((c) => ({ t: String(c).trim(), ok: false })).filter((c) => c.t),
    notas: String(e.copy ?? e.notas ?? "").trim(),
  }));

/** Aplica a resposta da IA. `replace` troca as etapas (mantendo números reais); senão só completa o que falta. */
export function importAi(f: Funnel, text: string, replace: boolean): Funnel {
  const json = JSON.parse(text.slice(text.indexOf("{"), text.lastIndexOf("}") + 1)) as { descricao?: string; etapas?: Record<string, unknown>[] };
  if (!Array.isArray(json.etapas)) throw new Error('Faltou a lista "etapas".');
  const incoming = parseStages(json.etapas);
  if (!incoming.length) throw new Error("Nenhuma etapa com nome.");
  const key = (s: string) => s.toLowerCase().trim();
  const current = new Map(f.etapas.map((e) => [key(e.nome), e]));
  const description = String(json.descricao ?? "").trim();
  const descricao = description && (replace || !f.descricao) ? description : f.descricao;
  if (replace) {
    const etapas = incoming.map((n) => {
      const a = current.get(key(n.nome));
      if (!a) return n;
      return {
        ...n, id: a.id, real: a.real, link: a.link, fixa: a.fixa, tarefa: a.tarefa,
        checklist: n.checklist.map((c) => ({ ...c, ok: a.checklist.some((x) => x.ok && key(x.t) === key(c.t)) })),
      };
    });
    return { ...f, descricao, etapas };
  }
  const merged = f.etapas.map((a) => {
    const n = incoming.find((x) => key(x.nome) === key(a.nome));
    if (!n) return a;
    const have = new Set(a.checklist.map((c) => key(c.t)));
    return { ...a, medida: a.medida || n.medida, notas: a.notas || n.notas, taxa: a.taxa ?? n.taxa, checklist: [...a.checklist, ...n.checklist.filter((c) => !have.has(key(c.t)))] };
  });
  return { ...f, descricao, etapas: [...merged, ...incoming.filter((n) => !current.has(key(n.nome))).map((n) => ({ ...n, venda: false }))] };
}
