// Peças comuns dos prompts para IA externa e da leitura das respostas
// (imob_market_map.dart e imob_niche_io.dart). Ao mudar lá, atualize aqui.
import type { Market } from "./business";
import { obj, str, type Obj } from "./mapping";
import { P, type ProductId } from "@/lib/gestao/product";

const REAL_ESTATE = {
  sectorBr: "setor imobiliário brasileiro",
  sectorLine: "mercado imobiliário brasileiro (corretores autônomos e imobiliárias)",
  customer: "corretor",
  customerSmall: "corretor autônomo e imobiliária pequena",
  productDoes: "app do corretor para cadastrar imóveis, site-catálogo com a marca do corretor, contato pelo WhatsApp e painel com os imóveis.",
  nicheExample: "Corretor autônomo de imóveis usados",
  marketScope: "de intermediação imobiliária no Brasil (corretores de imóveis autônomos e imobiliárias)",
  marketAnalyst: "mercado imobiliário brasileiro",
  statExamples: "corretores ativos, imobiliárias, transações por ano, volume financeiro, tempo médio de venda, comissão média",
  competitors: "CRMs imobiliários, portais, construtores de site, ferramentas de atendimento",
  regulation: "CRECI/COFECI, LGPD, portais, crédito imobiliário/juros",
  journeyOwner: "cliente final do corretor",
  exampleStatLabel: "corretores ativos no Brasil",
  exampleSegment: "Corretor autônomo",
  touchpoints: ["Portais", "Instagram"],
  playerKinds: "CRM | portal | site | outro",
  nichePlayerKinds: "CRM | portal | site | agência | outro",
  nicheTools: "o que ele já usa hoje (CRM, planilha, portais...)",
  nichePlayersLine: "CRMs, portais, agências, ferramentas",
  inputExample: "leads, imóveis, conversas",
  volumeUnit: "leads por mês",
  performanceExample: "vendas fechadas pelo canal do corretor",
  projectSetupRange: "R$ 5 mil a R$ 30 mil",
  opportunityUnit: "leads/contatos",
  saleMarginHint: "comissão/contribuição",
};

/** Espelho de kRestauranteSector (frontend/lib/features/alinhamento/data/infra_sector.dart). */
const RESTAURANT: typeof REAL_ESTATE = {
  sectorBr: "setor de alimentação fora do lar brasileiro (restaurantes e bares)",
  sectorLine: "alimentação fora do lar no Brasil (restaurantes, bares e similares)",
  customer: "dono de restaurante",
  customerSmall: "restaurante e bar de pequeno e médio porte",
  productDoes: "ainda em definição: atendimento e vendas por IA no WhatsApp para restaurantes e bares (sem produto no ar ainda).",
  nicheExample: "Pizzaria com delivery",
  marketScope: "de alimentação fora do lar no Brasil (restaurantes e bares)",
  marketAnalyst: "mercado brasileiro de alimentação fora do lar",
  statExamples: "restaurantes e bares ativos, faturamento do setor, ticket médio, taxa de recompra, participação do delivery, margem média",
  competitors: "sistemas de PDV e gestão, plataformas de delivery, cardápios digitais, ferramentas de atendimento",
  regulation: "vigilância sanitária, LGPD, taxas dos marketplaces de delivery, legislação trabalhista do setor",
  journeyOwner: "cliente final do restaurante",
  exampleStatLabel: "restaurantes e bares ativos no Brasil",
  exampleSegment: "Restaurante de bairro",
  touchpoints: ["Google Maps", "Instagram", "iFood"],
  playerKinds: "PDV | delivery | cardápio digital | outro",
  nichePlayerKinds: "PDV | delivery | cardápio digital | agência | outro",
  nicheTools: "o que ele já usa hoje (PDV, planilha, iFood...)",
  nichePlayersLine: "PDVs, plataformas de delivery, agências, ferramentas",
  inputExample: "pedidos, cardápio, conversas",
  volumeUnit: "pedidos por mês",
  performanceExample: "pedidos feitos pelo WhatsApp do restaurante",
  // Hipótese a validar: faixa menor que a do setor imobiliário, por causa do porte dos restaurantes.
  projectSetupRange: "R$ 2 mil a R$ 15 mil",
  opportunityUnit: "pedidos/contatos de clientes",
  saleMarginHint: "contribuição",
};

