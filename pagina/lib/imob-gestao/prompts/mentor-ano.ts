// Mentor IA de um ciclo da Odisseia (ano, trimestre, mês ou semana): o plano, as revisões e os dados reais num prompt;
// a resposta só altera o período do ciclo.
import { clockOf, currentWeek, MONTHS, monthOfWeek, monthsOfQuarter, phaseOf, quarterOfMonth, reviewOf, scoreOf, statusOf, streakOf, targetsIn, weeksOfMonth, type Ciclo, type Status } from "../ciclos";
import { obj, str, texts, type Obj } from "../mapping";
import { pretty } from "../ai";
import { LEVELS, odisseiaExample, odisseiaExport, parseOdisseia, YEARS } from "./odisseia";

const STATUS: Record<Status, string> = { feito: "FEITO", parcial: "PARCIAL", nao: "NÃO FEITO" };
const statusLabel = (v: string) => STATUS[v as Status] ?? "sem veredito";

const notes = (values: Record<string, string>) =>
  Object.entries(values).map(([k, v]) => `${k}: ${str(v)}`).join(" | ");

/** O que já foi revisado no ano. */
export function reviews(temas: Obj, ano: number) {
  const lines: string[] = [];
  const letter = reviewOf(temas, "ano");
  if (notes(letter.notas)) lines.push(`Carta do ano — ${notes(letter.notas)}`);
  for (const q of [1, 2, 3, 4]) {
    const r = reviewOf(temas, "trimestre", q);
    const targets = targetsIn(temas, q);
    const score = scoreOf(targets, r.itens);
    if (!r.em && !score.reviewed) continue;
    lines.push(`Q${q}: placar ${score.pct ?? 0}% (${score.reviewed} de ${score.total} revisados); decisão: ${r.veredito || "nenhuma"}${notes(r.notas) ? `; ${notes(r.notas)}` : ""}`);
    for (const t of targets) {
      const status = statusOf(r.itens, t.tipo, t.texto);
      if (status) lines.push(`  - [${STATUS[status]}] ${t.tipo}: ${t.texto}`);
    }
  }
  for (let m = 1; m <= 12; m++) {
    const r = reviewOf(temas, "mes", m);
    if (r.em) lines.push(`${MONTHS[m - 1]}: ${statusLabel(r.veredito)}${notes(r.notas) ? `; ${notes(r.notas)}` : ""}`);
  }
  for (let s = 1; s <= 52; s++) {
    const r = reviewOf(temas, "semana", s);
    if (r.em) lines.push(`Semana ${s}: ${statusLabel(r.veredito)}${notes(r.notas) ? `; ${notes(r.notas)}` : ""}`);
  }
  if (lines.length) lines.push(`Semanas cumpridas em sequência: ${streakOf(temas, ano)}`);
  return lines.join("\n");
}

/** Buracos do plano, para o mentor não precisar descobrir. */
function gaps(temas: Obj, quarter: number) {
  const lines: string[] = [];
  const noTheme = [1, 2, 3, 4].filter((q) => !str(temas[String(q)]));
  const noTargets = [1, 2, 3, 4].filter((q) => !targetsIn(temas, q).length);
  const noMilestone = MONTHS.filter((_, i) => !str(temas[`mes_${i + 1}_marco`]));
  const noWeek = [1, 2, 3].flatMap((i) => weeksOfMonth((quarter - 1) * 3 + i)).filter((s) => !str(temas[`sem_${s}_alvo`]));
  if (!str(temas.dir_ano)) lines.push("• Sem direcionamento central.");
  if (noTheme.length) lines.push(`• Trimestres sem tema: ${noTheme.map((q) => `Q${q}`).join(", ")}.`);
  if (noTargets.length) lines.push(`• Trimestres sem alvos: ${noTargets.map((q) => `Q${q}`).join(", ")}.`);
  if (noMilestone.length) lines.push(`• Meses sem marco: ${noMilestone.join(", ")}.`);
  if (noWeek.length) lines.push(`• Semanas sem alvo no Q${quarter}: ${noWeek.join(", ")}.`);
  return lines.join("\n") || "• Nenhum buraco evidente.";
}

const weeksOfQuarter = (q: number) => monthsOfQuarter(q).flatMap(weeksOfMonth);
/** A semana revisada e a seguinte, que é a que se planeja. */
const weeksOfWeek = (s: number) => (s < 52 ? [s, s + 1] : [s]);

