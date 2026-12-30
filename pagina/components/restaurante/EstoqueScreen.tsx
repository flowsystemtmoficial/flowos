"use client";

// Ingredientes, movimentações, ficha técnica, notas de entrada e ordens de compra.
import { Plus, X } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Card, Field, inputClass, Modal, Page, Pill, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { mutate, query } from "@/lib/restaurante/api";
import { dateTime, day, money, pct, qty, today } from "@/lib/restaurante/format";
import { Crud, FormModal, Period, Stats, Table, Tabs, toOptions, toValues, useAction, useGrill, type FieldDef, type Range } from "./kit";

type Ingredient = { id: string; name: string; unit: string; groupId: string | null; groupName: string; currentStock: number; minStock: number; cost: number; supplierId: string | null; supplierName: string };
type Group = { _id: string; name: string; parentId?: string | null; composesCmv: boolean; ingredientCount: number };
type Line = { ingredientId: string; quantity: string; unitCost: string };

const UNITS = { un: "un", kg: "kg", g: "g", l: "l", ml: "ml", cx: "cx" };
const useIngredients = () => useGrill<Ingredient[]>("grill:ingredients:list");
const useSuppliers = () => useGrill<{ _id: string; name: string }[]>("grill:suppliers:list");

const belowMin = (i: Ingredient) => i.minStock > 0 && i.currentStock <= i.minStock;

function Ingredients() {
  const groups = useGrill<Group[]>("grill:ingredientGroups:list");
  const suppliers = useSuppliers();
  const { run } = useAction();
  const [adjusting, setAdjusting] = useState<Ingredient | null>(null);
  const adjustFields: FieldDef[] = [
    { key: "mode", label: "Operação", type: "select", required: true, options: { entrada: "Entrada", saida: "Saída", ajuste: "Contagem (define o saldo)" } },
    { key: "quantity", label: "Quantidade", type: "number", required: true },
    { key: "notes", label: "Observação", full: true },
  ];
  return (
    <>
      <Crud<Ingredient>
        list="grill:ingredients:list" addLabel="Novo ingrediente" name={(i) => i.name} defaults={{ unit: "un" }}
        fields={[
          { key: "name", label: "Nome", required: true, full: true },
          { key: "unit", label: "Unidade", type: "select", required: true, options: UNITS },
          { key: "cost", label: "Custo por unidade", type: "number" },
          { key: "minStock", label: "Estoque mínimo", type: "number" },
          { key: "groupId", label: "Grupo", type: "select", options: toOptions(groups.data, (g) => g._id, (g) => g.name) },
          { key: "supplierId", label: "Fornecedor", type: "select", options: toOptions(suppliers.data, (s) => s._id, (s) => s.name) },
        ]}
        columns={[
          { label: "Ingrediente", render: (i) => i.name },
          { label: "Grupo", render: (i) => i.groupName || "—" },
          { label: "Saldo", right: true, render: (i) => <span className={belowMin(i) ? "text-red-500" : undefined}>{qty(i.currentStock)} {i.unit}</span> },
          { label: "Mínimo", right: true, render: (i) => `${qty(i.minStock)} ${i.unit}` },
          { label: "Custo", right: true, render: (i) => money(i.cost) },
        ]}
        create={(v) => mutate("grill:ingredients:create", v)}
        update={(i, v) => mutate("grill:ingredients:update", { id: i.id, ...v })}
        remove={(i) => mutate("grill:ingredients:remove", { id: i.id })}
        actions={(i) => <Btn variant="ghost" onClick={() => setAdjusting(i)}>Movimentar</Btn>}
      />
      {adjusting && (
        <FormModal title={`Movimentar ${adjusting.name}`} fields={adjustFields} initial={toValues(adjustFields, undefined, { mode: "entrada" })}
          onClose={() => setAdjusting(null)}
          onSave={(v) => run(() => mutate("grill:ingredients:adjust", { id: adjusting.id, ...v, quantity: Number(v.quantity) }))} />
      )}
    </>
  );
}

