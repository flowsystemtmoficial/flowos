// Gera o mapa mental a partir da infraestrutura (infra_mind_map_builder.dart). Ao mudar lá, atualize aqui.
import { ITEM_TYPES, LAYERS, itemsOf, layerOf } from "./infra";
import { list, str, texts, type Obj } from "./mapping";
import { P } from "@/lib/gestao/product";

export const MIND_SOURCE = `infra:${P.key}`;
export const NODE_W = 220;
const ACCENT = P.primary;
const PRODUCTS = "produtos";
const COLORS: Record<string, string> = {
  dados: "#38BDF8", inteligencia: "#A78BFA", orquestracao: "#F59E0B", interface: "#34D399", governanca: "#F472B6",
};
const PLAN_STATUS: Record<string, string> = { pendente: "Pendente", definida: "Definida", implantada: "Implantada", validada: "Validada" };
const ICON: Record<string, string> = { ativo: "🟢", pausado: "🟡", descontinuado: "🔴" };

export const nodeHeight = (n: Obj) => 28 + str(n.text).split("\n").length * 16 + texts(n.bullets).length * 30;

const clip = (s: string, max: number) => {
  const t = s.trim().replace(/\s+/g, " ");
  return t.length <= max ? t : `${t.slice(0, max - 1)}…`;
};

/** Árvore da esquerda para a direita: folhas empilhadas e o pai no meio dos filhos. */
function arrange(nodes: Obj[], edges: Obj[]) {
  const byId = new Map(nodes.map((n) => [str(n.id), n]));
  const seen = new Set<string>();
  let y = 0;
  const place = (node: Obj, depth: number) => {
    seen.add(str(node.id));
    node.x = depth * (NODE_W + 70);
    const children = edges.filter((e) => e.from === node.id).map((e) => byId.get(str(e.to))).filter((c): c is Obj => !!c && !seen.has(str(c.id)));
    if (!children.length) {
      node.y = y;
      y += nodeHeight(node) + 16;
      return;
    }
    children.forEach((c) => place(c, depth + 1));
    node.y = (Number(children[0].y) + Number(children[children.length - 1].y)) / 2;
  };
  for (const n of nodes) if (n.isRoot) place(n, 0);
  for (const n of nodes) if (!seen.has(str(n.id))) place(n, 1);
}

function buildNodes(infra: Obj, connections: Obj[]) {
  const nodes: Obj[] = [];
  const edges: Obj[] = [];
  let seq = 0;
  const uid = (p: string) => `${p}_${seq++}`;
  const add = (id: string, parent: string, text: string, color: string, extra: Obj = {}, bullets: string[] = []) => {
    nodes.push({ id, text, x: 0, y: 0, color, ...extra, ...(bullets.length ? { bullets } : {}) });
    edges.push({ from: parent, to: id });
  };
  const name = str(infra.name) || `${P.name}`;
  const description = str(infra.description);
  nodes.push({
    id: "root", text: name.toLowerCase() === P.name.toLowerCase() ? `${P.name}` : `${P.name}\n${name}`, x: 0, y: 0,
    color: ACCENT, isRoot: true, bold: true, ...(description ? { bullets: [clip(description, 140)] } : {}),
  });

  for (const layer of LAYERS) {
    const plan = layerOf(infra, layer.id);
    const color = COLORS[layer.id];
    const layerId = `layer_${layer.id}`;
    const status = str(plan.status) || "pendente";
    add(layerId, "root", `${layer.name} · ${layer.purpose}\n${PLAN_STATUS[status] ?? status}`, color, { bold: true }, [
      layer.principle,
      ...(str(plan.plan) ? [`Plano: ${clip(str(plan.plan), 140)}`] : []),
      ...(str(plan.owner) ? [`Responsável: ${str(plan.owner)}`] : []),
    ]);
    const items = itemsOf(infra, layer.id);
    for (const type of [...new Set(items.map((i) => i.type || "outros"))]) {
      const mine = items.filter((i) => (i.type || "outros") === type);
      const typeId = uid(`type_${layer.id}`);
      add(typeId, layerId, `${ITEM_TYPES[layer.id]?.find((t) => t.id === type)?.label ?? type} (${mine.length})`, color, { bold: true });
      for (const i of mine) {
        const id = i.id && !nodes.some((n) => n.id === `item_${i.id}`) ? `item_${i.id}` : uid("item");
        add(id, typeId, `${ICON[i.status] ?? "⚪"} ${clip(i.name, 70)}`, color, {}, i.description?.trim() ? [clip(i.description, 120)] : []);
      }
    }
    const mine = connections.filter((c) => str(c.layer) === layer.id);
    if (mine.length) {
      const group = uid(`mods_${layer.id}`);
      add(group, layerId, `🧩 Módulos (${mine.length})`, color, { bold: true });
      for (const c of mine) {
        const active = c.status === "ativo" || c.status === "ativa";
        add(uid("mod"), group, `${active ? "🟢" : "⚪"} ${clip(str(c.alias) || str(c.module_name) || "Módulo", 70)}`, color, {}, [
          ...(str(c.provider) ? [`Provedor: ${str(c.provider)}`] : []),
          ...(Number(c.monthly_cost) > 0 ? [`Custo/mês: R$ ${Number(c.monthly_cost).toFixed(2)}`] : []),
        ]);
      }
    }
  }
  add(PRODUCTS, "root", "Produtos", ACCENT, { bold: true, fixed: true });
  return { nodes, edges };
}

