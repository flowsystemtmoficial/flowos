// Mentor IA da Visão: um briefing só, com o mapeamento recortado no nicho em foco e a equipe. É conversa: nada é importado.
import { AREAS, BONDS, SITUATIONS, costOf, frontsOf, STATES, type Team } from "@/components/gestao/team/model";
import { toMarkdown } from "../ai";
import type { Market } from "../business";
import { featureSheets } from "../features-context";
import { focusNiche, list, obj, saveDetails, str, type Obj } from "../mapping";
import { P } from "@/lib/gestao/product";
import { money } from "../tenants";
import type { BuMetrics } from "../types";
import { dossier } from "./mapping";
import { reviews } from "./mentor-ano";
import { CLIENT_FLOOR, FULL_SCOPES, type Plans } from "./mentor-geral";
import { odisseiaExport, YEARS } from "./odisseia";

/** Metas e revisões de cada Odisseia, na ordem de FULL_SCOPES. */
function goalsContext(plans: Plans) {
  return FULL_SCOPES.map(({ label }, s) => {
    const plan = odisseiaExport(plans[s]);
    const done = YEARS.flatMap((ano, i) => {
      const text = reviews(obj(plans[s][i]?.temasTrimestres), ano);
      return text ? [`[${ano}]\n${text}`] : [];
    });
    return `--- ODISSEIA ${label.toUpperCase()} ---
Plano: ${plan.length ? JSON.stringify(plan) : "nada preenchido."}
Revisões de ciclo: ${done.length ? `\n${done.join("\n")}` : "nenhuma ainda."}`;
  }).join("\n\n");
}

/** Só quem é deste produto ou da empresa toda, sem os dados da conta de acesso. */
function teamContext(team: Team, mrr: number) {
  const rows = (team.membros ?? []).map((m, i) => ({ m, i })).filter((r) => r.m.area in AREAS);
  if (!rows.length) return "Nenhuma pessoa cadastrada.";
  const people = rows.map(({ m }) => {
    const facts = [
      SITUATIONS[m.situacao] ?? m.situacao,
      BONDS[m.vinculo] ?? m.vinculo,
      m.horasSemana ? `${m.horasSemana} h/semana` : "",
      `${money(costOf(m, mrr))}/mês${m.percentualMrr ? ` (${m.percentualMrr}% do MRR)` : ""}`,
      m.disponibilidade,
      m.quando ? `entra em ${m.quando}` : "",
      m.lider ? "lidera" : "",
      m.frentes?.length ? `frentes: ${m.frentes.join(", ")}` : "sem frente marcada",
      m.habilidades?.length ? `habilidades: ${m.habilidades.join(", ")}` : "",
    ].filter(Boolean);
    return `- ${[m.nome, m.funcao].filter(Boolean).join(", ")}: ${facts.join("; ")}`;
  });
  const fronts = frontsOf(rows.filter((r) => r.m.situacao === "atual"), rows.filter((r) => r.m.situacao === "planejado"))
    .map((f) => `- ${f.label}: ${STATES[f.state].label} (${f.people.length} hoje, ${f.hires.length} planejadas)`);
  const budget = team.orcamentoContratacaoMensal ? money(team.orcamentoContratacaoMensal) : "não definido";
  return `${people.join("\n")}

Cobertura por frente:
${fronts.join("\n")}

Teto de contratação por mês: ${budget}${team.observacoes ? `\nObservações: ${team.observacoes}` : ""}`;
}

/** O que o PDV, o App, o Painel web e o Site oferecem, com a situação marcada nas telas de Funcionalidades. */
function featuresContext(market: Market) {
  return featureSheets(market).map(({ surface, summary, brief }) =>
    `--- ${P.name.toUpperCase()} ${surface.toUpperCase()} ---\n${summary}\n\n${brief}`).join("\n\n");
}

/** O veredito salvo, ou só o aviso quando ele decidiu sobre um nicho que não é mais o foco. */
function verdictContext(market: Market) {
  const saved = obj(market.details?.market_dossier_json);
  // O prompt do veredito pede o nicho decidido em primeiro no ranking.
  const decided = str(list(saved.ranking)[0]?.nicho);
  const focus = str(focusNiche(market)?.name);
  if (decided && focus && decided.trim().toLowerCase() !== focus.trim().toLowerCase()) {
    return `\n=== VEREDITO ===\nO veredito salvo decidiu sobre "${decided}" e o nicho em foco hoje é "${focus}": está desatualizado e ficou de fora. Dê o seu.\n`;
  }
  const text = toMarkdown(saved).trim();
  return text ? `\n=== VEREDITO ATUAL (confirme ou conteste) ===\n${text}\n` : "";
}

/** Chave, rótulo, exemplo e linhas de cada campo de "Situação e decisões". */
export const MENTOR_FIELDS: [string, string, string, number][] = [
  ["piloto", "Piloto", "Quem é, se já aceitou e o que falta para começar", 2],
  ["horas", "Minhas horas por semana", "Ex.: 12 h, em 2 noites de 3 h e 6 h no fim de semana", 1],
  ["campo", "Pessoa de campo", "Já existe? Se não, até quando vai achar?", 1],
  ["pendente", "Decisão pendente", "O que falta decidir e até quando", 2],
  ["decisoes", "Decisões da última mentoria", "Cole aqui o bloco DECISÕES que o mentor entregar", 6],
];