const MARTIAL: typeof REAL_ESTATE = {
  sectorBr: "setor brasileiro de academias de artes marciais",
  sectorLine: "academias de artes marciais e centros de treinamento no Brasil",
  customer: "dono de academia",
  customerSmall: "academia de luta de pequeno e médio porte",
  productDoes: "app da academia e do aluno com turmas, graduação, mensalidades e loja, painel web e site da academia.",
  nicheExample: "Academia de jiu-jitsu de bairro",
  marketScope: "de academias de artes marciais no Brasil",
  marketAnalyst: "mercado brasileiro de fitness e artes marciais",
  statExamples: "academias de luta ativas, praticantes, mensalidade média, evasão mensal, inadimplência média",
  competitors: "sistemas de gestão de academia, apps de check-in, agregadores de planos, ferramentas de atendimento",
  regulation: "LGPD (incluindo dados de menores), federações esportivas, CREF, cobrança recorrente",
  journeyOwner: "aluno da academia",
  exampleStatLabel: "academias de artes marciais no Brasil",
  exampleSegment: "Academia de bairro",
  touchpoints: ["Instagram", "Google Maps", "Indicação"],
  playerKinds: "gestão | check-in | agregador | outro",
  nichePlayerKinds: "gestão | check-in | agregador | agência | outro",
  nicheTools: "o que ele já usa hoje (planilha, caderno, sistema de academia...)",
  nichePlayersLine: "sistemas de academia, agregadores, agências, ferramentas",
  inputExample: "alunos, mensalidades, presenças",
  volumeUnit: "interessados por mês",
  performanceExample: "matrículas feitas pelo WhatsApp da academia",
  // Hipótese a validar, como a do setor de restaurantes.
  projectSetupRange: "R$ 2 mil a R$ 10 mil",
  opportunityUnit: "interessados em aula experimental",
  saleMarginHint: "contribuição",
};

const SECTORS: Record<ProductId, typeof REAL_ESTATE> = { imobgrowth: REAL_ESTATE, chefgrowth: RESTAURANT, fightgrowth: MARTIAL };
export const SECTOR = SECTORS[P.id];

/** No mapeamento de um produto, o mercado é o da categoria dele; quem compra continua o mesmo. */
export function sectorFor(market: Market | null | undefined): typeof SECTOR {
  const product = market?.product;
  if (!product) return SECTOR;
  const category = str(product.categoria) || str(product.nome);
  return {
    ...SECTOR,
    sectorBr: `mercado brasileiro de ${category}`,
    marketScope: `de ${category} no Brasil`,
    marketAnalyst: `mercado brasileiro de ${category}`,
    statExamples: "negócios que podem comprar, quantos já usam uma solução dessas, gasto mensal com ela, preço médio, taxa de cancelamento",
    exampleStatLabel: "negócios que podem comprar no Brasil",
    competitors: `quem vende ${category} e o que o cliente usa no lugar`,
    playerKinds: "direto | indireto | alternativa grátis",
    nichePlayerKinds: "direto | indireto | alternativa grátis",
    nicheTools: "o que ele já usa hoje para isso (concorrente, planilha, papel...)",
    nichePlayersLine: "quem vende a categoria e o que o cliente usa no lugar",
  };
}

export const pretty = (v: unknown) => JSON.stringify(v, null, 2);
/** "- Rótulo: valor", ou nada quando vazio. */
export const line = (label: string, v: string) => (v.trim() ? `- ${label}: ${v.trim()}\n` : "");

/** O objeto JSON da resposta da IA, mesmo dentro de ```json ou com texto em volta. */
export function extractAiJson(text: string): Obj {
  let raw = text.trim();
  const fence = /```(?:json)?\s*([\s\S]*?)```/i.exec(raw);
  if (fence) raw = fence[1].trim();
  const start = raw.indexOf("{"), end = raw.lastIndexOf("}");
  if (start < 0 || end <= start) throw new Error("Não encontrei um objeto JSON na resposta. Cole a resposta completa da IA.");
  try {
    const out = JSON.parse(raw.slice(start, end + 1)) as unknown;
    if (out && typeof out === "object" && !Array.isArray(out)) return out as Obj;
  } catch (error) {
    throw new Error(`O JSON da resposta está inválido: ${(error as Error).message}. Peça para a IA devolver só o JSON.`);
  }
  throw new Error("A resposta precisa ser um objeto JSON ({ ... }).");
}

