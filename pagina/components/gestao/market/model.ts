// Sala de Guerra do Mercado: campos editáveis, pedidos de edição e leituras estratégicas do mapa.
import { cleanMoney } from "@/lib/gestao/ai";
import { QUESTIONS, THESES, list, obj, str, texts, type FieldDef, type Obj } from "@/lib/gestao/mapping";

export const SUMMARY: FieldDef[] = [["tese_uma_linha", "Tese em uma linha"], ["resumo", "Panorama", "long"], ["tendencias", "Tendências", "lines"], ["regulacao", "Regulação", "lines"]];
export const SIZE: FieldDef[] = [["valor", "Valor"], ["conta", "Como chegou no número", "long"]];
export const STAT: FieldDef[] = [["rotulo", "Indicador"], ["valor", "Valor"], ["fonte", "Fonte"], ["ano", "Ano"]];
export const SEGMENT: FieldDef[] = [["nome", "Segmento"], ["quantidade", "Quantidade"], ["ticket", "Ticket"], ["dor_principal", "Dor principal", "long"], ["canal", "Canal"]];
export const PLAYER: FieldDef[] = [["nome", "Nome"], ["tipo", "Tipo"], ["preco", "Preço"], ["forca", "Força", "long"], ["fraqueza", "Fraqueza", "long"], ["brecha", "Brecha", "long"]];
export const SOURCE: FieldDef[] = [["titulo", "Título"], ["url", "Link"], ["ano", "Ano"]];
export const STAGE: FieldDef[] = [
  ["hoje", "Como funciona hoje", "long"], ["perda", "Onde perde dinheiro ou tempo", "long"], ["pontos_de_contato", "Pontos de contato", "lines"],
  ["ia_entra", "Onde a IA entra", "lines"], ["kpi", "Métrica impactada"], ["intensidade_ia", "Intensidade da IA", { baixa: "Baixa", media: "Média", alta: "Alta" }],
];
export const THESIS: FieldDef[] = THESES.map(([k, l]) => [k, l, "long"]);
export const QUESTION: FieldDef[] = QUESTIONS.map(([k, l]) => [k, l, "long"]);

/** Uma edição aberta no modal. `save` e `remove` recebem o mapa atual e devolvem só o que mudou. */
export type Edit = {
  title: string; fields: FieldDef[]; value: Obj;
  save: (map: Obj, value: Obj) => Obj;
  remove?: (map: Obj) => Obj;
};
export type OnEdit = (edit: Edit) => void;

/** Item de uma lista do mapa; índice fora da lista cria um novo. */
export function editItem(map: Obj, key: string, title: string, fields: FieldDef[], index = list(map[key]).length): Edit {
  const current = list(map[key])[index];
  return {
    title, fields, value: current ?? {},
    save: (m, v) => {
      const rows = list(m[key]);
      return { [key]: index < rows.length ? rows.map((r, i) => (i === index ? v : r)) : [...rows, v] };
    },
    remove: current ? (m) => ({ [key]: list(m[key]).filter((_, i) => i !== index) }) : undefined,
  };
}

export const editGroup = (map: Obj, key: "teses" | "perguntas", title: string, fields: FieldDef[]): Edit =>
  ({ title, fields, value: obj(map[key]), save: (_, v) => ({ [key]: v }) });

export const editSummary = (map: Obj): Edit => ({
  title: "Resumo", fields: SUMMARY, value: Object.fromEntries(SUMMARY.map(([k]) => [k, map[k]])), save: (_, v) => v,
});

export const editSize = (map: Obj, level: string): Edit => ({
  title: level.toUpperCase(), fields: SIZE, value: obj(obj(map.tamanho)[level]),
  save: (m, v) => ({ tamanho: { ...obj(m.tamanho), [level]: v } }),
});

export const editStage = (map: Obj, index: number, title: string): Edit => ({
  title, fields: STAGE, value: list(map.jornada)[index] ?? {},
  save: (m, v) => ({ jornada: list(m.jornada).map((s, i) => (i === index ? v : s)) }),
});

