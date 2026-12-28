// Arena de Nichos: campos editáveis e leituras estratégicas (eixos, inteligência mapeada e veredito).
import { toNumber } from "@/lib/gestao/business";
import { CRITERIA, THESES, list, obj, str, texts, totalScore, type FieldDef, type NicheObj, type Obj } from "@/lib/gestao/mapping";

// ── Campos ─────────────────────────────────────────────────────────────────

const RANGES: [string, string][] = [
  ["num_empresas", "Número de negócios"], ["crescimento", "Crescimento anual (%)"], ["capacidade", "Atendimentos por mês"],
  ["receita", "Faturamento anual (R$)"], ["ltv", "LTV (R$)"],
];
export const BASICS: FieldDef[] = [["name", "Nome"], ["description", "Problema central", "long"], ["why_market", "Por que este mercado", "long"], ["why_now", "Por que agora", "long"]];
export const SIZE: FieldDef[] = [
  ["cidade_foco", "Cidade em foco"],
  ...RANGES.flatMap(([k, l]): FieldDef[] => [[`${k}_min`, `${l}: de`], [`${k}_max`, `${l}: até`]]),
  ["ticket_medio_aov", "Ticket médio"], ["facilidade_encontrar", "Facilidade de encontrar"], ["facilidade_reunioes", "Facilidade de marcar reunião"],
  ["potencial_economico", "Potencial econômico"],
];
export const TICKETS: FieldDef[] = [["label", "Item"], ["type", "Tipo (Único, Mensal ou Anual)"], ["min", "Valor de"], ["max", "Valor até"]];
export const COMPETITION: FieldDef[] = [
  ["concorrencia_nivel", "Nível", { fraca: "Fraca", media: "Média", forte: "Forte" }],
  ["concorrencia_quem", "Quem já resolve", "long"], ["brecha", "Brecha", "long"],
];
export const EVIDENCE: FieldDef[] = [["afirmacao", "O que prova"], ["valor", "Valor"], ["fonte", "Fonte"], ["ano", "Ano"], ["url", "Link"]];
export const MONEY_GAP: FieldDef[] = [
  ["onde_dinheiro_perdido", "Onde o dinheiro está sendo perdido", "long"], ["como_geram_clientes_hoje", "Como geram clientes hoje", "long"],
  ["onde_perda_oportunidade", "Onde há perda de oportunidade", "long"], ["o_que_depende_manual", "O que depende de trabalho manual", "long"],
  ["onde_leads_receita_escapam", "Onde leads e receita escapam", "long"], ["problema_aparece_repetidamente", "Problema que se repete", "long"],
  ["problema_mais_caro", "Problema mais caro", "long"],
];
export const STAKEHOLDERS: FieldDef[] = [["role", "Quem"], ["perception", "Como percebe o problema", "long"]];
export const LOSSES: FieldDef[] = [["title", "Perda"], ["business_effect", "Efeito no negócio", "long"], ["ai_investigation", "Onde investigar IA", "long"], ["focus", "Foco"]];
export const GAP: FieldDef[] = ([
  ["problem_attack", "Problema que atacamos"], ["problem_moment", "Momento do problema"], ["problem_loss", "O que se perde"],
  ["problem_market_today", "Como o mercado resolve hoje"], ["problem_insufficient", "Por que não basta"], ["old_method", "Método antigo"],
  ["old_inefficiency", "Ineficiência"], ["old_financial_impact", "Impacto financeiro"], ["chain_first", "Cadeia 1"], ["chain_second", "Cadeia 2"],
  ["chain_third", "Cadeia 3"], ["proof_data", "Prova: dado"], ["proof_case", "Prova: caso"], ["proof_evidence", "Prova: evidência"],
] as [string, string][]).map(([k, l]) => [k, l, "long"]);
export const SOLUTION: FieldDef[] = [
  ["what_to_sell", "O que vender", "long"], ["start_with_cut", "Começar por qual recorte", "long"], ["track_result", "Resultado que acompanhar", "long"],
  ["first_conversation_questions", "Perguntas da primeira conversa", "lines"],
];
export const PROFILE: FieldDef[] = [
  ["quem", "Quem é", "long"], ["decisor", "Quem decide"], ["porte", "Porte"], ["rotina", "Rotina", "long"],
  ["ferramentas", "Ferramentas que já usa", "lines"], ["como_falam", "Como ele fala", "lines"],
];
export const PAIN: FieldDef[] = [["titulo", "Dor"], ["onde", "Onde aparece"], ["custo", "Quanto custa"], ["frequencia", "Frequência", { alta: "Alta", media: "Média", baixa: "Baixa" }], ["evidencia", "Evidência", "long"]];
export const PLAYER: FieldDef[] = [["nome", "Nome"], ["tipo", "Tipo"], ["preco", "Preço"], ["forca", "Força", "long"], ["fraqueza", "Fraqueza", "long"], ["brecha", "Brecha", "long"]];
export const APPROACH: FieldDef[] = [["gancho", "Gancho", "long"], ["primeira_mensagem", "Primeira mensagem", "long"], ["canais", "Canais", "lines"]];
export const OBJECTION: FieldDef[] = [["objecao", "Objeção"], ["resposta", "Resposta", "long"]];
export const SPEND: FieldDef[] = [["item", "Item"], ["valor", "Valor"], ["fonte", "Fonte"]];
export const SOURCE: FieldDef[] = [["titulo", "Título"], ["url", "Link"], ["ano", "Ano"]];
export const MAP_SUMMARY: FieldDef[] = [["tese_uma_linha", "Tese em uma linha"], ["resumo", "Panorama", "long"], ["tendencias", "Tendências", "lines"]];
export const NICHE_THESES: FieldDef[] = THESES.map(([k, l]) => [k, l, "long"]);