function ShoppingList() {
  const q = useIngredients();
  const rows = (q.data ?? []).filter(belowMin);
  const missing = (i: Ingredient) => i.minStock - i.currentStock;
  return (
    <div className="space-y-3">
      <QueryState q={q} />
      {q.data && (
        <>
          <Stats items={[
            ["Valor em estoque", money(q.data.reduce((a, i) => a + Math.max(0, i.currentStock) * i.cost, 0))],
            ["Itens no mínimo", rows.length],
          ]} />
          <Table rows={rows} empty="Nada abaixo do mínimo." columns={[
            { label: "Comprar", render: (i) => i.name },
            { label: "Fornecedor", render: (i) => i.supplierName || "—" },
            { label: "Saldo", right: true, render: (i) => `${qty(i.currentStock)} ${i.unit}` },
            { label: "Falta para o mínimo", right: true, render: (i) => `${qty(missing(i))} ${i.unit}` },
            { label: "Custo estimado", right: true, render: (i) => money(missing(i) * i.cost) },
          ]} />
        </>
      )}
    </div>
  );
}

function Groups() {
  const q = useGrill<Group[]>("grill:ingredientGroups:list");
  return (
    <Crud<Group>
      list="grill:ingredientGroups:list" addLabel="Novo grupo" name={(g) => g.name} defaults={{ composesCmv: true }}
      fields={[
        { key: "name", label: "Nome", required: true },
        { key: "parentId", label: "Dentro de", type: "select", options: toOptions(q.data, (g) => g._id, (g) => g.name) },
        { key: "composesCmv", label: "Entra no CMV", type: "checkbox", full: true },
      ]}
      columns={[
        { label: "Grupo", render: (g) => g.name },
        { label: "Ingredientes", right: true, render: (g) => g.ingredientCount },
        { label: "CMV", render: (g) => (g.composesCmv ? "Sim" : "Não") },
      ]}
      create={(v) => mutate("grill:ingredientGroups:create", v)}
      update={(g, v) => mutate("grill:ingredientGroups:update", { id: g._id, ...v })}
      remove={(g) => mutate("grill:ingredientGroups:remove", { id: g._id })}
    />
  );
}

/** Linhas de ingrediente (ficha técnica, nota de entrada, ordem de compra). */
function Lines({ lines, onChange, withCost }: { lines: Line[]; onChange: (lines: Line[]) => void; withCost: boolean }) {
  const ingredients = useIngredients();
  const options = toOptions(ingredients.data, (i) => i.id, (i) => `${i.name} (${i.unit})`);
  const set = (index: number, patch: Partial<Line>) => onChange(lines.map((l, i) => (i === index ? { ...l, ...patch } : l)));
  return (
    <div className="space-y-2">
      {lines.map((line, i) => (
        <div key={i} className="flex gap-2">
          <Select className="min-w-0 flex-1" placeholder="Ingrediente" required options={options} value={line.ingredientId}
            onChange={(e) => set(i, { ingredientId: e.target.value, unitCost: String(ingredients.data?.find((x) => x.id === e.target.value)?.cost ?? "") })} />
          <input className={`${inputClass} w-24`} type="number" min="0" step="any" placeholder="Qtd." required value={line.quantity} onChange={(e) => set(i, { quantity: e.target.value })} />
          {withCost && <input className={`${inputClass} w-28`} type="number" min="0" step="any" placeholder="Custo un." value={line.unitCost} onChange={(e) => set(i, { unitCost: e.target.value })} />}
          <Btn variant="ghost" className="px-2" aria-label="Tirar linha" onClick={() => onChange(lines.filter((_, x) => x !== i))}><X className="size-4" /></Btn>
        </div>
      ))}
      <Btn variant="ghost" onClick={() => onChange([...lines, { ingredientId: "", quantity: "", unitCost: "" }])}><Plus className="size-4" />Ingrediente</Btn>
    </div>
  );
}

const toItems = (lines: Line[]) =>
  lines.filter((l) => l.ingredientId).map((l) => ({ ingredientId: l.ingredientId, quantity: Number(l.quantity), unitCost: Number(l.unitCost) || 0 }));
