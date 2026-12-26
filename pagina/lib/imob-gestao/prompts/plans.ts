// Prompt e importação da Precificação (imob_plans_io.dart).
import { RULES, SECTOR, cleanMoney, cleanText, extractAiJson, infraContext, line, parseAccount, parseCosts, pretty } from "../ai";
import { list, obj, type Obj } from "../mapping";
import { BILLINGS, ICONS, uniqueId, type Addon, type Catalog, type Plan, type PlanRow, type PlanValue } from "../plans";

const clip = (s: string, max: number) => s.slice(0, max).trim();
const slug = (s: string) => uniqueId(s, [], "");

function cell(v: unknown): PlanValue {
  if (typeof v === "boolean") return v;
  const s = cleanText(v), l = s.toLowerCase();
  if (!l || ["nao", "não", "false", "no", "-", "—"].includes(l)) return false;
  return ["sim", "true", "yes", "incluso", "incluído", "incluido"].includes(l) ? true : clip(s, 60);
}

/** A resposta sempre substitui o que está no site; só o desconto anual é preservado quando não vem. */
export function parsePlans(text: string, moduleIds: Set<string>, currentDiscount: number) {
  const json = extractAiJson(text);
  const rawPlans = list(json.planos ?? json.plans);
  if (!rawPlans.length) throw new Error('O JSON não tem "planos". Confira se a IA seguiu o formato do prompt.');
  const moduleOf = (v: unknown) => (moduleIds.has(cleanText(v)) ? cleanText(v) : null);

  let plans: Plan[] = [];
  let popularSeen = false;
  for (const m of rawPlans.slice(0, 6)) {
    const name = clip(cleanText(m.nome ?? m.name), 60);
    if (!name) continue;
    const popular: boolean = !popularSeen && (m.mais_popular === true || m.popular === true);
    popularSeen ||= popular;
    plans.push({
      id: uniqueId(name, plans.map((p) => p.id), "plano"), name, audience: clip(cleanText(m.publico ?? m.audience), 160),
      monthlyPrice: cleanMoney(m.mensalidade ?? m.monthly), setupPrice: cleanMoney(m.implantacao ?? m.setup),
      setupNote: clip(cleanText(m.nota_implantacao ?? m.setup_note), 120), popular, items: {},
    });
  }
  if (!plans.length) throw new Error('Nenhum plano com nome em "planos".');
  if (cleanText(json.tipo_de_cobranca ?? json.billing_type).toLowerCase() === "preco_fixo" && plans.length > 1) {
    plans = [{ ...(plans.find((p) => p.popular) ?? plans[0]), popular: false }];
  }

  const rows: PlanRow[] = [];
  for (const m of list(json.recursos ?? json.rows).slice(0, 30)) {
    const label = clip(cleanText(m.nome ?? m.label), 120);
    if (!label) continue;
    const row = { id: uniqueId(label, rows.map((r) => r.id), "recurso"), label, moduleId: moduleOf(m.modulo_id ?? m.module_id) };
    rows.push(row);
    const byPlan = Object.entries(obj(m.planos ?? m.plans));
    for (const plan of plans) {
      const entry = byPlan.find(([k]) => k === plan.id || slug(k) === plan.id);
      if (entry) plan.items[row.id] = cell(entry[1]);
    }
  }
  if (!rows.length) throw new Error('A resposta veio sem "recursos". Peça à IA para seguir o formato do prompt.');

  const addons: Addon[] = [];
  for (const m of list(json.adicionais ?? json.addons).slice(0, 12)) {
    const label = clip(cleanText(m.nome ?? m.label), 80);
    if (!label) continue;
    const billing = cleanText(m.cobranca ?? m.billing), icon = cleanText(m.icone ?? m.icon);
    addons.push({
      id: uniqueId(label, addons.map((a) => a.id), "adicional"), label, moduleId: moduleOf(m.modulo_id ?? m.module_id),
      description: clip(cleanText(m.descricao ?? m.description), 240), price: cleanMoney(m.preco ?? m.price),
      billing: billing in BILLINGS ? billing : "consulta", icon: ICONS.includes(icon) ? icon : "sparkles", href: null,
    });
  }

  const discount = json.desconto_anual_percent ?? json.yearly_discount_percent;
  const catalog: Catalog = {
    version: 1, yearlyDiscount: discount == null ? currentDiscount : Math.min(90, cleanMoney(discount)) / 100, rows, plans, addons,
  };
  return { catalog, rationale: cleanText(json.justificativa ?? json.rationale), account: parseAccount(json.conta_do_nicho ?? json.account), costs: parseCosts(json.custos ?? json.costs) };
}