export const cleanText = (v: unknown) => (Array.isArray(v) ? v.map(str).filter(Boolean).join("\n") : str(v));

export const cleanList = (v: unknown): string[] =>
  (Array.isArray(v) ? v.map(str) : str(v).split(/[\n;]+/)).map((e) => e.replace(/^\s*[-•*]\s*/, "").trim()).filter(Boolean);

export function cleanMoney(v: unknown): number {
  if (typeof v === "number") return Math.max(0, v);
  const s = str(v).replace(/[^0-9,.\-]/g, "");
  if (!s) return 0;
  const n = Number(s.includes(",") ? s.replace(/\./g, "").replace(",", ".") : /^\d{1,3}(\.\d{3})+$/.test(s) ? s.replace(/\./g, "") : s);
  return Number.isFinite(n) ? Math.max(0, n) : 0;
}

export function infraContext(args: { infraName: string; mechanism?: string; offer?: string; marketSummary?: string; basicOnly?: boolean }) {
  const head = `INFRAESTRUTURA\n- Nome: ${args.infraName}\n- Setor: ${SECTOR.sectorLine}\n`;
  if (args.basicOnly) return head;
  return `${head}${line("Mecanismo", args.mechanism ?? "")}${line("Oferta", args.offer ?? "")}${line("Panorama do mercado", args.marketSummary ?? "")}- O que o produto já faz: ${SECTOR.productDoes}\n`;
}

export const RULES = `REGRAS
- Dados do Brasil, com fonte e ano quando houver número. Se não der para comprovar, diga que é estimativa.
- Português do Brasil, direto e específico para o ${SECTOR.sectorBr}.
- Responda SOMENTE com um JSON válido, sem texto antes ou depois, com exatamente as chaves do formato abaixo.
`;

/** "A conta" do nicho na resposta da IA; null quando veio vazia. */
export function parseAccount(raw: unknown): Obj | null {
  const m = obj(raw);
  const account = {
    monthly_opportunities: cleanMoney(m.oportunidades_mes ?? m.monthly_opportunities),
    conversion_improvement_percent: Math.min(100, cleanMoney(m.melhora_conversao_percent ?? m.conversion_improvement_percent)),
    contribution_margin_per_sale: cleanMoney(m.margem_por_venda ?? m.contribution_margin_per_sale),
    implementation_description: cleanText(m.implantacao ?? m.implementation_description),
    recurrence_description: cleanText(m.recorrencia ?? m.recurrence_description),
  };
  return Object.values(account).some(Boolean) ? account : null;
}

const COST_CATEGORIES = ["Equipe", "Aluguel / estrutura", "Equipamentos", "Marketing", "Outros"];

export function parseCosts(raw: unknown) {
  if (!Array.isArray(raw)) return [];
  return raw.map(obj).filter((m) => cleanMoney(m.valor ?? m.amount) > 0).map((m, i) => {
    const category = cleanText(m.categoria ?? m.category);
    const recurrence = cleanText(m.recorrencia ?? m.recurrence).toLowerCase();
    return {
      id: `${Date.now()}_${i}`,
      category: COST_CATEGORIES.includes(category) ? category : "Outros",
      name: cleanText(m.nome ?? m.name),
      amount: cleanMoney(m.valor ?? m.amount),
      recurrence: recurrence.startsWith("uni") || recurrence.startsWith("pont") ? "unico" : "mensal",
    };
  });
}

const label = (k: string) => (k.charAt(0).toUpperCase() + k.slice(1)).replace(/_/g, " ");

/** Qualquer JSON como Markdown legível, pulando o que está vazio. */
export function toMarkdown(v: unknown, depth = 0): string {
  const pad = "  ".repeat(depth);
  const empty = (x: unknown) => x == null || x === "" || (typeof x === "object" && !Object.keys(x as object).length);
  if (Array.isArray(v)) {
    return v.filter((x) => !empty(x)).map((x) => (typeof x === "object" ? `${pad}-\n${toMarkdown(x, depth + 1)}` : `${pad}- ${x}`)).join("\n");
  }
  if (v && typeof v === "object") {
    return Object.entries(v).filter(([, x]) => !empty(x))
      .map(([k, x]) => (typeof x === "object" ? `${pad}- **${label(k)}:**\n${toMarkdown(x, depth + 1)}` : `${pad}- **${label(k)}:** ${x}`)).join("\n");
  }
  return `${pad}${str(v)}`;
}