const toLines = (items: { ingredientId: string; quantity: number; unitCost: number }[]): Line[] =>
  items.map((i) => ({ ingredientId: i.ingredientId, quantity: String(i.quantity), unitCost: String(i.unitCost) }));

type Recipe = { menuItemId: string; name: string; category: string; price: number; ingredientCount: number; cost: number; profit: number; marginPercent: number };

function Recipes() {
  const q = useGrill<Recipe[]>("grill:recipes:list");
  const { busy, run } = useAction();
  const [editing, setEditing] = useState<{ id: string; name: string; lines: Line[] } | null>(null);
  async function open(r: Recipe) {
    try {
      const full = await query<{ lines: { ingredientId: string; quantity: number; unitCost: number }[] }>("grill:recipes:get", { menuItemId: r.menuItemId });
      setEditing({ id: r.menuItemId, name: r.name, lines: toLines(full.lines) });
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Não foi possível abrir a ficha.");
    }
  }
  return (
    <>
      <QueryState q={q} />
      {q.data && (
        <Table rows={q.data} columns={[
          { label: "Produto", render: (r) => r.name },
          { label: "Ingredientes", right: true, render: (r) => r.ingredientCount },
          { label: "Preço", right: true, render: (r) => money(r.price) },
          { label: "Custo", right: true, render: (r) => (r.ingredientCount ? money(r.cost) : "—") },
          { label: "Margem", right: true, render: (r) => (r.ingredientCount ? pct(r.marginPercent) : "—") },
        ]} actions={(r) => <Btn variant="ghost" onClick={() => open(r)}>Ficha</Btn>} />
      )}
      {editing && (
        <Modal open wide onClose={() => setEditing(null)} title={`Ficha técnica · ${editing.name}`}>
          <form className="space-y-3" onSubmit={async (e) => {
            e.preventDefault();
            const items = toItems(editing.lines).map(({ ingredientId, quantity }) => ({ ingredientId, quantity }));
            if (await run(() => mutate("grill:recipes:save", { menuItemId: editing.id, items }))) setEditing(null);
          }}>
            <Lines lines={editing.lines} onChange={(lines) => setEditing({ ...editing, lines })} withCost={false} />
            <div className="flex justify-end"><Btn type="submit" loading={busy}>Salvar ficha</Btn></div>
          </form>
        </Modal>
      )}
    </>
  );
}

function EntryForm({ onClose }: { onClose: () => void }) {
  const suppliers = useSuppliers();
  const { busy, run } = useAction();
  const [head, setHead] = useState({ supplierId: "", number: "", issueDate: today(), notes: "" });
  const [lines, setLines] = useState<Line[]>([{ ingredientId: "", quantity: "", unitCost: "" }]);
  return (
    <Modal open wide onClose={onClose} title="Nova nota de entrada">
      <form className="space-y-3" onSubmit={async (e) => {
        e.preventDefault();
        if (await run(() => mutate("grill:stockEntries:create", { ...head, items: toItems(lines) }), "Estoque atualizado")) onClose();
      }}>
        <div className="grid gap-3 sm:grid-cols-3">
          <Field label="Fornecedor"><Select placeholder="—" options={toOptions(suppliers.data, (s) => s._id, (s) => s.name)} value={head.supplierId} onChange={(e) => setHead({ ...head, supplierId: e.target.value })} /></Field>
          <Field label="Número da nota"><input className={inputClass} value={head.number} onChange={(e) => setHead({ ...head, number: e.target.value })} /></Field>
          <Field label="Data"><input type="date" className={inputClass} value={head.issueDate} onChange={(e) => setHead({ ...head, issueDate: e.target.value })} /></Field>
        </div>
        <Lines lines={lines} onChange={setLines} withCost />
        <Field label="Observações"><input className={inputClass} value={head.notes} onChange={(e) => setHead({ ...head, notes: e.target.value })} /></Field>
        <div className="flex justify-end"><Btn type="submit" loading={busy}>Lançar entrada</Btn></div>
      </form>
    </Modal>
  );
}