// ── Notas ──────────────────────────────────────────────────────────────────

export const rating = (n: Obj, key: string) => Math.min(5, Math.max(0, toNumber(obj(n.score)[key])));
export const ratedCount = (n: Obj) => CRITERIA.filter(([k]) => rating(n, k) > 0).length;

export const AXES = [
  { key: "dinheiro", label: "Dinheiro", color: "#34D399", criteria: ["capacidade_financeira", "potencial_recorrencia", "mercado_grande", "mercado_crescendo"] },
  { key: "dor", label: "Dor", color: "#F87171", criteria: ["dor_frequente", "dor_relevante", "ia_fecha_gap", "valor_mensuravel"] },
  { key: "acesso", label: "Acesso", color: "#38BDF8", criteria: ["facil_encontrar", "facil_reunioes"] },
] as const;
export type AxisKey = (typeof AXES)[number]["key"];

/** Média das notas já dadas no eixo (1 a 5); null quando nenhuma foi avaliada. */
export function axis(n: Obj, key: AxisKey) {
  const values = AXES.find((a) => a.key === key)!.criteria.map((k) => rating(n, k)).filter(Boolean);
  return values.length ? values.reduce((a, b) => a + b, 0) / values.length : null;
}

/** Cor pela facilidade de chegar no cliente. */
export function accessTone(v: number | null) {
  if (v === null) return { color: "#94A3B8", label: "acesso sem nota" };
  if (v >= 4) return { color: "#34D399", label: "acesso fácil" };
  if (v >= 2.5) return { color: "#F59E0B", label: "acesso médio" };
  return { color: "#EF4444", label: "acesso difícil" };
}

/** Critérios mais forte e mais fraco entre os avaliados. */
export function extremes(n: Obj) {
  const rated = CRITERIA.map(([k, label]) => ({ label, value: rating(n, k) })).filter((c) => c.value).sort((a, b) => b.value - a.value);
  return rated.length > 1 ? { best: rated[0], worst: rated[rated.length - 1] } : null;
}

// ── Inteligência mapeada ───────────────────────────────────────────────────

const filled = (v: unknown) => Object.values(obj(v)).some((e) => (Array.isArray(e) ? e.length > 0 : !!str(e)));

/** O que já se sabe do nicho; `act` é a âncora no dossiê onde se preenche. */
export function intel(n: NicheObj, map: Obj) {
  const market = obj(n.market_data);
  return [
    { label: "Problema", act: "raio-x", done: !!str(n.description) },
    { label: "Score", act: "raio-x", done: ratedCount(n) === CRITERIA.length },
    { label: "Perfil", act: "cliente", done: filled(map.perfil) },
    { label: "Dores", act: "cliente", done: !!list(map.dores).length },
    { label: "Tamanho", act: "dinheiro", done: SIZE.some(([k]) => !!str(market[k])) },
    { label: "Preço", act: "dinheiro", done: !!list(market.tickets).length },
    { label: "Jornada", act: "jornada", done: list(map.jornada).some((s) => str(s.hoje) || str(s.perda)) },
    { label: "Concorrência", act: "ataque", done: !!list(map.players).length },
    { label: "Abordagem", act: "ataque", done: !!str(obj(map.abordagem).gancho) || !!texts(obj(map.abordagem).canais).length },
    { label: "Teses", act: "teses", done: filled(map.teses) },
  ];
}

// ── Veredito ───────────────────────────────────────────────────────────────

/** Notas mínimas para um nicho entrar na disputa. */
export const MIN_RATED = 6;

export function verdict(niches: NicheObj[]) {
  const live = niches.filter((n) => n.status !== "arquivado");
  const focus = live.find((n) => n.status === "foco");
  const best = live.filter((n) => ratedCount(n) >= MIN_RATED)
    .sort((a, b) => totalScore(b) - totalScore(a) || Number(b.status === "foco") - Number(a.status === "foco"))[0];
  const blind = live.filter((n) => ratedCount(n) < MIN_RATED);
  return { focus, best, blind };
}
