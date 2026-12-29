// Montar a equipe com IA externa: o briefing e a leitura da resposta.
// Para a IA vai a função de cada pessoa, nunca o nome nem o e-mail; quem já está no time é `p1`, `p2`…
import { AREAS, BONDS, FRONTS, STATES, costOf, frontsOf, type FrontKey, type Member, type Team } from "@/components/gestao/team/model";
import { P } from "@/lib/gestao/product";
import { cleanList, cleanMoney, cleanText, extractAiJson } from "../ai";
import type { Market } from "../business";
import { list, obj, str, type Obj } from "../mapping";
import { INFRA_KEY } from "../queries";
import { money } from "../tenants";
import { dossier } from "./mapping";

/** Só quem é deste produto ou da empresa toda; `id` é a posição no documento completo. */
const mine = (team: Team) =>
  (team.membros ?? []).map((m, i) => ({ m, i, id: `p${i + 1}` })).filter((r) => r.m.area in AREAS);

export function teamPrompt({ team, market, personas, mrr, fixedCost }: {
  team: Team; market: Market | null | undefined; personas: Obj[]; mrr: number | null; fixedCost: number | null;
}) {
  const rows = mine(team);
  const current = rows.filter((r) => r.m.situacao === "atual");
  const planned = rows.filter((r) => r.m.situacao === "planejado");

  const person = ({ m, id }: (typeof rows)[number]) => {
    const facts = [
      BONDS[m.vinculo] ?? m.vinculo,
      m.horasSemana ? `${m.horasSemana} h/semana` : "",
      m.disponibilidade ? `disponibilidade: ${m.disponibilidade}` : "",
      m.percentualMrr ? `${m.percentualMrr}% do MRR (${money(costOf(m, mrr ?? 0))}/mês hoje)` : `${money(m.custoMensal || 0)}/mês`,
      m.quando ? `entra em ${m.quando}` : "",
      m.lider ? "lidera" : "",
      m.frentes?.length ? `frentes: ${m.frentes.join(", ")}` : "sem frente marcada",
      m.habilidades?.length ? `habilidades: ${m.habilidades.join("; ")}` : "",
    ].filter(Boolean);
    return `- ${id} · ${m.funcao}: ${facts.join("; ")}`;
  };

  const fronts = frontsOf(current, planned)
    .map((f) => `- ${f.key} (${f.label}: ${f.hint.toLowerCase()}): ${STATES[f.state].label}, ${f.people.length} hoje, ${f.hires.length} planejadas`);

  return `Monte a equipe do ${P.name} comigo. Você é um sócio experiente em montar times enxutos de SaaS B2B: direto, franco e sem inflar o time.

=== CONTEXTO ===
Hoje é ${new Date().toLocaleDateString("pt-BR")}. Vendemos para ${P.audience}.
MRR atual: ${mrr == null ? "não informado" : money(mrr)}
Custo fixo por mês: ${fixedCost == null ? "não informado" : money(fixedCost)}
Teto de contratação por mês: ${team.orcamentoContratacaoMensal ? money(team.orcamentoContratacaoMensal) : "não definido"}
${team.observacoes ? `Observações: ${team.observacoes}\n` : ""}
=== MAPEAMENTO ===
${market ? dossier(market, P.name, personas).body : "Ainda não preenchido."}

=== EQUIPE HOJE ===
${current.map(person).join("\n") || "Ninguém cadastrado."}

=== VAGAS JÁ PLANEJADAS ===
${planned.map(person).join("\n") || "Nenhuma."}

=== COBERTURA POR FRENTE ===
${fronts.join("\n")}

=== O QUE QUERO ===
1. Aponte o gargalo do time para atacar o nicho em foco.
2. Proponha o MENOR time que cobre as frentes sem ponto único de falha. Prefira freelancer ou PJ de poucas horas quando bastar.
3. Ordene as contratações, cada uma com o gatilho que a libera (MRR ou número de clientes pagantes), começando pelo que o caixa de hoje aguenta.
4. Respeite o teto, o custo fixo e a disponibilidade informada. Não invente número: o que faltar, diga que é estimativa.
5. Ajuste frentes e habilidades de quem já está no time só quando fizer sentido.

=== RESPOSTA ===
Primeiro explique em poucas linhas. Depois termine com UM bloco \`\`\`json neste formato:
{
  "vagas": [{ "funcao": "", "vinculo": "${Object.keys(BONDS).join("|")}", "frentes": [], "horas_semana": 0, "custo_mensal": 0, "quando": "mar/2027", "habilidades": [] }],
  "pessoas_atuais": [{ "id": "p1", "frentes": [], "habilidades": [] }],
  "observacoes": "ordem e gatilho de cada contratação"
}
- "frentes" só aceita: ${FRONTS.map((f) => f.key).join(", ")}.
- "vagas" são só contratações que ainda não aconteceram; não repita as já planejadas, a não ser para revisar o plano inteiro.
- "custo_mensal" em reais por mês.
- "observacoes" com no máximo 1000 caracteres.
`;
}

