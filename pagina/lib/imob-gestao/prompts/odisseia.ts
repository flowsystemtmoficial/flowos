// Prompt, importação e exportação da Odisseia da infra (bu_odisseia_ai.dart). Ao mudar lá, atualize aqui.
import { extractAiJson, pretty } from "../ai";
import { obj, str, texts, type Obj } from "../mapping";

export const YEARS = [2027, 2028, 2029, 2030, 2031];
const TARGETS = [["objetivos", "Objetivos"], ["metas", "Metas"], ["projetos", "Projetos Alvo"]] as const;
export const PRODUCT_NAMES: Record<string, string> = { app: "App", web: "Web", sites: "Sites" };
export const LEVELS: Record<string, string> = {
  "": "NÍVEL: INFRAESTRUTURA / BU — ImobGrowth (abaixo da Empresa, acima dos produtos).\nProdutos desta infra: App, Web, Sites. O plano da infra precisa puxá-los.",
  app: "NÍVEL: PRODUTO — ImobGrowth · App, o APK Android (abaixo da infraestrutura ImobGrowth, que está abaixo da Empresa).",
  web: "NÍVEL: PRODUTO — ImobGrowth · Web, o painel do corretor no navegador/PWA (abaixo da infraestrutura ImobGrowth, que está abaixo da Empresa).",
  sites: "NÍVEL: PRODUTO — ImobGrowth · Sites (abaixo da infraestrutura ImobGrowth, que está abaixo da Empresa).",
};

/** `years[i]` é a resposta de getBuOdisseia do ano `YEARS[i]`. */
export function odisseiaExport(years: Obj[]) {
  const anos: Obj[] = [];
  years.forEach((year, i) => {
    const d = obj(year.temasTrimestres);
    const s = (k: string) => str(d[k]);
    const trimestres = [1, 2, 3, 4]
      .filter((q) => s(String(q)) || TARGETS.some(([t]) => texts(d[`${t}_q${q}`]).length))
      .map((q) => ({
        trimestre: q, tema: s(String(q)), papel: s(`papel_${q}`), foco: s(`foco_${q}`),
        ...Object.fromEntries(TARGETS.filter(([t]) => texts(d[`${t}_q${q}`]).length).map(([t]) => [t, texts(d[`${t}_q${q}`])])),
      }));
    const meses = Array.from({ length: 12 }, (_, m) => ({ mes: m + 1, tema: s(`mes_${m + 1}_tema`), marco: s(`mes_${m + 1}_marco`), revisao: s(`mes_${m + 1}_revisao`) }))
      .filter((m) => m.tema || m.marco || m.revisao);
    const semanas = Array.from({ length: 53 }, (_, w) => ({ semana: w + 1, alvo: s(`sem_${w + 1}_alvo`) })).filter((w) => w.alvo);
    const tema = str(year.palavra);
    if (!tema && !s("dir_ano") && !trimestres.length && !meses.length && !semanas.length) return;
    anos.push({ ano: YEARS[i], tema, direcao: s("dir_ano"), trimestres, meses, semanas });
  });
  return anos;
}

/** O formato que "Importar" aceita. */
export function odisseiaExample(ano: number) {
  return pretty({
    anos: [{
      ano,
      tema: "Palavra-chave do ano (até 80 caracteres)",
      direcao: "Direcionamento central do ano (até 240 caracteres)",
      trimestres: [1, 2, 3, 4].map((q) => ({
        tema: `Tema do trimestre ${q}`,
        papel: "Papel estratégico (ex.: construção, tração, consolidação, expansão)",
        foco: "Foco dominante",
        objetivos: ["O que o trimestre precisa conquistar"],
        metas: ["Meta com número e unidade (ex.: 20 clientes pagantes)"],
        projetos: ["Projeto que entrega as metas"],
      })),
      meses: [{ mes: 1, tema: "Tema do mês", marco: "Entregável do mês", revisao: "Foco da revisão mensal" }],
      semanas: [{ semana: 1, alvo: "Alvo da semana" }],
    }],
  });
}

