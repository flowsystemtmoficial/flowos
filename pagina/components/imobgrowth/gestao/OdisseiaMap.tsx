"use client";

// A Odisseia desenhada (odisseia_ano_card.dart): anos → trimestres → estratégia e planejamento (meses e semanas).
// Clicar abre ou fecha um ramo; nos itens sem ramo, edita.
import { useState } from "react";
import { obj, str, texts, type FieldDef, type Obj } from "@/lib/imob-gestao/mapping";
import { YEARS } from "@/lib/imob-gestao/prompts/odisseia";
import { FieldsModal } from "./mapping-parts";

const MONTHS = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"];
const C = { root: "#7C3AED", year: "#F5B942", quarter: "#E11D48", month: "#0EA5E9", week: "#10B981" };
const W = 210, H = 44, GAP_X = 56, GAP_Y = 10;

type Edit = { title: string; fields: FieldDef[]; value: Obj; year: number; action: string; extra: Obj };
type Node = { id: string; title: string; text?: string; color: string; children?: Node[]; edit?: Edit };

export function OdisseiaMap({ years, onSave }: { years: Obj[]; onSave: (ano: number, acao: string, data: Obj) => Promise<boolean> }) {
  const [open, setOpen] = useState<Set<string>>(() => new Set(["root"]));
  const [editing, setEditing] = useState<Edit | null>(null);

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
        const targets = (key: string, label: string): Node => ({
          id: `${id}-${key}`, title: label, text: texts(data[`${key}_q${q}`]).join("; ") || "—", color: C.quarter,
          edit: {
            title: `${label} · ${q}º tri de ${year}`, year, action: "salvarEstrategiaTrimestre", extra: { trimestre: q },
            fields: (["objetivos", "metas", "projetos"] as const).map((k) => [k, `${{ objetivos: "Objetivos", metas: "Metas", projetos: "Projetos Alvo" }[k]} (até 6, um por linha)`, "lines"]),
            value: Object.fromEntries(["objetivos", "metas", "projetos"].map((k) => [k, texts(data[`${k}_q${q}`])])),
          },
        });
        const months = [0, 1, 2].map((offset): Node => {
          const m = (q - 1) * 3 + offset + 1;
          // Quatro semanas por mês (a quarta é a revisão mensal); o terceiro mês tem a 13ª, de realinhamento.
          const weeks = Array.from({ length: offset === 2 ? 5 : 4 }, (_, w) => (q - 1) * 13 + offset * 4 + w + 1);
          return {
            id: `${year}-m${m}`, title: MONTHS[m - 1], text: str(data[`mes_${m}_tema`]) || "—", color: C.month,
            children: [
              {
                id: `${year}-m${m}-plan`, title: "Tema, marco e revisão", text: str(data[`mes_${m}_marco`]) || "—", color: C.month,
                edit: {
                  title: `${MONTHS[m - 1]} de ${year}`, year, action: "salvarMesOdisseia", extra: { mes: m },
                  fields: [["tema", "Tema"], ["marco", "Marco", "long"], ["revisao", "Revisão", "long"]],
                  value: { tema: data[`mes_${m}_tema`], marco: data[`mes_${m}_marco`], revisao: data[`mes_${m}_revisao`] },
                },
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
          id, title: `${q}º trimestre`, text: str(data[String(q)]) || "—", color: C.quarter,
          children: [
            {
              id: `${id}-theme`, title: "Tema do trimestre", text: str(data[`papel_${q}`]) || "—", color: C.quarter,
              edit: {
                title: `${q}º trimestre de ${year}`, year, action: "salvarTemaTrimestre", extra: { trimestre: q },
                fields: [["tema", "Tema (obrigatório)"], ["papelEstrategico", "Papel estratégico", "long"], ["focoDominante", "Foco dominante", "long"]],
                value: { tema: data[String(q)], papelEstrategico: data[`papel_${q}`], focoDominante: data[`foco_${q}`] },
              },
            },
            { id: `${id}-est`, title: "Estratégia 🎯", color: C.quarter, children: [targets("objetivos", "Objetivos"), targets("metas", "Metas"), targets("projetos", "Projetos Alvo")] },
            { id: `${id}-plan`, title: "Planejamento 📝", color: C.month, children: months },
          ],
        };
      });
      return {
        id: String(year), title: String(year), text: palavra || "—", color: C.year,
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

  const click = (node: Node) => {
    if (node.edit) return setEditing(node.edit);
    const next = new Set(open);
    if (next.has(node.id)) next.delete(node.id);
    else next.add(node.id);
    setOpen(next);
  };

  return (
    <div className="max-h-[70vh] overflow-auto rounded-lg border border-border bg-card">
      <div className="relative" style={{ width, height }}>
        <svg className="absolute inset-0" width={width} height={height} aria-hidden>
          {edges.map((e) => <path key={e.key} d={e.d} fill="none" stroke={e.color} strokeWidth={1.5} />)}
        </svg>
        {placed.map(({ node, x, y: top }) => (
          <button key={node.id} type="button" title={node.text ? `${node.title}: ${node.text}` : node.title} onClick={() => click(node)}
            className="absolute flex cursor-pointer items-center gap-2 rounded-lg border bg-background px-2 text-left text-xs hover:bg-muted"
            style={{ left: x, top, width: W, height: H, borderColor: node.color }}>
            <span className="min-w-0 flex-1">
              <span className="block truncate font-bold">{node.title}</span>
              {node.text && <span className="block truncate text-muted-foreground">{node.text}</span>}
            </span>
            <span aria-hidden style={{ color: node.color }}>{node.edit ? "✎" : open.has(node.id) ? "−" : "+"}</span>
          </button>
        ))}
      </div>
      {editing && (
        <FieldsModal title={editing.title} fields={editing.fields} value={editing.value} onClose={() => setEditing(null)}
          onSave={(v) => onSave(editing.year, editing.action, { ...editing.extra, ...v })} />
      )}
    </div>
  );
}