export function periodName(ciclo: Ciclo, ano: number, numero: number) {
  if (ciclo === "ano") return String(ano);
  if (ciclo === "trimestre") return `${numero}º trimestre de ${ano}`;
  return ciclo === "mes" ? `${MONTHS[numero - 1]} de ${ano}` : `semana ${numero} de ${ano}`;
}

/** O período em foco, em destaque sobre o plano do ano. */
function focusOf(temas: Obj, ciclo: Ciclo, ano: number, numero: number) {
  if (ciclo === "ano") return "";
  const value = (k: string) => str(temas[k]) || "-";
  const week = (s: number) => `Semana ${s}: ${value(`sem_${s}_alvo`)}`;
  const month = (m: number) => `${MONTHS[m - 1]}: tema="${value(`mes_${m}_tema`)}" | marco="${value(`mes_${m}_marco`)}" | foco da revisão="${value(`mes_${m}_revisao`)}"`;
  const q = ciclo === "trimestre" ? numero : quarterOfMonth(ciclo === "mes" ? numero : monthOfWeek(numero));
  const phase = { passado: "já acabou", agora: "em andamento", futuro: "ainda não começou" }[phaseOf(ano, q)];
  const lines = [
    `Q${q} (${phase}): tema="${value(String(q))}" | papel="${value(`papel_${q}`)}" | foco="${value(`foco_${q}`)}"`,
    ...targetsIn(temas, q).map((t) => `  - ${t.tipo}: ${t.texto}`),
  ];
  if (ciclo === "trimestre") {
    lines.push(...monthsOfQuarter(q).map(month), ...weeksOfQuarter(q).map(week));
    if (q > 1) {
      const before = reviewOf(temas, "trimestre", q - 1);
      const left = targetsIn(temas, q - 1).filter((t) => statusOf(before.itens, t.tipo, t.texto) !== "feito");
      if (left.length) lines.push(`Sem registro de feito no Q${q - 1}: ${left.map((t) => t.texto).join("; ")}`);
    }
  } else if (ciclo === "mes") {
    lines.push(month(numero), ...weeksOfMonth(numero).map(week));
  } else {
    lines.push(month(monthOfWeek(numero)), ...[numero - 1, ...weeksOfWeek(numero)].filter((s) => s >= 1).map(week));
  }
  return `\n=== FOCO DESTA MENTORIA: ${periodName(ciclo, ano, numero).toUpperCase()} ===\n${lines.join("\n")}\n`;
}

/** Como o mentor trabalha em cada ciclo (itens 1 a 3 e a regra de clientes). */
function method(ciclo: Ciclo, ano: number, numero: number, nextAction: number) {
  const name = periodName(ciclo, ano, numero);
  const ask = (n: number) => `Depois faça no máximo ${n} perguntas, UMA POR VEZ, esperando a resposta, cada uma já com a sua sugestão. Só pergunte o que não estiver nos dados e mudar o plano. Zero ou "sem dados" é informação: não invente números.`;
  return {
    ano: [
      `Antes de qualquer pergunta, analise tudo acima e me entregue o diagnóstico: veredito de ${name} em uma frase; o que está forte; os três maiores riscos; contradições entre plano, revisões e dados reais; o que falta.`,
      ask(5),
      `Em seguida proponha os ajustes, cada um com o porquê, e diga o que cortar. Desça do ano até a primeira ação da semana ${nextAction}.`,
      `Carteira de clientes: no mínimo 30 clientes pagantes novos em ${ano}, considerando os cancelamentos. 30 é o piso, não o teto. Distribua pelos trimestres.`,
    ],
    trimestre: [
      `Antes de qualquer pergunta, dê o diagnóstico do ${name}: veredito em uma frase; o que ele precisa provar para o ano; quais alvos não movem as metas; os três maiores riscos; o que falta.`,
      ask(4),
      "Em seguida proponha tema, papel, foco e alvos, o marco de cada um dos três meses e o alvo de cada semana. Diga o que cortar ou empurrar para o próximo trimestre.",
      `Carteira de clientes: o ano pede no mínimo 30 pagantes novos. Diga quantos este trimestre precisa trazer, considerando o que já foi feito e os cancelamentos.`,
    ],
    mes: [
      `Antes de qualquer pergunta, dê o diagnóstico de ${name}: o marco prova alguma coisa para o trimestre? É entregável em um mês? O que nas semanas não leva até ele? Qual o maior risco?`,
      ask(3),
      "Em seguida proponha o marco, o foco da revisão e um alvo por semana, em sequência, até o entregável. Diga o que não fazer neste mês.",
      "Clientes: diga quantas conversas, propostas e clientes pagantes novos o mês precisa gerar para o ano chegar a pelo menos 30.",
    ],
    semana: [
      `Antes de qualquer pergunta, dê o diagnóstico da ${name}: o alvo move o marco do mês? Cabe em uma semana? O que a semana anterior ensina?`,
      ask(2),
      "Em seguida feche uma única missão, as três ações dela por ordem, o bloqueio mais provável e a primeira ação de hoje. Se a semana já passou, faça o balanço e defina a missão da seguinte.",
      "Clientes: pelo menos uma das três ações precisa aproximar um cliente pagante.",
    ],
  }[ciclo];
}