export function odisseiaPrompt(produto: string, years: Obj[], dados: string) {
  const exemplo = odisseiaExample(YEARS[0]);
  const state = odisseiaExport(years).flatMap((a) => {
    const tris = a.trimestres as Obj[];
    const names = [1, 2, 3, 4].map((q) => str(tris.find((t) => t.trimestre === q)?.tema) || "-");
    return [
      `• ${a.ano}: tema="${str(a.tema) || "-"}" | direção="${str(a.direcao) || "-"}" | trimestres: ${names.join(" / ")}`,
      ...tris.flatMap((t) => TARGETS.filter(([k]) => texts(t[k]).length).map(([k, label]) => `  - Q${t.trimestre} ${label}: ${texts(t[k]).join("; ")}`)),
    ];
  });
  const titulo = produto ? `ImobGrowth · ${PRODUCT_NAMES[produto]}` : "ImobGrowth";
  return `Atue como meu Estrategista de Negócios e Arquiteto de Execução (Sistema Triforce · Plano Odisseia ${titulo}).
Quero montar o mapa Odisseia de ${YEARS[0]} a ${YEARS[4]} (5 anos): do tema de cada ano até trimestres, meses e semanas.

=== CONTEXTO ===
${LEVELS[produto]}

=== ESTADO ATUAL DO PLANO ===
${state.join("\n") || "• Ainda não há nada preenchido."}
${dados ? `\n=== DADOS REAIS DO SISTEMA ===\n${dados}\n` : ""}
=== COMO QUERO QUE VOCÊ ME AJUDE ===
1. Antes de perguntar qualquer coisa, procure a resposta nos dados acima (ponto de partida, receita, clientes, mercado, preço, equipe, prioridade). Só pergunte o que não estiver lá e mudar o plano: no máximo 5 perguntas, cada uma já com a sua sugestão de resposta, para eu só confirmar. Zero ou "sem dados" é informação: não invente números.
2. Monte a progressão dos 5 anos: cada ano com um tema, uma direção e uma razão de ser em relação ao anterior.
3. Detalhe os 4 trimestres de cada ano; detalhe os 12 meses pelo menos do primeiro ano; as semanas só do primeiro trimestre do primeiro ano.
4. Mantenha o que já está preenchido acima, a menos que eu peça para mudar ou que contrarie a regra da carteira de clientes (item 6).
5. Em todos os trimestres de todos os anos, defina os alvos: 1 a 3 objetivos, 1 a 3 metas mensuráveis e 1 a 3 projetos. Metas e projetos precisam servir aos objetivos do trimestre; itens curtos (até 160 caracteres).
6. Carteira de clientes: conquiste no mínimo 30 clientes pagantes novos por ano, em todos os anos. Não há máximo: 30 é o piso, pode planejar acima. Distribua a meta pelos trimestres e mostre a carteira acumulada ao fim de cada ano, considerando os cancelamentos.
7. O primeiro cliente é o case: planeje implantar, medir o antes e depois, colher depoimento e usar esse resultado para vender aos próximos.

=== FORMATO DA RESPOSTA (IMPORTANTE) ===
Quando eu disser que está aprovado, responda SOMENTE com um objeto JSON válido (pode estar num bloco \`\`\`json), neste formato, para eu colar em "Importar" no app:
${exemplo}
Regras: "ano" de ${YEARS[0]} a ${YEARS[4]}; "trimestres" na ordem Q1 a Q4; "mes" de 1 a 12; "semana" de 1 a 53; todos os campos são texto curto em português; omita o que não quiser definir.
`;
}

const list = (v: unknown, name: string): Obj[] => {
  if (v == null) return [];
  if (!Array.isArray(v) || v.some((e) => !e || typeof e !== "object")) throw new Error(`"${name}" precisa ser uma lista de objetos.`);
  return v as Obj[];
};
const int = (v: unknown) => (/^\d+$/.test(str(v)) ? Number(str(v)) : NaN);
const titles = (v: unknown, name: string) => {
  if (v == null) return [];
  if (!Array.isArray(v)) throw new Error(`"${name}" precisa ser uma lista de textos.`);
  return v.map((e) => str(e && typeof e === "object" ? (e as Obj).titulo : e)).filter(Boolean).slice(0, 6);
};

export function parseOdisseia(text: string): Obj[] {
  const raw = list(extractAiJson(text).anos, "anos");
  if (!raw.length) throw new Error('O JSON precisa ter a lista "anos" com pelo menos um ano.');
  const seen = new Set<number>();
  return raw.map((item) => {
    const ano = int(item.ano);
    if (!YEARS.includes(ano)) throw new Error(`Ano inválido (${str(item.ano)}). A Odisseia vai de ${YEARS[0]} a ${YEARS[4]}.`);
    if (seen.has(ano)) throw new Error(`O ano ${ano} aparece mais de uma vez.`);
    seen.add(ano);
    const trimestres: Obj[] = [];
    list(item.trimestres, "trimestres").forEach((t, i) => {
      const n = t.trimestre == null ? i + 1 : int(t.trimestre);
      if (!(n >= 1 && n <= 4)) throw new Error(`Trimestre inválido no ano ${ano}: ${str(t.trimestre)} (use 1 a 4).`);
      while (trimestres.length < n - 1) trimestres.push({});
      if (trimestres.length >= n) return;
      trimestres.push({
        tema: str(t.tema), papel: str(t.papel), foco: str(t.foco),
        ...Object.fromEntries(TARGETS.map(([k]) => [k, titles(t[k], k)] as const).filter(([, v]) => v.length)),
      });
    });
    const meses = list(item.meses, "meses").map((m) => {
      const n = int(m.mes);
      if (!(n >= 1 && n <= 12)) throw new Error(`Mês inválido no ano ${ano}: ${str(m.mes)} (use 1 a 12).`);
      return { mes: n, tema: str(m.tema), marco: str(m.marco), revisao: str(m.revisao) };
    });
    const semanas = list(item.semanas, "semanas").map((s) => {
      const n = int(s.semana);
      if (!(n >= 1 && n <= 53)) throw new Error(`Semana inválida no ano ${ano}: ${str(s.semana)} (use 1 a 53).`);
      return { semana: n, alvo: str(s.alvo) };
    });
    return { ano, ...(str(item.tema) ? { tema: str(item.tema) } : {}), ...(str(item.direcao) ? { direcao: str(item.direcao) } : {}), trimestres, meses, semanas };
  });
}
