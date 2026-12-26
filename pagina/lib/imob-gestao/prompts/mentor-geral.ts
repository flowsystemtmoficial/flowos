// Mentor de todas as Odisseias do ImobGrowth (Geral, App, Web e Sites): alertas de coerência, prompt único e importação.
import { extractAiJson, pretty } from "../ai";
import { clockOf, currentWeek, MONTHS, monthOfWeek, quarterOfMonth, reviewOf, targetsIn, weeksOfMonth, type Ciclo } from "../ciclos";
import { obj, str, texts, type Obj } from "../mapping";
import { checkPeriod, focusOf, format, gaps, method, periodName, reviews } from "./mentor-ano";
import { odisseiaExample, odisseiaExport, parseOdisseia, YEARS } from "./odisseia";

/** `key` é o nome no JSON do mentor; `produto`, o do servidor. */
export const FULL_SCOPES = [
  { key: "geral", produto: "", label: "Geral" },
  { key: "app", produto: "app", label: "ImobGrowth App" },
  { key: "web", produto: "web", label: "ImobGrowth Web" },
  { key: "sites", produto: "sites", label: "ImobGrowth Sites" },
];
export const CLIENT_FLOOR = 30;

/** Por escopo (na ordem de FULL_SCOPES), a resposta de getBuOdisseia de cada ano de YEARS. */
export type Plans = Obj[][];

const metas = (temas: Obj, q: number) => texts(temas[`metas_q${q}`]);

/** Número de clientes pagantes citado nas metas do trimestre; nulo se nenhuma cita. */
export function clientsIn(temas: Obj, q: number) {
  const match = metas(temas, q).join("\n").match(/(\d+(?:\.\d{3})*)\s+clientes?\s+pagantes?/i);
  return match ? Number(match[1].replace(/\./g, "")) : null;
}

export function alertsOf(plans: Plans, ano: number) {
  const i = YEARS.indexOf(ano);
  const temas = plans.map((years) => obj(years[i]?.temasTrimestres));
  const out: string[] = [];
  const quarters = (list: number[]) => list.map((q) => `Q${q}`).join(", ");
  FULL_SCOPES.forEach(({ label }, s) => {
    if (!str(plans[s][i]?.palavra)) out.push(`${label}: ano sem tema.`);
    const noTheme = [1, 2, 3, 4].filter((q) => !str(temas[s][String(q)]));
    const noGoals = [1, 2, 3, 4].filter((q) => !metas(temas[s], q).length);
    if (noTheme.length) out.push(`${label}: sem tema em ${quarters(noTheme)}.`);
    if (noGoals.length) out.push(`${label}: sem metas em ${quarters(noGoals)}.`);
  });
  const [geral, ...products] = temas;
  const planned = (t: Obj, q: number) => targetsIn(t, q).length > 0;
  const orphan = [1, 2, 3, 4].filter((q) => !planned(geral, q) && products.some((p) => planned(p, q)));
  const unsupported = [1, 2, 3, 4].filter((q) => planned(geral, q) && !products.some((p) => planned(p, q)));
  if (orphan.length) out.push(`Produto com alvos onde o Geral está vazio: ${quarters(orphan)}.`);
  if (unsupported.length) out.push(`Geral com alvos sem nenhum produto sustentando: ${quarters(unsupported)}.`);
  const cited = [1, 2, 3, 4].map((q) => clientsIn(geral, q)).filter((n): n is number => n !== null);
  if (!cited.length) out.push("Geral: nenhuma meta cita clientes pagantes.");
  else if (Math.max(...cited) < CLIENT_FLOOR) out.push(`Geral: as metas citam no máximo ${Math.max(...cited)} clientes pagantes, abaixo do piso de ${CLIENT_FLOOR}.`);
  return out;
}

