"use client";

// A Odisseia desenhada (odisseia_ano_card.dart): anos → trimestres → estratégia e planejamento (meses e semanas).
// Um clique abre ou fecha um ramo; dois cliques editam o nó.
import { useRef, useState, type MouseEvent } from "react";
import { obj, str, texts, type FieldDef, type Obj } from "@/lib/imob-gestao/mapping";
import { YEARS } from "@/lib/imob-gestao/prompts/odisseia";
import { FieldsModal } from "./mapping-parts";

const MONTHS = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"];
const C = { root: "#7C3AED", year: "#F5B942", quarter: "#E11D48", month: "#0EA5E9", week: "#10B981" };
const W = 210, H = 44, GAP_X = 56, GAP_Y = 10;

/** `toData` converte o que o formulário devolve quando ele não tem o formato que a gravação espera. */
type Edit = { title: string; fields: FieldDef[]; value: Obj; year: number; action: string; extra: Obj; toData?: (v: Obj) => Obj };
type Node = { id: string; title: string; text?: string; color: string; children?: Node[]; edit?: Edit };

export function OdisseiaMap({ years, onSave }: { years: Obj[]; onSave: (ano: number, acao: string, data: Obj) => Promise<boolean> }) {
  const [open, setOpen] = useState<Set<string>>(() => new Set(["root"]));
  const [editing, setEditing] = useState<Edit | null>(null);
  const pendingToggle = useRef<number | undefined>(undefined);

  const tree: Node = {
    id: "root", title: "Odisseia", text: `${YEARS[0]}–${YEARS[4]}`, color: C.root,
    children: YEARS.map((year, i) => {
      const data = obj(years[i]?.temasTrimestres);
      const palavra = str(years[i]?.palavra);
      const yearEdit: Edit = {
        title: `Tema de ${year}`, year, action: "salvarAnoRegistro", extra: {},
        fields: [["palavra", "Tema do ano"], ["direcionamentoCentral", "Direcionamento central", "long"]],
        value: { palavra, direcionamentoCentral: data.dir_ano },
      };
      const quarters = [1, 2, 3, 4].map((q): Node => {
        const id = `${year}-q${q}`;
        const strategyEdit = (title: string): Edit => ({
          title: `${title} · ${q}º tri de ${year}`, year, action: "salvarEstrategiaTrimestre", extra: { trimestre: q },
          fields: (["objetivos", "metas", "projetos"] as const).map((k) => [k, `${{ objetivos: "Objetivos", metas: "Metas", projetos: "Projetos Alvo" }[k]} (até 6, um por linha)`, "lines"]),
          value: Object.fromEntries(["objetivos", "metas", "projetos"].map((k) => [k, texts(data[`${k}_q${q}`])])),
        });
        // Cada item da lista é um nó; editar um grava as três listas, e apagar o texto remove o item.
        const targets = (key: string, label: string, single: string): Node => {
          const items = texts(data[`${key}_q${q}`]);
          const all = strategyEdit(label);
          return {
            id: `${id}-${key}`, title: label, text: items.length ? `${items.length} ${items.length === 1 ? "item" : "itens"}` : "—", color: C.quarter, edit: all,
            children: items.length ? items.map((item, i): Node => ({
              id: `${id}-${key}-${i}`, title: `${single} ${i + 1}`, text: item, color: C.quarter,
              edit: {
                ...all, title: `${single} ${i + 1} · ${q}º tri de ${year}`, fields: [["item", single, "long"]], value: { item },
                toData: (v) => ({ ...all.value, [key]: items.map((old, j) => (j === i ? str(v.item).trim() : old)).filter(Boolean) }),
              },
            })) : undefined,
          };
        };
        const themeEdit: Edit = {
          title: `${q}º trimestre de ${year}`, year, action: "salvarTemaTrimestre", extra: { trimestre: q },
          fields: [["tema", "Tema (obrigatório)"], ["papelEstrategico", "Papel estratégico", "long"], ["focoDominante", "Foco dominante", "long"]],
          value: { tema: data[String(q)], papelEstrategico: data[`papel_${q}`], focoDominante: data[`foco_${q}`] },
        };
        const months = [0, 1, 2].map((offset): Node => {
          const m = (q - 1) * 3 + offset + 1;
          // Quatro semanas por mês (a quarta é a revisão mensal); o terceiro mês tem a 13ª, de realinhamento.
          const weeks = Array.from({ length: offset === 2 ? 5 : 4 }, (_, w) => (q - 1) * 13 + offset * 4 + w + 1);
          const monthEdit: Edit = {
            title: `${MONTHS[m - 1]} de ${year}`, year, action: "salvarMesOdisseia", extra: { mes: m },
            fields: [["tema", "Tema"], ["marco", "Marco", "long"], ["revisao", "Revisão", "long"]],
            value: { tema: data[`mes_${m}_tema`], marco: data[`mes_${m}_marco`], revisao: data[`mes_${m}_revisao`] },
          };
          return {
            id: `${year}-m${m}`, title: MONTHS[m - 1], text: str(data[`mes_${m}_tema`]) || "—", color: C.month, edit: monthEdit,
            children: [
              {
                id: `${year}-m${m}-plan`, title: "Tema, marco e revisão", text: str(data[`mes_${m}_marco`]) || "—", color: C.month,
                edit: monthEdit,
              },
              ...weeks.map((s, w): Node => ({
                id: `${year}-s${s}`, title: `Semana ${s}${w === 3 ? " · Revisão mensal" : w === 4 ? " · Realinhamento" : ""}`,
                text: str(data[`sem_${s}_alvo`]) || "—", color: C.week,
                edit: {
                  title: `Semana ${s} de ${year}`, year, action: "salvarSemanaOdisseia", extra: { semana: s },
                  fields: [["alvo", "Alvo da semana"]], value: { alvo: data[`sem_${s}_alvo`] },
                },
              })),
            ],
          };
        });
        return {
          id, title: `${q}º trimestre`, text: str(data[String(q)]) || "—", color: C.quarter, edit: themeEdit,
          children: [
            {
              id: `${id}-theme`, title: "Tema do trimestre", text: str(data[`papel_${q}`]) || "—", color: C.quarter,
              edit: themeEdit,
            },
            { id: `${id}-est`, title: "Estratégia 🎯", color: C.quarter, edit: strategyEdit("Estratégia"), children: [targets("objetivos", "Objetivos", "Objetivo"), targets("metas", "Metas", "Meta"), targets("projetos", "Projetos Alvo", "Projeto alvo")] },
            { id: `${id}-plan`, title: "Planejamento 📝", color: C.month, children: months },
          ],
        };
      });
      return {
        id: String(year), title: String(year), text: palavra || "—", color: C.year, edit: yearEdit,
        children: [{ id: `${year}-theme`, title: "Tema e direção", text: str(data.dir_ano) || "—", color: C.year, edit: yearEdit }, ...quarters],
      };
    }),
  };

  // Posições: folhas empilhadas e o pai no meio dos filhos abertos.
  const placed: { node: Node; x: number; y: number }[] = [];
  const edges: { d: string; color: string; key: string }[] = [];
  let y = 8, depthMax = 0;
  const place = (node: Node, depth: number): number => {
    depthMax = Math.max(depthMax, depth);
    const x = 8 + depth * (W + GAP_X);
    const children = open.has(node.id) ? node.children ?? [] : [];
    let top: number;
    if (!children.length) {
      top = y;
      y += H + GAP_Y;
    } else {
      const tops = children.map((c) => place(c, depth + 1));
      top = (tops[0] + tops[tops.length - 1]) / 2;
      children.forEach((c, i) => {
        const x1 = x + W, x2 = x + W + GAP_X, y1 = top + H / 2, y2 = tops[i] + H / 2;
        edges.push({ key: c.id, color: c.color, d: `M${x1} ${y1} C${x1 + GAP_X / 2} ${y1} ${x2 - GAP_X / 2} ${y2} ${x2} ${y2}` });
      });
    }
    placed.push({ node, x, y: top });
    return top;
  };
  place(tree, 0);
  const width = 16 + (depthMax + 1) * W + depthMax * GAP_X;
  const height = y + 8;

  const toggle = (id: string) => setOpen((current) => {
    const next = new Set(current);
    if (next.has(id)) next.delete(id);
    else next.add(id);
    return next;
  });
  // `detail` é a contagem de cliques do mouse; no teclado é 0.
  const click = (node: Node, e: MouseEvent) => {
    if (e.detail > 1) return;
    if (!node.children) {
      if (e.detail === 0 && node.edit) setEditing(node.edit);
      return;
    }
    // Quem também edita espera o segundo clique: abrir já moveria o nó de lugar.
    if (e.detail === 0 || !node.edit) toggle(node.id);
    else pendingToggle.current = window.setTimeout(() => toggle(node.id), 250);
  };
  const doubleClick = (node: Node) => {
    window.clearTimeout(pendingToggle.current);
    if (node.edit) setEditing(node.edit);
  };

  return (
    <div className="flex min-h-0 flex-1 overflow-auto">
      <div className="relative m-auto shrink-0" style={{ width, height }}>
        <svg className="absolute inset-0" width={width} height={height} aria-hidden>
          {edges.map((e) => <path key={e.key} d={e.d} fill="none" stroke={e.color} strokeWidth={1.5} />)}
        </svg>
        {placed.map(({ node, x, y: top }) => (
          <button key={node.id} type="button" title={`${node.text ? `${node.title}: ${node.text}` : node.title}${node.edit ? " (dois cliques para editar)" : ""}`}
            onClick={(e) => click(node, e)} onDoubleClick={() => doubleClick(node)}
            className="absolute flex touch-manipulation select-none cursor-pointer items-center gap-2 rounded-lg border bg-background px-2 text-left text-xs hover:bg-muted"
            style={{ left: x, top, width: W, height: H, borderColor: node.color }}>
            <span className="min-w-0 flex-1">
              <span className="block truncate font-bold">{node.title}</span>
              {node.text && <span className="block truncate text-muted-foreground">{node.text}</span>}
            </span>
            {node.children && <span aria-hidden style={{ color: node.color }}>{open.has(node.id) ? "−" : "+"}</span>}
          </button>
        ))}
      </div>
      {editing && (
        <FieldsModal title={editing.title} fields={editing.fields} value={editing.value} onClose={() => setEditing(null)}
          onSave={(v) => onSave(editing.year, editing.action, { ...editing.extra, ...(editing.toData ? editing.toData(v) : v) })} />
      )}
    </div>
  );
}
