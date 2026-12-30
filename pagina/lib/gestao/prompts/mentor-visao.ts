// Mentor IA da Visão: um briefing só, com o mapeamento inteiro e a equipe. É conversa: nada é importado.
import { boardOf, exportOf, read, stats, verdict as saleVerdict, type Get } from "@/components/gestao/features/model";
import { AREAS, BONDS, SITUATIONS, costOf, frontsOf, STATES, type Team } from "@/components/gestao/team/model";
import { toMarkdown } from "../ai";
import { APP_CATALOG } from "../app-features";
import type { Market } from "../business";
import { PDV_CATALOG } from "../pdv-features";
import { competitorMap, list, obj, str, type Obj } from "../mapping";
import { P } from "@/lib/gestao/product";
import { money } from "../tenants";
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

/** O que o PDV e o App oferecem, com a situação marcada nas telas de Funcionalidades. */
function featuresContext(market: Market) {
  const maps = obj(market.details?.product_maps_json);
  return [PDV_CATALOG, APP_CATALOG].map((catalog) => {
    const board = boardOf(catalog);
    const marks = obj(maps[catalog.storeKey]);
    const get: Get = (id) => read(marks, id);
    const s = stats(board.items, get);
    return `--- ${P.name.toUpperCase()} ${board.surface.toUpperCase()} ---
Dá para vender hoje? ${saleVerdict(board, get).title}. Essenciais provadas: ${s.criticalWorks} de ${s.critical}. No total: ${s.works} funcionam, ${s.broken} com problema e ${s.untested} sem teste.

${exportOf(board.items, get).body}`;
  }).join("\n\n");
}

export function visaoPrompt({ market, personas, team, mrr, plans }: { market: Market; personas: Obj[]; team: Team | undefined; mrr: number; plans: Plans | undefined }) {
  // Só o que está respondido: uma lista de "não informado" é ruído no briefing.
  const ours = list(competitorMap(market.details ?? {}).funcionalidades)
    .filter((f) => str(f.nos))
    .map((f) => `- ${str(f.nome)}: ${str(f.nos)}`);
  const verdict = toMarkdown(obj(market.details?.market_dossier_json)).trim();

  return `Seja o meu mentor de negócios para o ${P.name}. Fale comigo como um mentor experiente: direto, franco, com opinião própria, sem bajulação e sem frases genéricas. Se o plano for fraco ou fantasioso, diga e mostre por quê.

=== CONTEXTO ===
Hoje é ${new Date().toLocaleDateString("pt-BR")}. Sou fundador solo. Abaixo está tudo o que mapeei: mercado, concorrentes, nichos, dores, personas, funcionalidades, equipe e metas.

=== DOSSIÊ ===
${dossier(market, P.name, personas).body}
${ours.length ? `\n=== O QUE O NOSSO PRODUTO JÁ TEM (comparado aos concorrentes) ===\n${ours.join("\n")}\n` : ""}
=== FUNCIONALIDADES DO PDV E DO APP ===
Tudo listado já existe no produto. "Não testado" quer dizer que ainda não provei que funciona, e não que falta construir.

${featuresContext(market)}

=== METAS (Odisseia ${YEARS[0]}–${YEARS[4]}) ===
Piso: ${CLIENT_FLOOR} clientes pagantes novos por ano no total do ${P.name}.

${plans ? goalsContext(plans) : "Não foi possível carregar as metas."}

=== EQUIPE ===
${team ? teamContext(team, mrr) : "Não foi possível carregar a equipe."}
${verdict ? `\n=== VEREDITO ATUAL (confirme ou conteste) ===\n${verdict}\n` : ""}
=== COMO QUERO A MENTORIA ===
1. Antes de qualquer pergunta, dê o diagnóstico do conjunto: veredito em uma frase; contradições entre mercado, nicho, dores, persona, concorrentes e equipe; os três maiores riscos; o que cortar.
2. Diga se a equipe atual dá conta de atacar o nicho em foco e qual frente é o gargalo.
3. Confronte as metas com o dossiê e com a equipe: o que não cabe, o que contradiz o nicho ou a meta de mercado e o que falta.
4. Depois faça no máximo 5 perguntas, UMA POR VEZ, esperando a resposta, cada uma já com a sua sugestão. Só pergunte o que não estiver no dossiê e mudar o plano.
5. Confronte as funcionalidades com o nicho em foco: o que já posso vender, o que preciso provar ou consertar primeiro e quais dores nenhuma funcionalidade resolve.
6. Feche com um plano de 30 dias, começando pela primeira ação desta semana e incluindo essa prova do produto.
7. Os horários e a rotina que aparecem no dossiê (visitas, ligações, mensagens) são o melhor momento para o cliente, não a minha agenda. Só proponha ações que caibam na disponibilidade descrita em EQUIPE. Quando o melhor horário do cliente cair fora dela, diga isso e proponha como contornar.
8. Não invente número: o que faltar no dossiê, aponte como lacuna e diga como levantar.
`;
}