const frontsIn = (v: unknown): FrontKey[] => {
  const wanted = cleanList(v).map((f) => f.toLowerCase());
  return FRONTS.filter((f) => wanted.includes(f.key) || wanted.includes(f.label.toLowerCase())).map((f) => f.key);
};
const skillsIn = (v: unknown) => cleanList(v).slice(0, 20);
const roleKey = (v: string) => v.trim().toLowerCase();

function vacancyOf(raw: Obj): Member | null {
  const funcao = str(raw.funcao).slice(0, 120);
  if (!funcao) return null;
  const vinculo = str(raw.vinculo).toLowerCase();
  return {
    nome: "", funcao, area: INFRA_KEY, vinculo: vinculo in BONDS ? vinculo : "pj", situacao: "planejado",
    horasSemana: Math.min(168, cleanMoney(raw.horas_semana)), disponibilidade: "", custoMensal: cleanMoney(raw.custo_mensal),
    lider: false, quando: str(raw.quando).slice(0, 40), habilidades: skillsIn(raw.habilidades), frentes: frontsIn(raw.frentes),
  };
}

/** Documento completo com a resposta aplicada. Nunca remove nem muda o custo de quem já está no time. */
export function importTeam(team: Team, text: string, replace: boolean) {
  const json = extractAiJson(text);
  const vacancies = list(json.vagas).map(vacancyOf).filter((v): v is Member => !!v);
  const updates = new Map(list(json.pessoas_atuais).map((p) => [str(obj(p).id).toLowerCase(), obj(p)]));
  const notes = cleanText(json.observacoes).slice(0, 1000);

  let updated = 0;
  let members = (team.membros ?? []).map((m, i) => {
    const update = updates.get(`p${i + 1}`);
    if (!update || m.situacao !== "atual" || !(m.area in AREAS)) return m;
    const next = { ...m };
    const frentes = frontsIn(update.frentes);
    const habilidades = skillsIn(update.habilidades);
    if (frentes.length && (replace || !m.frentes?.length)) next.frentes = frentes;
    if (habilidades.length && (replace || !m.habilidades?.length)) next.habilidades = habilidades;
    if (JSON.stringify(next) !== JSON.stringify(m)) updated++;
    return next;
  });

  // Substituir só troca as vagas em aberto; a que já tem candidato (nome ou conta) fica.
  if (replace && vacancies.length) {
    members = members.filter((m) => !(m.situacao === "planejado" && m.area in AREAS && !m.nome && !m.userId));
  }
  const known = new Set(members.filter((m) => m.situacao === "planejado" && m.area in AREAS).map((m) => roleKey(m.funcao)));
  const added = vacancies.filter((v) => !known.has(roleKey(v.funcao)) && !!known.add(roleKey(v.funcao)));
  const observacoes = notes && (replace || !team.observacoes) ? notes : team.observacoes;

  if (!added.length && !updated && observacoes === team.observacoes) {
    throw new Error("Nada de novo para importar. Confira o JSON ou escolha “Substituir o plano”.");
  }
  return { team: { ...team, observacoes, membros: [...members, ...added] }, added: added.length, updated };
}