function Entries({ range }: { range: Range }) {
  const q = useGrill<{ id: string; number: string; supplierName: string; issueDate: string; total: number; status: string; itemCount: number }[]>("grill:stockEntries:list", range);
  const { run } = useAction();
  const [creating, setCreating] = useState(false);
  return (
    <div className="space-y-3">
      <div className="flex justify-end"><Btn onClick={() => setCreating(true)}><Plus className="size-4" />Nova nota</Btn></div>
      <QueryState q={q} />
      {q.data && (
        <Table rows={q.data} empty="Sem notas no período." columns={[
          { label: "Data", render: (e) => day(e.issueDate) },
          { label: "Nota", render: (e) => e.number || "—" },
          { label: "Fornecedor", render: (e) => e.supplierName || "—" },
          { label: "Itens", right: true, render: (e) => e.itemCount },
          { label: "Total", right: true, render: (e) => money(e.total) },
          { label: "Situação", render: (e) => <Pill>{e.status}</Pill> },
        ]} actions={(e) => e.status !== "cancelada" && (
          <Btn variant="danger" onClick={() => window.confirm("Cancelar a nota e desfazer a entrada no estoque?")
            && run(() => mutate("grill:stockEntries:cancel", { id: e.id }), "Nota cancelada")}>Cancelar</Btn>
        )} />
      )}
      {creating && <EntryForm onClose={() => setCreating(false)} />}
    </div>
  );
}

type OrderHead = { id: string; number: number; supplierName: string; status: string; total: number; expectedDate: string; itemCount: number };
type OrderDraft = { id?: string; supplierId: string; expectedDate: string; notes: string; lines: Line[] };

function Orders({ range }: { range: Range }) {
  const q = useGrill<OrderHead[]>("grill:purchaseOrders:list", range);
  const suppliers = useSuppliers();
  const { busy, run } = useAction();
  const [draft, setDraft] = useState<OrderDraft | null>(null);
  const move = (id: string, to: "send" | "receive" | "cancel", done: string) => run(() => mutate(`grill:purchaseOrders:${to}`, { id }), done);
  async function edit(id: string) {
    try {
      const o = await query<{ supplierId: string | null; expectedDate: string; notes: string; items: { ingredientId: string; quantity: number; unitCost: number }[] }>("grill:purchaseOrders:get", { id });
      setDraft({ id, supplierId: o.supplierId ?? "", expectedDate: o.expectedDate, notes: o.notes, lines: toLines(o.items) });
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Não foi possível abrir a ordem.");
    }
  }
  return (
    <div className="space-y-3">
      <div className="flex justify-end">
        <Btn onClick={() => setDraft({ supplierId: "", expectedDate: "", notes: "", lines: [{ ingredientId: "", quantity: "", unitCost: "" }] })}><Plus className="size-4" />Nova ordem</Btn>
      </div>
      <QueryState q={q} />
      {q.data && (
        <Table rows={q.data} empty="Sem ordens no período." columns={[
          { label: "Ordem", render: (o) => `#${o.number}` },
          { label: "Fornecedor", render: (o) => o.supplierName || "—" },
          { label: "Previsão", render: (o) => day(o.expectedDate) },
          { label: "Total", right: true, render: (o) => money(o.total) },
          { label: "Situação", render: (o) => <Pill>{o.status}</Pill> },
        ]} actions={(o) => (o.status === "rascunho" || o.status === "enviada") && (
          <>
            {o.status === "rascunho" && <Btn variant="ghost" onClick={() => edit(o.id)}>Editar</Btn>}
            {o.status === "rascunho" && <Btn variant="ghost" onClick={() => move(o.id, "send", "Marcada como enviada")}>Enviada</Btn>}
            {o.status === "enviada" && <Btn variant="ghost" onClick={() => move(o.id, "receive", "Recebida no estoque")}>Receber</Btn>}
            <Btn variant="danger" onClick={() => window.confirm("Cancelar a ordem?") && move(o.id, "cancel", "Ordem cancelada")}>Cancelar</Btn>
          </>
        )} />
      )}
      {draft && (
        <Modal open wide onClose={() => setDraft(null)} title={draft.id ? "Editar ordem de compra" : "Nova ordem de compra"}>
          <form className="space-y-3" onSubmit={async (e) => {
            e.preventDefault();
            const { lines, ...head } = draft;
            if (await run(() => mutate("grill:purchaseOrders:save", { ...head, items: toItems(lines) }))) setDraft(null);
          }}>
            <div className="grid gap-3 sm:grid-cols-2">
              <Field label="Fornecedor"><Select placeholder="Escolha" required options={toOptions(suppliers.data, (s) => s._id, (s) => s.name)} value={draft.supplierId} onChange={(e) => setDraft({ ...draft, supplierId: e.target.value })} /></Field>
              <Field label="Previsão de entrega"><input type="date" className={inputClass} value={draft.expectedDate} onChange={(e) => setDraft({ ...draft, expectedDate: e.target.value })} /></Field>
            </div>
            <Lines lines={draft.lines} onChange={(lines) => setDraft({ ...draft, lines })} withCost />
            <Field label="Observações"><input className={inputClass} value={draft.notes} onChange={(e) => setDraft({ ...draft, notes: e.target.value })} /></Field>
            <div className="flex justify-end"><Btn type="submit" loading={busy}>Salvar ordem</Btn></div>
          </form>
        </Modal>
      )}
    </div>
  );
}