/** `old`: o mapa atual. O ramo "Produtos", os links e os concorrentes vinculados à mão são mantidos. */
export function buildMindMap(infra: Obj, connections: Obj[], old?: Obj) {
  const built = buildNodes(infra, connections);
  let { nodes, edges } = built;
  if (old) {
    const oldNodes = list(old.nodes), oldEdges = list(old.edges);
    const root = oldNodes.find((n) => n.isRoot);
    const products = oldNodes.find((n) => n.id === PRODUCTS)
      ?? oldNodes.find((n) => (n.fixed || str(n.text).toLowerCase() === "produtos") && oldEdges.some((e) => e.from === root?.id && e.to === n.id));
    if (products) {
      const branch = new Set([str(products.id)]);
      const branchEdges: Obj[] = [];
      const queue = [str(products.id)];
      for (let i = 0; i < queue.length; i++) {
        for (const e of oldEdges) {
          if (str(e.from) !== queue[i] || branch.has(str(e.to))) continue;
          branch.add(str(e.to));
          queue.push(str(e.to));
          branchEdges.push({ ...e });
        }
      }
      nodes = nodes.filter((n) => n.id !== PRODUCTS && !branch.has(str(n.id)));
      edges = edges.map((e) => (e.to === PRODUCTS ? { ...e, to: products.id } : e));
      nodes.push(...oldNodes.filter((n) => branch.has(str(n.id))).map((n) => (n.id === products.id ? { ...n, fixed: true } : { ...n })));
      edges.push(...branchEdges);
      const ids = new Set(nodes.map((n) => str(n.id)));
      edges = edges.filter((e) => ids.has(str(e.from)) && ids.has(str(e.to)));
    }
    const before = new Map(oldNodes.map((n) => [str(n.id), n]));
    for (const n of nodes) {
      for (const key of ["urls", "competitors"]) {
        const kept = before.get(str(n.id))?.[key];
        if (Array.isArray(kept) && kept.length) n[key] = kept;
      }
    }
  }
  arrange(nodes, edges);
  const parents = new Set(edges.map((e) => e.from));
  if (!old) for (const n of nodes) if (!n.isRoot && parents.has(n.id)) n.collapsed = true;
  return {
    nodes,
    edges,
    tools: { layout: "logical", business: { infrastructureId: infra.id } },
    folder: "Infraestrutura & IA",
    source: MIND_SOURCE,
  };
}
