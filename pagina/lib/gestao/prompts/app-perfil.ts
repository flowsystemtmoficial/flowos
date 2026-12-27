// Ficha "Sobre o app" (app_perfil_ai.dart).
import { extractAiJson, pretty } from "../ai";
import { str, type Obj } from "../mapping";

const TEXTS: Record<string, string> = {
  descricao: "O que é o app", origem: "Origem do sistema", fornecedor: "Fornecedor", status: "Status", proximoPasso: "Próximo passo",
  precoSituacao: "Situação do preço", publicoDetalhe: "Detalhe do cliente-alvo", diferencial: "Diferencial",
};
const PRICES = ["precoImplantacao", "precoMensal"];
const LISTS = ["publicos", "concorrentes"];
const OPTIONS: Record<string, string[]> = {
  origem: ["proprio", "revenda", "configuro"],
  status: ["ideia", "construcao", "piloto", "venda", "operacao", "pausado"],
  precoSituacao: ["cobro", "pretendo"],
};

export function parseAppPerfil(text: string): Obj {
  const json = extractAiJson(text);
  const out: Obj = {};
  for (const k of Object.keys(TEXTS)) {
    const v = str(json[k]);
    if (!v) continue;
    if (OPTIONS[k] && !OPTIONS[k].includes(v)) throw new Error(`"${k}" precisa ser um destes: ${OPTIONS[k].join(", ")}.`);
    out[k] = v;
  }
  for (const k of PRICES) {
    const v = json[k];
    if (v == null || !str(v)) continue;
    if (typeof v !== "number" || v < 0) throw new Error(`"${k}" precisa ser um número (ex.: 150 ou 99.9), sem "R$".`);
    out[k] = v;
  }
  for (const k of LISTS) {
    const v = json[k];
    if (v == null) continue;
    if (!Array.isArray(v)) throw new Error(`"${k}" precisa ser uma lista.`);
    const items = v.map(str).filter(Boolean).slice(0, 10);
    if (items.length) out[k] = items;
  }
  if (!Object.keys(out).length) throw new Error("O JSON não tem nenhum campo do app. Confira se a IA seguiu o formato do prompt.");
  return out;
}

export function mergeAppPerfil(current: Obj, next: Obj, replace: boolean): Obj {
  const out = { ...current };
  for (const [k, v] of Object.entries(next)) {
    const before = current[k];
    if (replace || before == null || before === "") out[k] = v;
    else if (LISTS.includes(k)) {
      const list = (before as unknown[]).map(str);
      const seen = new Set(list.map((i) => i.toLowerCase()));
      out[k] = [...list, ...(v as unknown[]).map(str).filter((i) => !seen.has(i.toLowerCase()))].slice(0, 10);
    }
  }
  return out;
}

export function appPerfilPrompt(name: string, current: Obj, data = "") {
  const example = {
    descricao: "O que é o app, para quem e que problema resolve (até 1000 caracteres)",
    origem: OPTIONS.origem.join(" | "), fornecedor: "Sistema de terceiros usado (vazio se for próprio)", status: OPTIONS.status.join(" | "),
    proximoPasso: "O que falta ou o próximo passo (até 300 caracteres)", precoSituacao: OPTIONS.precoSituacao.join(" | "),
    precoImplantacao: 0, precoMensal: 0, publicos: ["Perfil de cliente-alvo"], publicoDetalhe: "Porte, região e perfil",
    concorrentes: ["Nome, preço, ponto fraco"], diferencial: "Por que o cliente escolheria o nosso",
  };
  const filled = Object.fromEntries(Object.entries(current).filter(([, v]) => v != null && v !== "" && !(Array.isArray(v) && !v.length)));
  return `Atue como meu estrategista de produto. Quero definir a ficha do produto "${name}": o que é, origem, status, preço, cliente-alvo e concorrentes.

=== O QUE JÁ ESTÁ PREENCHIDO ===
${Object.keys(filled).length ? JSON.stringify(filled) : "Nada ainda."}
${data ? `\n=== DADOS REAIS DO SISTEMA ===\n${data}\n` : ""}
=== COMO QUERO QUE VOCÊ ME AJUDE ===
1. Use os dados acima antes de perguntar. Se faltar algo que só eu sei (origem do sistema, status, preço), faça no máximo 5 perguntas, cada uma com a sua sugestão.
2. Pesquise concorrentes reais e seus preços, se tiver busca na web. Não invente nomes nem valores; diga quando for estimativa.
3. Sugira preço de implantação e mensalidade e explique em poucas linhas. Se for sugestão, use "precoSituacao": "pretendo".

=== FORMATO DA RESPOSTA (IMPORTANTE) ===
Quando eu disser que está aprovado, responda SOMENTE com um objeto JSON válido (pode estar num bloco \`\`\`json), neste formato, para eu colar em "Importar" no app:
${pretty(example)}
Regras: onde há "a | b", escolha um só valor, exatamente como escrito; preços são números sem "R$"; textos curtos em português; omita o que não souber.
`;
}
