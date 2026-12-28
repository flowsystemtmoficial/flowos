// Prompt que cria funis a partir das telas de Mapeamento e Posicionamento, e a leitura da resposta.
import { RULES, cleanMoney, cleanText, extractAiJson, pretty, toMarkdown } from "../ai";
import type { Market } from "../business";
import { STRATEGIES, parseFunnel, parseStages, type Funnel } from "../funnel";
import { list, obj, str, type Obj } from "../mapping";
import { offerSheet } from "../positioning";
import { P } from "../product";
import { researchContext } from "./mapping";

const MAX_FUNNELS = 4;
const BRAND_KEYS = ["name", "voice_tone", "personality", "keywords", "service_terms", "avoid_terms", "master_message", "commercial_message"];

const section = (title: string, body: string) => `${title}\n${body.trim() || "Não preenchido."}\n`;

export function funnelsPrompt(a: {
  market: Market | null | undefined; persona: Obj | undefined; offer: Obj | undefined; mechanism: unknown;
  brand: Obj | undefined; manual: Obj | undefined; existing: string[];
}) {
  const offer = a.offer ? [offerSheet(a.offer), toMarkdown({
    nome: a.offer.name, preco: a.offer.price,
    planos: list(a.offer.plans).map((p) => ({ nome: p.name, inclui: p.bullets, entrada: p.setup_price, mensalidade: p.monthly_price })),
  })].join("\n\n") : "";
  const brand = toMarkdown(Object.fromEntries(BRAND_KEYS.map((k) => [k, str(a.brand?.[k])])));
  const strategies = Object.entries(STRATEGIES).map(([k, s]) => `- ${k}: ${s.nome}. ${s.descricao}`).join("\n");
  const example = {
    funis: [{
      nome: "nome curto do funil", estrategia: "chave da lista ou custom", descricao: "a estratégia em 2 frases",
      vendas: 10, ticket: 97, investimento: 500,
      etapas: [{ nome: "...", medida: "o que se conta", taxa: 25, dias: -10, venda: false, lead: false, checklist: ["tarefa curta"], copy: "texto pronto para usar" }],
    }],
  };
  return `Você é um estrategista de marketing de resposta direta e vendas no Brasil.

Crie de 2 a ${MAX_FUNNELS} FUNIS DE VENDAS que se completem para vender o ${P.name} (${P.sectorBr}; cliente: ${P.audience}), usando o mapeamento e o posicionamento abaixo.

MAPEAMENTO
${researchContext(a.market, a.persona)}
POSICIONAMENTO
${section("OFERTA", offer)}
${section("MECANISMO", toMarkdown(a.mechanism))}
${section("MARCA", brand)}
${section("ROTEIRO DE VENDAS", str(a.manual?.sales_script))}
ESTRATÉGIAS DISPONÍVEIS
${strategies}
- custom: outra, montada por você.
${a.existing.length ? `\nFUNIS QUE JÁ EXISTEM (não repita)\n${a.existing.map((n) => `- ${n}`).join("\n")}\n` : ""}
DIRETRIZES
- Cada funil cumpre um papel diferente (ex.: ir atrás do cliente, captar quem procura, renovar e indicar). Comece pelo que traz venda mais rápido com pouco investimento.
- Parta das dores mapeadas e fale como a persona. Use o tom da marca e não use os termos que ela evita.
- A copy promete só o que está na oferta.
- "ticket" é o preço da oferta, só número. "vendas" é a meta do ciclo e "investimento" o gasto em R$, ambos realistas para começar.
- "taxa" é a conversão (%) vinda da etapa anterior, conservadora; "dias" é em relação ao dia D; "venda" só em UMA etapa, onde o dinheiro entra; "lead" na etapa em que o contato é capturado.
- Limites: nome até 120 caracteres, descrição até 600, copy até 2000, até 30 etapas por funil.

${RULES}
${pretty(example)}
`;
}

/** Os funis da resposta, como rascunhos sem dia D. */
export function parseFunnels(text: string, infra: string): Funnel[] {
  const json = extractAiJson(text);
  const funnels = list(json.funis).map((j) => {
    const key = cleanText(j.estrategia);
    return {
      ...parseFunnel({}), infra, nome: cleanText(j.nome), descricao: cleanText(j.descricao),
      estrategia: key in STRATEGIES ? key : "custom",
      vendas: cleanMoney(obj(j).vendas), ticket: cleanMoney(j.ticket), investimento: cleanMoney(j.investimento),
      etapas: parseStages(list(j.etapas)),
    };
  }).filter((f) => f.nome && f.etapas.length).slice(0, MAX_FUNNELS);
  if (!funnels.length) throw new Error('O JSON não trouxe nenhum funil com nome e etapas em "funis". Confira se a IA seguiu o formato do prompt.');
  return funnels;
}