export function fullPrompt(plans: Plans, dados: string) {
  const blocks = FULL_SCOPES.map(({ label }, s) => {
    const plan = odisseiaExport(plans[s]);
    const done = YEARS.flatMap((ano, i) => {
      const text = reviews(obj(plans[s][i]?.temasTrimestres), ano);
      return text ? [`[${ano}]\n${text}`] : [];
    });
    return `--- ODISSEIA ${label.toUpperCase()} ---
Plano: ${plan.length ? JSON.stringify(plan) : "nada preenchido."}
Revisões de ciclo: ${done.length ? `\n${done.join("\n")}` : "nenhuma ainda."}`;
  });
  const alerts = YEARS.map((ano) => `${ano}: ${alertsOf(plans, ano).join(" ") || "sem alertas."}`);
  const example = pretty({ odisseias: [{ escopo: "app", anos: (JSON.parse(odisseiaExample(YEARS[0])) as Obj).anos }] });

  return `Seja o meu mentor de negócios para o ImobGrowth inteiro (Sistema Triforce · Odisseia ${YEARS[0]}–${YEARS[4]}). Fale comigo como um mentor experiente: direto, franco, com opinião própria, sem bajulação e sem frases genéricas. Se o plano for fraco ou fantasioso, diga e mostre por quê.

=== CONTEXTO ===
Hoje é ${new Date().toLocaleDateString("pt-BR")}. São quatro Odisseias: a Geral é a do ImobGrowth como um todo; App (APK Android), Web (painel do corretor) e Sites (sites dos clientes) são os produtos que precisam sustentá-la. Sou fundador solo: o mesmo tempo e o mesmo caixa atendem as quatro.

${blocks.join("\n\n")}

=== ALERTAS DE COERÊNCIA ===
${alerts.join("\n")}
${dados ? `\n=== DADOS REAIS DO SISTEMA ===\n${dados}\n` : ""}
=== COMO QUERO A MENTORIA ===
1. Antes de qualquer pergunta, dê o diagnóstico do conjunto: veredito em uma frase; contradições entre o Geral, o App, o Web e o Sites; trimestres em que a soma do trabalho não cabe em uma pessoa; os três maiores riscos; o que cortar.
2. Depois faça no máximo 5 perguntas, UMA POR VEZ, esperando a resposta, cada uma já com a sua sugestão. Só pergunte o que não estiver nos dados e mudar o plano. Zero ou "sem dados" é informação: não invente números.
3. Em seguida proponha os ajustes, cada um com o porquê, começando pelo Geral e descendo para App, Web e Sites, até a primeira ação desta semana.
4. Carteira de clientes: no mínimo ${CLIENT_FLOOR} clientes pagantes novos por ano NO TOTAL do ImobGrowth, considerando os cancelamentos. A Geral é o total; as metas de App, Web e Sites somam para ela (não são ${CLIENT_FLOOR} para cada). ${CLIENT_FLOOR} é o piso, não o teto.
5. O primeiro cliente é o case: implantar, medir o antes e depois, colher depoimento e usar para vender aos próximos.
6. Não reescreva período que já acabou. Não mude o texto de alvo já revisado: o status fica preso ao texto exato.
7. Só gere o JSON quando eu disser que está aprovado.

=== FORMATO DA RESPOSTA FINAL (IMPORTANTE) ===
Quando eu aprovar, responda SOMENTE com um objeto JSON válido (pode estar num bloco \`\`\`json), neste formato, para eu colar em "Importar" no app:
${example}
Regras:
- "escopo" é "geral", "app", "web" ou "sites"; inclua só as Odisseias, os anos, os meses e as semanas que mudam.
- "trimestres" sempre na ordem Q1 a Q4; use {} no trimestre que não muda.
- Trimestre ou mês que você enviar vai COMPLETO (todos os campos, copiando os que não mudam): campo ausente apaga o que está salvo.
- "ano" de ${YEARS[0]} a ${YEARS[4]}; "mes" de 1 a 12; "semana" de 1 a 52.
- Até 3 objetivos, 3 metas mensuráveis e 3 projetos por trimestre, com até 160 caracteres.
`;
}

/** Valida todas antes de qualquer gravação. */
export function parseFull(text: string) {
  const list = extractAiJson(text).odisseias;
  if (!Array.isArray(list) || !list.length) throw new Error('O JSON precisa ter a lista "odisseias" com pelo menos um escopo.');
  const seen = new Set<string>();
  return (list as unknown[]).map((raw) => {
    const item = obj(raw);
    const scope = FULL_SCOPES.find((s) => s.key === str(item.escopo).toLowerCase());
    if (!scope) throw new Error(`Escopo inválido (${str(item.escopo)}). Use geral, app, web ou sites.`);
    if (seen.has(scope.key)) throw new Error(`O escopo ${scope.key} aparece mais de uma vez.`);
    seen.add(scope.key);
    // Semana sem alvo apagaria a salva.
    const anos = parseOdisseia(JSON.stringify({ anos: item.anos })).map((a) => ({ ...a, semanas: (a.semanas as Obj[]).filter((w) => str(w.alvo)) }));
    return { ...scope, anos };
  });
}