// Chave reservada em `product_maps_json`, como as das Funcionalidades: o servidor já preserva esse campo.
const NOTES_KEY = "mentor_visao";
export const mentorNotes = (market: Market) => obj(obj(market.details?.product_maps_json)[NOTES_KEY]);
export const saveMentorNotes = (market: Market, notes: Record<string, string>) =>
  saveDetails(market, { product_maps_json: JSON.stringify({ ...obj(market.details?.product_maps_json), [NOTES_KEY]: notes }) });

/** Os números do sistema e o que o fundador escreveu. */
function situationContext(market: Market, kpis: BuMetrics["kpis"] | undefined) {
  const notes = mentorNotes(market);
  const lines = [
    kpis && `- Clientes ativos: ${kpis.clientesAtivos}${kpis.emTeste ? ` (e ${kpis.emTeste} em teste)` : ""} · MRR: ${money(kpis.mrr)}`,
    ...MENTOR_FIELDS.map(([key, label]) => str(notes[key]) && `- ${label}: ${str(notes[key])}`),
  ].filter(Boolean);
  return lines.length ? `=== SITUAÇÃO HOJE ===\n${lines.join("\n")}\n\n` : "";
}

export function visaoPrompt({ market, personas, team, kpis, plans }: { market: Market; personas: Obj[]; team: Team | undefined; kpis: BuMetrics["kpis"] | undefined; plans: Plans | undefined }) {
  // Os catálogos de funcionalidades são dos produtos de restaurante: só o ChefGrowth tem.
  const features = P.id === "chefgrowth";
  const rules = [
    "Antes de qualquer pergunta, dê o diagnóstico do conjunto: veredito em uma frase; contradições entre mercado, nicho, dores, persona, concorrentes e equipe; os três maiores riscos; o que cortar.",
    "Diga se a equipe atual dá conta de atacar o nicho em foco e qual frente é o gargalo.",
    "Confronte as metas com o dossiê e com a equipe: o que não cabe, o que contradiz o nicho ou a meta de mercado e o que falta.",
    "Depois faça no máximo 5 perguntas, UMA POR VEZ, esperando a resposta, cada uma já com a sua sugestão. Só pergunte o que não estiver na SITUAÇÃO HOJE nem no dossiê e mudar o plano. Não reabra o que já está em decisões, a não ser que um dado mostre que ficou errado. A primeira resposta traz só os itens 1 a 3 e a primeira pergunta; o que vem nos itens seguintes só entra depois da última resposta.",
    features && "Confronte as funcionalidades com o nicho em foco: o que já posso vender, o que preciso provar ou consertar primeiro e quais dores nenhuma funcionalidade resolve.",
    `Feche com um plano de 30 dias, começando pela primeira ação desta semana${features ? " e incluindo essa prova do produto" : ""}.`,
    "Os horários e a rotina que aparecem no dossiê (visitas, ligações, mensagens) são o melhor momento para o cliente, não a minha agenda. Só proponha ações que caibam na disponibilidade descrita em EQUIPE. Quando o melhor horário do cliente cair fora dela, diga isso e proponha como contornar.",
    "Não invente número: o que faltar no dossiê, aponte como lacuna e diga como levantar.",
    "Quando os dados se contradisserem, vale nesta ordem: o que eu responder nesta conversa, a SITUAÇÃO HOJE, a EQUIPE com as observações, o nicho em foco, as METAS e, por último, o resto do dossiê. Aponte a contradição.",
    "Seja curto: o diagnóstico com os itens 1 a 3 em até 600 palavras, cada pergunta em até 150 e o fechamento em até 700.",
    "Termine o fechamento com um bloco DECISÕES, fora do limite de palavras: uma linha por decisão, com a data quando houver, juntando as anteriores que continuam valendo. Vou colar esse bloco de volta no sistema.",
  ].filter(Boolean).map((rule, i) => `${i + 1}. ${rule}`).join("\n");

  return `Seja o meu mentor de negócios para o ${P.name}. Fale comigo como um mentor experiente: direto, franco, com opinião própria, sem bajulação e sem frases genéricas. Se o plano for fraco ou fantasioso, diga e mostre por quê.

=== CONTEXTO ===
Hoje é ${new Date().toLocaleDateString("pt-BR")}. Sou fundador solo. Abaixo está o que mapeei: mercado, concorrentes, nicho em foco, dores, personas, ${features ? "funcionalidades, " : ""}equipe e metas.

${situationContext(market, kpis)}=== DOSSIÊ ===
${dossier(market, P.name, personas, { focusOnly: true }).body}
${features ? `=== FUNCIONALIDADES DO PDV, DO APP, DO PAINEL WEB E DO SITE ===
Tudo listado já existe no produto. "Não testado" quer dizer que ainda não provei que funciona, e não que falta construir. O que não está nestas listas nem marcado "nós: sim" na comparação de funções não existe: os campos "IA entra" do dossiê são ideias, não funcionalidades.

${featuresContext(market)}

` : ""}=== METAS (Odisseia ${YEARS[0]}–${YEARS[4]}) ===
Piso: ${CLIENT_FLOOR} clientes pagantes novos por ano no total do ${P.name}.

${plans ? goalsContext(plans) : "Não foi possível carregar as metas."}

=== EQUIPE ===
${team ? teamContext(team, kpis?.mrr ?? 0) : "Não foi possível carregar a equipe."}
${verdictContext(market)}
=== COMO QUERO A MENTORIA ===
${rules}
`;
}