/** O JSON que cada ciclo aceita e as regras dele. */
function format(ciclo: Ciclo, ano: number, numero: number): [string, string[]] {
  const filled = "Trimestre ou mês que você enviar vai COMPLETO (todos os campos, copiando os que não mudam): campo ausente apaga o que está salvo.";
  const targets = "Até 3 objetivos, 3 metas mensuráveis e 3 projetos por trimestre, com até 160 caracteres.";
  const week = (semana: number) => ({ semana, alvo: "Alvo da semana (até 160 caracteres)" });
  const month = (mes: number) => ({ mes, tema: "Tema do mês", marco: "Entregável do mês", revisao: "Foco da revisão mensal" });
  const wrap = (content: Obj) => pretty({ anos: [{ ano, ...content }] });
  if (ciclo === "ano") {
    return [odisseiaExample(ano), [`Envie apenas o ano ${ano}.`, '"trimestres" sempre na ordem Q1 a Q4; use {} no trimestre que não muda.', filled, "Meses e semanas que não mudam ficam de fora.", targets]];
  }
  if (ciclo === "trimestre") {
    const quarter = { tema: "Tema do trimestre", papel: "Papel estratégico", foco: "Foco dominante", objetivos: ["Objetivo"], metas: ["Meta com número e unidade"], projetos: ["Projeto"] };
    const weeks = weeksOfQuarter(numero);
    return [
      wrap({ trimestres: [1, 2, 3, 4].map((q) => (q === numero ? quarter : {})), meses: [month(monthsOfQuarter(numero)[0])], semanas: [week(weeks[0])] }),
      [`Altere só o ${numero}º trimestre de ${ano}: a lista "trimestres" tem 4 posições e as outras ficam {}.`, `Meses permitidos: ${monthsOfQuarter(numero).join(", ")}. Semanas permitidas: ${weeks[0]} a ${weeks[weeks.length - 1]}.`, filled, targets],
    ];
  }
  const weeks = ciclo === "mes" ? weeksOfMonth(numero) : weeksOfWeek(numero);
  return [
    wrap(ciclo === "mes" ? { meses: [month(numero)], semanas: [week(weeks[0])] } : { semanas: weeks.map(week) }),
    ciclo === "mes"
      ? [`Envie só o mês ${numero} e as semanas ${weeks.join(", ")} de ${ano}.`, filled]
      : [`Envie só as semanas ${weeks.join(" e ")} de ${ano}.`],
  ];
}