/** Mentor de um ciclo com as quatro Odisseias. */
export function cyclePrompt(ciclo: Ciclo, numero: number, ano: number, plans: Plans, dados: string) {
  const index = YEARS.indexOf(ano);
  const clock = clockOf(ano);
  const week = currentWeek(ano);
  const quarter = quarterOfMonth(monthOfWeek(week));
  const moment = !clock.started
    ? `O ano ainda não começou: faltam ${clock.big} ${clock.label}. Trate como preparação.`
    : clock.pct === 100
      ? "O ano já acabou. Faça o balanço e o que levar para o próximo."
      : `O ano está em andamento (${clock.pct}% percorrido): semana ${week}, ${quarter}º trimestre, ${MONTHS[monthOfWeek(week) - 1]}.`;
  const calendar = MONTHS.map((name, i) => {
    const weeks = weeksOfMonth(i + 1);
    return `${name} ${weeks[0]}–${weeks[weeks.length - 1]}`;
  }).join("; ");

  const blocks = FULL_SCOPES.map(({ label }, s) => {
    const temas = obj(plans[s][index]?.temasTrimestres);
    const plan = odisseiaExport(plans[s]).find((a) => a.ano === ano);
    const arc = YEARS.map((y, i) => `• ${y}${y === ano ? " (este)" : ""}: ${str(plans[s][i]?.palavra) || "sem tema"} — ${str(obj(plans[s][i]?.temasTrimestres).dir_ano) || "sem direção"}`).join("\n");
    const previous = index > 0 ? Object.entries(reviewOf(obj(plans[s][index - 1]?.temasTrimestres), "ano").notas).map(([k, v]) => `${k}: ${str(v)}`).join(" | ") : "";
    return `--- ODISSEIA ${label.toUpperCase()} ---
Cinco anos:
${arc}
${previous ? `Carta ao fim de ${ano - 1}: ${previous}\n` : ""}Plano de ${ano}: ${plan ? JSON.stringify(plan) : "nada preenchido."}
Buracos no plano:
${gaps(temas, quarter)}
${focusOf(temas, ciclo, ano, numero)}Revisões de ciclo:
${reviews(temas, ano) || "nenhuma ainda."}`;
  });

  const [example, rules] = format(ciclo, ano, numero);
  const steps = [
    ...method(ciclo, ano, numero, clock.started ? week : 1),
    `Analise as quatro Odisseias juntas: aponte contradições entre o Geral, o App, o Web e o Sites e o que não cabe em uma pessoa. O piso de ${CLIENT_FLOOR} clientes é o TOTAL do ImobGrowth: o Geral é o total e App, Web e Sites somam para ele.`,
    "O primeiro cliente é o case: implantar, medir o antes e depois, colher depoimento e usar para vender aos próximos.",
    "Não reescreva período que já acabou. Não mude o texto de alvo já revisado: o status fica preso ao texto exato.",
    `Calendário do sistema (semanas por mês): ${calendar}.`,
    "Só gere o JSON quando eu disser que está aprovado.",
  ];

  return `Seja o meu mentor de negócios para ${periodName(ciclo, ano, numero)} no ImobGrowth inteiro (Sistema Triforce · Odisseia). Fale comigo como um mentor experiente: direto, franco, com opinião própria, sem bajulação e sem frases genéricas. Se o plano for fraco ou fantasioso, diga e mostre por quê.

=== CONTEXTO ===
Hoje é ${new Date().toLocaleDateString("pt-BR")}. ${moment}
São quatro Odisseias: a Geral é a do ImobGrowth como um todo; App (APK Android), Web (painel do corretor) e Sites (sites dos clientes) são os produtos que precisam sustentá-la. Sou fundador solo: o mesmo tempo e o mesmo caixa atendem as quatro.

${blocks.join("\n\n")}

=== ALERTAS DE COERÊNCIA EM ${ano} ===
${alertsOf(plans, ano).join("\n") || "Nenhum."}
${dados ? `\n=== DADOS REAIS DO SISTEMA ===\n${dados}\n` : ""}
=== COMO QUERO A MENTORIA ===
${steps.map((text, i) => `${i + 1}. ${text}`).join("\n")}

=== FORMATO DA RESPOSTA FINAL (IMPORTANTE) ===
Quando eu aprovar, responda SOMENTE com um objeto JSON válido (pode estar num bloco \`\`\`json), neste formato, para eu colar em "Importar" no app:
${pretty({ odisseias: [{ escopo: "geral", anos: (JSON.parse(example) as Obj).anos }] })}
Regras:
- "escopo" é "geral", "app", "web" ou "sites"; inclua um item por Odisseia que muda.
${rules.map((r) => `- ${r}`).join("\n")}
`;
}

export function parseCycle(text: string, ciclo: Ciclo, ano: number, numero: number) {
  return parseFull(text).map((scope) => {
    if (scope.anos.length !== 1) throw new Error(`Este mentor é de ${periodName(ciclo, ano, numero)}: envie só o ano ${ano} em cada escopo.`);
    return { ...scope, anos: [checkPeriod(scope.anos[0], ciclo, ano, numero)] };
  });
}