type Movement = { id: string; type: string; quantity: number; notes: string; createdBy: string; at: number | null; itemName: string; unit: string };

function Movements({ range }: { range: Range }) {
  const q = useGrill<{ entries: number; exits: number; items: Movement[] }>("grill:stock:movements", range);
  return (
    <div className="space-y-3">
      <QueryState q={q} />
      {q.data && (
        <>
          <Stats items={[["Entradas", q.data.entries], ["Saídas", q.data.exits]]} />
          <Table rows={q.data.items} empty="Sem movimentações no período." columns={[
            { label: "Quando", render: (m) => dateTime(m.at) },
            { label: "Item", render: (m) => m.itemName },
            { label: "Tipo", render: (m) => m.type },
            { label: "Quantidade", right: true, render: (m) => `${qty(m.quantity)} ${m.unit}` },
            { label: "Por", render: (m) => m.createdBy || "—" },
            { label: "Observação", render: (m) => m.notes || "—" },
          ]} />
        </>
      )}
    </div>
  );
}

function Consumed({ range }: { range: Range }) {
  const q = useGrill<{ id: string; name: string; unit: string; groupName: string; quantity: number; totalCost: number }[]>("grill:reports:consumedItems", range);
  return (
    <div className="space-y-3">
      <p className="text-sm text-muted-foreground">Calculado pelas vendas e pela ficha técnica de cada produto.</p>
      <QueryState q={q} />
      {q.data && (
        <>
          <Card><p className="text-xs text-muted-foreground">Custo consumido</p><p className="text-xl font-bold">{money(q.data.reduce((a, i) => a + i.totalCost, 0))}</p></Card>
          <Table rows={q.data} empty="Sem consumo no período." columns={[
            { label: "Ingrediente", render: (i) => i.name },
            { label: "Grupo", render: (i) => i.groupName || "—" },
            { label: "Consumido", right: true, render: (i) => `${qty(i.quantity)} ${i.unit}` },
            { label: "Custo", right: true, render: (i) => money(i.totalCost) },
          ]} />
        </>
      )}
    </div>
  );
}

export default function EstoqueScreen() {
  return (
    <Page title="Estoque">
      <Tabs tabs={[
        { label: "Ingredientes", content: () => <Ingredients /> },
        { label: "Lista de compras", content: () => <ShoppingList /> },
        { label: "Ficha técnica", content: () => <Recipes /> },
        { label: "Notas de entrada", content: () => <Period>{(r) => <Entries range={r} />}</Period> },
        { label: "Ordens de compra", content: () => <Period>{(r) => <Orders range={r} />}</Period> },
        { label: "Movimentações", content: () => <Period>{(r) => <Movements range={r} />}</Period> },
        { label: "Consumo", content: () => <Period>{(r) => <Consumed range={r} />}</Period> },
        { label: "Grupos", content: () => <Groups /> },
      ]} />
    </Page>
  );
}