export const LEVELS = [
  { key: "tam", name: "TAM", label: "Mercado total", color: "#38BDF8" },
  { key: "sam", name: "SAM", label: "Mercado que atendemos", color: "#A78BFA" },
  { key: "som", name: "SOM", label: "Alvo de captura", color: "#34D399" },
] as const;

/** "R$ 4,4 bilhões/ano" em número; 0 quando o texto não é um valor único (ex.: faixa). */
export function amount(v: unknown) {
  const m = /^[^\d]*?R\$\s*([\d.,]+)\s*(mil(?!h)\b|milh\S*|mi\b|bilh\S*|bi\b|trilh\S*)?(.*)$/i.exec(str(v));
  if (!m || /^\s*(a|até|-|–|e)\s*(R\$)?\s*\d/i.test(m[3])) return 0;
  const unit = (m[2] ?? "").toLowerCase();
  const scale = unit.startsWith("tri") ? 1e12 : unit.startsWith("b") ? 1e9 : unit === "mil" ? 1e3 : unit ? 1e6 : 1;
  return cleanMoney(m[1]) * scale;
}

/** Quanto `part` representa de `whole`, ou vazio se os dois não derem para comparar. */
export function share(part: unknown, whole: unknown) {
  const p = amount(part), w = amount(whole);
  if (!p || !w || p > w) return "";
  const pct = (p / w) * 100;
  return `${pct.toLocaleString("pt-BR", { maximumFractionDigits: pct < 10 ? 1 : 0 })}%`;
}

/** Etapa onde atacar: a primeira de intensidade alta; sem alta, a primeira média. */
export function hottest(journey: Obj[]) {
  const alta = journey.findIndex((s) => str(s.intensidade_ia) === "alta");
  return alta >= 0 ? alta : journey.findIndex((s) => str(s.intensidade_ia) === "media");
}

/** Quando foi atualizado e se já passou de 6 meses. */
export function freshness(v: unknown) {
  const br = /^(\d{2})\/(\d{2})\/(\d{4})$/.exec(str(v));
  if (!br) return null;
  const due = new Date(+br[3], +br[2] - 1 + 6, +br[1]);
  return { date: str(v), stale: due.getTime() <= new Date().setHours(23, 59, 59) };
}

/** Os blocos do mapa, se estão preenchidos e como preencher. */
export function intel(map: Obj): { label: string; done: boolean; edit: Edit }[] {
  const sizes = obj(map.tamanho);
  const journey = list(map.jornada);
  const filled = (o: unknown) => Object.values(obj(o)).some((v) => !!str(v));
  const missing = LEVELS.find((l) => !str(obj(sizes[l.key]).valor));
  return [
    { label: "Tese", done: !!str(map.tese_uma_linha), edit: editSummary(map) },
    { label: "Tamanho", done: !missing, edit: editSize(map, missing?.key ?? "tam") },
    { label: "Números", done: !!list(map.contexto_setor).length, edit: editItem(map, "contexto_setor", "Números do terreno", STAT) },
    { label: "Panorama", done: !!(str(map.resumo) || texts(map.tendencias).length), edit: editSummary(map) },
    { label: "Territórios", done: !!list(map.segmentos).length, edit: editItem(map, "segmentos", "Segmentos", SEGMENT) },
    { label: "Jornada", done: journey.some((s) => str(s.hoje) || str(s.perda)), edit: editStage(map, 0, "1. Atrai") },
    { label: "Concorrência", done: !!list(map.players).length, edit: editItem(map, "players", "Quem já atende", PLAYER) },
    { label: "Teses", done: filled(map.teses), edit: editGroup(map, "teses", "Teses", THESIS) },
    { label: "Perguntas", done: filled(map.perguntas), edit: editGroup(map, "perguntas", "Perguntas-chave", QUESTION) },
    { label: "Fontes", done: !!list(map.fontes).length, edit: editItem(map, "fontes", "Fontes", SOURCE) },
  ];
}