export function plansPrompt(a: {
  infraName: string; mechanism: string; offer: string; focusNiche: string; nicheEconomics: string; currentPricing: string;
  modules: string; foundation: string; clientsRevenue: string; moduleIds: [string, string][];
}) {
  const example: Obj = {
    tipo_de_cobranca: "preco_fixo (ou: planos)", justificativa: "por que cobrar assim agora, em 2 a 4 frases", desconto_anual_percent: 20,
    planos: [{ nome: "nome do plano (no preço fixo, o nome do produto)", publico: "para quem é", mensalidade: 147, implantacao: 297, nota_implantacao: "o que a implantação inclui", mais_popular: false }],
    recursos: [{ nome: "Site com catálogo, busca e filtros", modulo_id: "id do módulo da lista (ou vazio)", planos: { "nome-do-plano": true } }],
    adicionais: [{ nome: "nome do adicional", descricao: "frase curta do que o cliente ganha", preco: 49, cobranca: "mensal (ou: unico, consulta)", icone: "globe (ou: palette, rocket, sparkles, shield, chart, users, phone)", modulo_id: "" }],
    conta_do_nicho: { oportunidades_mes: SECTOR.exampleOpportunities, melhora_conversao_percent: 10, margem_por_venda: SECTOR.exampleSaleMargin, implantacao: "o que é feito na implantação para este nicho", recorrencia: "o que é entregue todo mês para este nicho" },
    custos: [{ categoria: "Equipe (ou: Aluguel / estrutura, Equipamentos, Marketing, Outros)", nome: "Suporte e acompanhamento", valor: 40, recorrencia: "mensal (ou: unico)" }],
  };
  const builtLines = `${line("Módulos ativos (Banco de Módulos)", a.modules)}${line("Fundação (mercado, nicho e dores)", a.foundation)}${line("Clientes e receita hoje", a.clientsRevenue)}`;
  const mods = a.moduleIds.length
    ? `\nMÓDULOS DO BANCO DE MÓDULOS (use o id em modulo_id quando o recurso for entregue por um deles):\n${a.moduleIds.map(([id, name]) => `- ${id}: ${name}`).join("\n")}\n`
    : "";
  return `Você é um estrategista de precificação de SaaS para o ${SECTOR.marketAnalyst}.

Decida como devo cobrar pela infraestrutura abaixo, pensando em ${SECTOR.customerSmall}, e monte tudo o que a página de planos precisa. Primeiro escolha UM caminho:
- preco_fixo: um preço só (implantação + mensalidade). Devolva exatamente 1 plano.
- planos: de 2 a 4 planos em degraus claros, no máximo um como mais_popular.
Escolha o mais simples que se sustente e justifique com o que já está construído (módulos, clientes, receita, nicho).

${infraContext({ infraName: a.infraName, basicOnly: true })}${line("Mecanismo", a.mechanism)}${line("Oferta", a.offer)}${line("Nicho em foco", a.focusNiche)}${line("Conta e mercado do nicho", a.nicheEconomics)}${line("Preço atual", a.currentPricing)}${builtLines ? `\nO QUE JÁ ESTÁ CONSTRUÍDO\n${builtLines}` : ""}${mods}
DIRETRIZES
- Valores em R$ realistas para o ${SECTOR.customer}; compare com o que o mercado cobra. Só número em mensalidade, implantacao, preco e desconto_anual_percent.
- desconto_anual_percent: de 0 a 50 (0 = sem plano anual).
- recursos: em "planos" use como chave o nome do plano em minúsculas, sem acento e com hífen no lugar de espaço, com true, false ou um texto curto de até 60 caracteres.
- Só prometa como pronto o que está nos módulos ativos; o que ainda não existe sai como "Em breve".
- Não invente módulos: sem correspondência, deixe modulo_id vazio. No máximo 30 recursos e 12 adicionais.
- conta_do_nicho: o ganho mensal para UM cliente. oportunidades_mes = ${SECTOR.opportunityUnit} por mês; melhora_conversao_percent só número; margem_por_venda = ganho em cada venda (${SECTOR.saleMarginHint}), em R$. Seja conservador.
- custos: o que custa operar um cliente (IA, hospedagem, suporte, ferramentas).
- O site publica esta resposta na hora: escreva para o visitante, sem jargão, e não invente dados.

${RULES}
${pretty(example)}
`;
}
