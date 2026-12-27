"use client";

// Mapa mental da infra: arrastar, renomear, criar e excluir tópicos. O servidor guarda as versões anteriores.
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { useInfra } from "@/lib/gestao/infra";
import { list, obj, str, texts, type Obj } from "@/lib/gestao/mapping";
import { MIND_SOURCE, NODE_W as W, buildMindMap, nodeHeight } from "@/lib/gestao/mindmap";
import { Btn, Page, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { useSave } from "./mapping-parts";
import { P } from "@/lib/gestao/product";

const PAD = 60;

export function MindMapScreen() {
  const q = useQuery({ queryKey: ["imobMindMaps"], queryFn: () => query<Obj[]>("aln_mind_maps:list", {}) });
  const map = q.data?.find((m) => obj(m.data).source === MIND_SOURCE);
  const { infra, connections } = useInfra();
  const { busy, save } = useSave();
  const [generation, setGeneration] = useState(0);

  const create = () => save(() => mutate("aln_mind_maps:create", {
    title: `Mapa estratégico · ${P.name}`,
    description: `Infraestrutura ${P.name}: camadas, inventário e módulos.`,
    data: buildMindMap(infra!, connections),
  }), "Mapa gerado.");

  const regenerate = async () => {
    if (!window.confirm("Atualizar o mapa a partir da infraestrutura? As edições feitas nele serão substituídas (a versão atual fica no histórico). O ramo Produtos é mantido.")) return;
    const ok = await save(async () => {
      const id = str(map!._id) || str(map!.id);
      const current = await query<Obj>("aln_mind_maps:get", { mapId: id });
      await mutate("aln_mind_maps:update", { mapId: id, data: buildMindMap(infra!, connections, obj(current.data)), expectedRevision: current.revision });
    }, "Mapa atualizado.");
    if (!ok) return;
    await q.refetch();
    setGeneration((g) => g + 1);
  };
  return (
    <Page title="Mapa mental" subtitle={`Mapa estratégico do ${P.name}`}
      actions={map && infra ? <Btn variant="ghost" loading={busy} onClick={() => void regenerate()}>Atualizar da infraestrutura</Btn> : undefined}>
      <QueryState q={q} />
      {q.data && !map && <Btn loading={busy} disabled={!infra} onClick={() => void create()}>Gerar o mapa a partir da infraestrutura</Btn>}
      {map && <Editor key={`${str(map._id) || str(map.id)}-${generation}`} map={map} reload={async () => { await q.refetch(); setGeneration((g) => g + 1); }} />}
    </Page>
  );
}

function Editor({ map, reload }: { map: Obj; reload: () => void }) {
  const [doc, setDoc] = useState<Obj>(() => obj(map.data));
  const [revision, setRevision] = useState(map.revision);
  const [dirty, setDirty] = useState(false);
  const [selected, setSelected] = useState("");
  const [drag, setDrag] = useState<{ id: string; x: number; y: number } | null>(null);
  const { busy, save } = useSave();
  const nodes = list(doc.nodes);
  const edges = list(doc.edges);
  const byId = new Map(nodes.map((n) => [str(n.id), n]));
  const current = byId.get(selected);
  const num = (v: unknown) => Number(v) || 0;
  const minX = Math.min(0, ...nodes.map((n) => num(n.x))), minY = Math.min(0, ...nodes.map((n) => num(n.y)));
  const width = Math.max(0, ...nodes.map((n) => num(n.x) - minX)) + W + PAD * 2;
  const height = Math.max(0, ...nodes.map((n) => num(n.y) - minY + nodeHeight(n))) + PAD * 2;
  const left = (n: Obj) => num(n.x) - minX + PAD, top = (n: Obj) => num(n.y) - minY + PAD;
  const childrenOf = (id: string) => edges.filter((e) => str(e.from) === id).map((e) => str(e.to));
  // Escondidos: tudo abaixo de um tópico recolhido.
  const hidden = new Set<string>();
  const queue = nodes.filter((n) => n.collapsed).map((n) => str(n.id));
  for (let i = 0; i < queue.length; i++) {
    for (const child of childrenOf(queue[i])) {
      if (hidden.has(child)) continue;
      hidden.add(child);
      queue.push(child);
    }
  }
  const visible = nodes.filter((n) => !hidden.has(str(n.id)));

  const change = (patch: Obj) => {
    setDoc({ ...doc, ...patch });
    setDirty(true);
  };
  const patchNode = (id: string, patch: Obj) => change({ nodes: nodes.map((n) => (str(n.id) === id ? { ...n, ...patch } : n)) });

  const addChild = () => {
    if (!current) return;
    const id = `node_${Date.now()}`;
    const siblings = edges.filter((e) => str(e.from) === selected).length;
    change({
      nodes: [...nodes.map((n) => (str(n.id) === selected ? { ...n, collapsed: false } : n)), { id, text: "Novo tópico", x: num(current.x) + W + 70, y: num(current.y) + siblings * 70 }],
      edges: [...edges, { from: selected, to: id }],
    });
    setSelected(id);
  };
  const remove = () => {
    const gone = new Set([selected]);
    for (let grew = true; grew;) {
      grew = false;
      for (const e of edges) if (gone.has(str(e.from)) && !gone.has(str(e.to))) { gone.add(str(e.to)); grew = true; }
    }
    if (!window.confirm(`Excluir este tópico e ${gone.size - 1} abaixo dele?`)) return;
    change({ nodes: nodes.filter((n) => !gone.has(str(n.id))), edges: edges.filter((e) => !gone.has(str(e.from)) && !gone.has(str(e.to))) });
    setSelected("");
  };
  const persist = () => save(async () => {
    const saved = await mutate<Obj>("aln_mind_maps:update", { mapId: str(map._id) || str(map.id), data: doc, expectedRevision: revision });
    setRevision(saved?.revision);
    setDirty(false);
  });

  return (
    <>
      <div className="flex flex-wrap items-center gap-2">
        <Btn loading={busy} disabled={!dirty} onClick={() => void persist()}>Salvar</Btn>
        <Btn variant="ghost" onClick={() => { if (!dirty || window.confirm("Descartar as alterações?")) reload(); }}>Recarregar</Btn>
        {current && (
          <>
            <input className={`${inputClass} max-w-xs`} aria-label="Texto do tópico" value={String(current.text ?? "")} onChange={(e) => patchNode(selected, { text: e.target.value })} />
            <Btn variant="ghost" onClick={addChild}>Novo filho</Btn>
            {!!childrenOf(selected).length && (
              <Btn variant="ghost" onClick={() => patchNode(selected, { collapsed: !current.collapsed })}>{current.collapsed ? "Expandir" : "Recolher"}</Btn>
            )}
            {!current.isRoot && !current.fixed && <Btn variant="danger" onClick={remove}>Excluir</Btn>}
          </>
        )}
        {dirty && <span className="text-xs text-amber-500">Não salvo</span>}
      </div>
      <div className="h-[70vh] overflow-auto rounded-lg border border-border">
        <div className="relative" style={{ width, height }}>
          <svg className="absolute inset-0" width={width} height={height} aria-hidden>
            {edges.map((e) => {
              const a = byId.get(str(e.from)), b = byId.get(str(e.to));
              return a && b && !hidden.has(str(e.to)) && (
                <line key={`${str(e.from)}-${str(e.to)}`} x1={left(a) + W / 2} y1={top(a) + nodeHeight(a) / 2} x2={left(b) + W / 2} y2={top(b) + nodeHeight(b) / 2} stroke="currentColor" opacity={0.25} />
              );
            })}
          </svg>
          {visible.map((n) => {
            const id = str(n.id);
            return (
              <button key={id} type="button" title={str(n.text)} onClick={() => setSelected(id)}
                onPointerDown={(e) => { e.currentTarget.setPointerCapture(e.pointerId); setDrag({ id, x: e.clientX, y: e.clientY }); }}
                onPointerUp={(e) => {
                  if (drag?.id === id) {
                    const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
                    if (Math.abs(dx) + Math.abs(dy) > 4) patchNode(id, { x: num(n.x) + dx, y: num(n.y) + dy });
                  }
                  setDrag(null);
                }}
                onDoubleClick={() => { if (childrenOf(id).length) patchNode(id, { collapsed: !n.collapsed }); }}
                className={`absolute cursor-grab touch-none overflow-hidden rounded-lg border-2 bg-card px-2 py-1 text-center text-xs whitespace-pre-line ${id === selected ? "border-primary" : "border-border"}`}
                style={{ left: left(n), top: top(n), width: W, height: nodeHeight(n), ...(id !== selected && str(n.color).startsWith("#") ? { borderColor: str(n.color) } : {}) }}>
                <span className={n.bold ? "font-bold" : ""}>{str(n.text)}{n.collapsed ? ` (+${childrenOf(id).length})` : ""}</span>
                {texts(n.bullets).map((b) => <span key={b} className="line-clamp-2 block text-left text-[10px] leading-tight text-muted-foreground">• {b}</span>)}
              </button>
            );
          })}
        </div>
      </div>
    </>
  );
}