/** `years[i]` é a resposta de getBuOdisseia do ano `YEARS[i]`. */
export function mentorPrompt(ciclo: Ciclo, numero: number, produto: string, ano: number, years: Obj[], dados: string) {
  const index = YEARS.indexOf(ano);
  const temas = obj(years[index]?.temasTrimestres);
  const plan = odisseiaExport(years).find((a) => a.ano === ano);
  const clock = clockOf(ano);
  const week = currentWeek(ano);
  const quarter = quarterOfMonth(monthOfWeek(week));
  const moment = !clock.started
    ? `O ano ainda não começou: faltam ${clock.big} ${clock.label}. Trate como preparação.`
    : clock.pct === 100
      ? "O ano já acabou. Faça o balanço e o que levar para o próximo."
      : `O ano está em andamento (${clock.pct}% percorrido): semana ${week}, ${quarter}º trimestre, ${MONTHS[monthOfWeek(week) - 1]}.`;
  const previous = index > 0 ? notes(reviewOf(obj(years[index - 1]?.temasTrimestres), "ano").notas) : "";
  const arc = YEARS.map((y, i) => `• ${y}${y === ano ? " (este)" : ""}: ${str(years[i]?.palavra) || "sem tema"} — ${str(obj(years[i]?.temasTrimestres).dir_ano) || "sem direção"}`).join("\n");
  const calendar = MONTHS.map((name, i) => {
    const weeks = weeksOfMonth(i + 1);
    return `${name} ${weeks[0]}–${weeks[weeks.length - 1]}`;
  }).join("; ");

  const [example, rules] = format(ciclo, ano, numero);
  const steps = [
    ...method(ciclo, ano, numero, clock.started ? week : 1),
    "O primeiro cliente é o case: implantar, medir o antes e depois, colher depoimento e usar para vender aos próximos.",
    "Não reescreva período que já acabou. Não mude o texto de alvo já revisado: o status fica preso ao texto exato.",
    `Calendário do sistema (semanas por mês): ${calendar}.`,
    "Só gere o JSON quando eu disser que está aprovado.",
  ];

  return `Seja o meu mentor de negócios para ${periodName(ciclo, ano, numero)} (Sistema Triforce · Odisseia). Fale comigo como um mentor experiente: direto, franco, com opinião própria, sem bajulação e sem frases genéricas. Se o plano for fraco ou fantasioso, diga e mostre por quê.

=== CONTEXTO ===
${LEVELS[produto]}
Hoje é ${new Date().toLocaleDateString("pt-BR")}. ${moment}

=== OS CINCO ANOS (para manter a coerência) ===
${arc}
${previous ? `\nCarta que escrevi ao fim de ${ano - 1} — ${previous}\n` : ""}
=== PLANO ATUAL DE ${ano} ===
${plan ? JSON.stringify(plan) : "Ainda não há nada preenchido."}

=== BURACOS NO PLANO ===
${gaps(temas, quarter)}
${focusOf(temas, ciclo, ano, numero)}
=== O QUE ACONTECEU (minhas revisões de ciclo) ===
${reviews(temas, ano) || "Ainda não revisei nenhum ciclo deste ano."}
${dados ? `\n=== DADOS REAIS DO SISTEMA ===\n${dados}\n` : ""}
=== COMO QUERO A MENTORIA ===
${steps.map((text, i) => `${i + 1}. ${text}`).join("\n")}

=== FORMATO DA RESPOSTA FINAL (IMPORTANTE) ===
Quando eu aprovar, responda SOMENTE com um objeto JSON válido (pode estar num bloco \`\`\`json), neste formato, para eu colar em "Importar" no app:
${example}
Regras:
${rules.map((r) => `- ${r}`).join("\n")}
`;
}

/** Recusa o que sai do período do ciclo, para o mentor da semana não reescrever o ano. */
export function parseMentor(text: string, ciclo: Ciclo, ano: number, numero: number) {
  const parsed = parseOdisseia(text);
  const name = periodName(ciclo, ano, numero);
  const outside = () => new Error(`Este mentor é de ${name}: o JSON traz algo fora desse período.`);
  if (parsed.length !== 1 || parsed[0].ano !== ano) throw outside();
  const item = parsed[0];
  const quarters = item.trimestres as Obj[];
  const months = item.meses as Obj[];
  // Semana sem alvo apagaria a salva.
  const weeks = (item.semanas as Obj[]).filter((w) => str(w.alvo));
  if (ciclo === "ano") return [{ ...item, semanas: weeks }];

  const [allowedMonths, allowedWeeks] = ciclo === "trimestre"
    ? [monthsOfQuarter(numero), weeksOfQuarter(numero)]
    : ciclo === "mes" ? [[numero], weeksOfMonth(numero)] : [[], weeksOfWeek(numero)];
  const changed = quarters.map((t) => !!str(t.tema) || ["objetivos", "metas", "projetos"].some((k) => texts(t[k]).length));
  if (item.tema || item.direcao
    || changed.some((c, i) => c && (ciclo !== "trimestre" || i !== numero - 1))
    || months.some((m) => !allowedMonths.includes(m.mes as number))
    || weeks.some((w) => !allowedWeeks.includes(w.semana as number))) throw outside();
  if (!changed.some(Boolean) && !months.length && !weeks.length) throw new Error("Nada para importar neste período.");
  return [{ ...item, semanas: weeks }];
}
