"use client";

// Itens, categorias, grupos de opções e preço em lote. Os mesmos handlers do PDV.
import { ArrowDown, ArrowUp, Plus } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Field, inputClass, Page, Pill, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { api, mutate, query } from "@/lib/restaurante/api";
import { money } from "@/lib/restaurante/format";
import { Crud, FormModal, RemoveBtn, Table, Tabs, toValues, useAction, useGrill, type FieldDef, type Values } from "./kit";

type Item = {
  _id: string; nome: string; descricao?: string; preco: number | string; categoria?: string; imageUrl?: string;
  ativo: boolean; estoqueAtual?: number; estoqueMinimo?: number; custo?: number | string;
};
type Category = { _id: string; nome: string; ativo: boolean; produtos: number };
type Option = { nome: string; preco: number; ativo?: boolean };
type Group = { id?: string; nome: string; tipo: string; obrigatorio: boolean; min: number; max: number; ativo: boolean; opcoes: Option[]; produtoIds: string[] };

const useItems = () => useGrill<Item[]>("grill:getMenuItems", { includeInactive: true });
const useCategories = () => useGrill<Category[]>("grill:getMenuCategoriesAdmin");

function ItemForm({ item, categories, onClose }: { item: Item | null; categories: Category[]; onClose: () => void }) {
  const { run } = useAction();
  const [imageUrl, setImageUrl] = useState(item?.imageUrl ?? "");
  const [uploading, setUploading] = useState(false);
  const fields: FieldDef[] = [
    { key: "nome", label: "Nome", required: true, full: true },
    { key: "descricao", label: "Descrição", type: "textarea", full: true },
    { key: "preco", label: "Preço", type: "money", required: true },
    { key: "categoria", label: "Categoria", type: "select", required: true, options: Object.fromEntries(categories.map((c) => [c.nome, c.nome])) },
    { key: "custo", label: "Custo", type: "money" },
    { key: "estoqueAtual", label: "Estoque atual", type: "number" },
    { key: "estoqueMinimo", label: "Estoque mínimo", type: "number" },
    { key: "ativo", label: "Disponível para venda", type: "checkbox", full: true },
  ];

  async function upload(file?: File) {
    if (!file) return;
    setUploading(true);
    try {
      setImageUrl(await api.uploadImage(file));
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Erro ao enviar a imagem.");
    }
    setUploading(false);
  }

  const save = (v: Values) => {
    // Na edição, custo e estoque só vão se foram alterados: vendas e ficha técnica podem ter mudado o valor com o formulário aberto.
    const initial = toValues(fields, item ?? undefined);
    const numbers = Object.fromEntries(
      ["custo", "estoqueAtual", "estoqueMinimo"]
        .filter((key) => !item || v[key] !== initial[key])
        .map((key) => [key, Number(v[key]) || 0]),
    );
    const args = {
      nome: String(v.nome).trim(), descricao: v.descricao, preco: Number(v.preco), categoria: v.categoria, imageUrl,
      ...numbers, ativo: v.ativo,
    };
    return run(() => (item ? mutate("grill:updateMenuItem", { id: item._id, ...args }) : mutate("grill:createMenuItem", args)));
  };

  return (
    <FormModal wide title={item ? "Editar item" : "Novo item"} fields={fields} initial={toValues(fields, item ?? undefined, { ativo: true })}
      onClose={onClose} onSave={save} blocked={uploading}>
      <div className="flex flex-wrap items-end gap-3">
        <Field label={uploading ? "Enviando foto…" : "Foto"}>
          <div className="flex items-center gap-3">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            {imageUrl && <img src={imageUrl} alt="" className="size-16 rounded-lg object-cover" />}
            <input type="file" accept="image/*" disabled={uploading} onChange={(e) => upload(e.target.files?.[0])} className="text-sm" />
          </div>
        </Field>
        {imageUrl && !uploading && <Btn variant="ghost" onClick={() => setImageUrl("")}>Remover foto</Btn>}
      </div>
    </FormModal>
  );
}

function Items() {
  const q = useItems();
  const categories = useCategories();
  const { run } = useAction();
  const [editing, setEditing] = useState<Item | "new" | null>(null);
  const [search, setSearch] = useState("");
  const [category, setCategory] = useState("");
  const rows = (q.data ?? []).filter(
    (i) => (!category || i.categoria === category) && i.nome.toLowerCase().includes(search.toLowerCase()),
  );
  return (
    <div className="space-y-3">
      <div className="flex flex-wrap gap-2">
        <input className={`${inputClass} max-w-xs`} placeholder="Buscar item" value={search} onChange={(e) => setSearch(e.target.value)} />
        <Select className="max-w-56" placeholder="Todas as categorias" value={category} onChange={(e) => setCategory(e.target.value)}
          options={Object.fromEntries((categories.data ?? []).map((c) => [c.nome, c.nome]))} />
        <Btn className="ml-auto" onClick={() => setEditing("new")}><Plus className="size-4" />Novo item</Btn>
      </div>
      <QueryState q={q} />
      {q.data && (
        <Table rows={rows} columns={[
          { label: "Item", render: (i) => <button type="button" className="cursor-pointer font-medium hover:text-primary" onClick={() => setEditing(i)}>{i.nome}</button> },
          { label: "Categoria", render: (i) => i.categoria || "—" },
          { label: "Preço", right: true, render: (i) => money(i.preco) },
          { label: "Situação", render: (i) => (i.ativo ? <Pill color="#22c55e">À venda</Pill> : <Pill>Pausado</Pill>) },
        ]} actions={(i) => (
          <>
            <Btn variant="ghost" onClick={() => run(() => mutate("grill:toggleMenuItemStatus", { id: i._id }))}>{i.ativo ? "Pausar" : "Ativar"}</Btn>
            <RemoveBtn what={i.nome} onRemove={() => mutate("grill:removeMenuItem", { id: i._id })} />
          </>
        )} />
      )}
      {editing && <ItemForm item={editing === "new" ? null : editing} categories={categories.data ?? []} onClose={() => setEditing(null)} />}
    </div>
  );
}

function Categories() {
  const q = useCategories();
  const { run } = useAction();
  const move = (index: number, step: number) => {
    const ids = (q.data ?? []).map((c) => c._id);
    [ids[index], ids[index + step]] = [ids[index + step], ids[index]];
    return run(() => query("grill:reorderMenuCategories", { ids }), "Ordem salva");
  };
  // Os handlers de categoria ficam no mapa de consultas da API.
  return (
    <Crud<Category>
      list="grill:getMenuCategoriesAdmin"
      addLabel="Nova categoria"
      fields={[{ key: "nome", label: "Nome", required: true, full: true }]}
      columns={[
        { label: "Categoria", render: (c) => c.nome },
        { label: "Itens", right: true, render: (c) => c.produtos },
        { label: "Situação", render: (c) => (c.ativo ? <Pill color="#22c55e">Visível</Pill> : <Pill>Oculta (fora da venda)</Pill>) },
      ]}
      name={(c) => `a categoria ${c.nome}`}
      create={(v) => query("grill:createMenuCategory", { nome: v.nome })}
      update={(c, v) => query("grill:updateMenuCategory", { id: c._id, nome: v.nome })}
      remove={(c) => query("grill:removeMenuCategory", { id: c._id })}
      actions={(c) => {
        const index = (q.data ?? []).findIndex((x) => x._id === c._id);
        return (
          <>
            <Btn variant="ghost" className="px-2" aria-label="Subir" disabled={index <= 0} onClick={() => move(index, -1)}><ArrowUp className="size-4" /></Btn>
            <Btn variant="ghost" className="px-2" aria-label="Descer" disabled={index >= (q.data?.length ?? 0) - 1} onClick={() => move(index, 1)}><ArrowDown className="size-4" /></Btn>
            <Btn variant="ghost" onClick={() => (!c.ativo || !c.produtos || window.confirm(`Ocultar ${c.nome}? Os ${c.produtos} item(ns) dela saem da venda até você mostrar de novo.`)) &&
              run(() => query("grill:setMenuCategoryActive", { id: c._id, ativo: !c.ativo }))}>{c.ativo ? "Ocultar" : "Mostrar"}</Btn>
          </>
        );
      }}
    />
  );
}

const GROUP_FIELDS: FieldDef[] = [
  { key: "nome", label: "Nome do grupo", required: true },
  { key: "tipo", label: "Tipo", type: "select", required: true, options: { adicional: "Adicional", variacao: "Variação (tamanho)" } },
  { key: "min", label: "Mínimo de escolhas", type: "number" },
  { key: "max", label: "Máximo de escolhas", type: "number" },
  { key: "obrigatorio", label: "Escolha obrigatória", type: "checkbox" },
  { key: "ativo", label: "Ativo", type: "checkbox" },
];

function GroupForm({ group, items, onClose }: { group: Group | null; items: Item[]; onClose: () => void }) {
  const { run } = useAction();
  // Uma opção por linha: "Nome; preço".
  const [options, setOptions] = useState(() => (group?.opcoes ?? []).map((o) => `${o.nome}; ${o.preco}`).join("\n"));
  const [products, setProducts] = useState(() => new Set(group?.produtoIds ?? []));
  const save = (v: Values) => {
    const previous = new Map((group?.opcoes ?? []).map((o) => [o.nome.toLowerCase(), o]));
    const opcoes = options.split("\n").map((line) => {
      const [nome, preco] = line.split(";").map((s) => s.trim());
      return { nome, preco: Number((preco ?? "0").replace(",", ".")) || 0, ativo: previous.get(nome.toLowerCase())?.ativo !== false };
    }).filter((o) => o.nome);
    return run(() => mutate("grill:saveOptionGroup", {
      id: group?.id, nome: v.nome, tipo: v.tipo, obrigatorio: v.obrigatorio, ativo: v.ativo,
      min: Number(v.min) || 0, max: Number(v.max) || 0, opcoes, produtoIds: [...products],
    }));
  };
  const toggle = (id: string) => setProducts((set) => {
    const next = new Set(set);
    if (!next.delete(id)) next.add(id);
    return next;
  });
  return (
    <FormModal wide title={group ? "Editar grupo" : "Novo grupo de opções"} fields={GROUP_FIELDS}
      initial={toValues(GROUP_FIELDS, group ?? undefined, { tipo: "adicional", ativo: true, min: "0", max: "1" })} onClose={onClose} onSave={save}>
      <div className="space-y-3">
        <Field label="Opções (uma por linha: nome; preço)">
          <textarea className={inputClass} rows={5} required value={options} onChange={(e) => setOptions(e.target.value)} placeholder={"Bacon; 4,50\nQueijo extra; 3"} />
        </Field>
        <p className="text-xs font-medium text-muted-foreground">Itens que usam o grupo</p>
        <div className="grid max-h-40 gap-1 overflow-y-auto sm:grid-cols-2">
          {items.map((i) => (
            <label key={i._id} className="flex items-center gap-2 text-sm">
              <input type="checkbox" checked={products.has(i._id)} onChange={() => toggle(i._id)} />{i.nome}
            </label>
          ))}
        </div>
      </div>
    </FormModal>
  );
}

function Groups() {
  const q = useGrill<Group[]>("grill:getOptionGroups");
  const items = useItems();
  const [editing, setEditing] = useState<Group | "new" | null>(null);
  return (
    <div className="space-y-3">
      <div className="flex justify-end"><Btn onClick={() => setEditing("new")}><Plus className="size-4" />Novo grupo</Btn></div>
      <QueryState q={q} />
      {q.data && (
        <Table rows={q.data} columns={[
          { label: "Grupo", render: (g) => g.nome },
          { label: "Opções", render: (g) => g.opcoes.map((o) => o.nome).join(", ") },
          { label: "Itens", right: true, render: (g) => g.produtoIds.length },
        ]} actions={(g) => (
          <>
            <Btn variant="ghost" onClick={() => setEditing(g)}>Editar</Btn>
            <RemoveBtn what={`o grupo ${g.nome}`} onRemove={() => mutate("grill:removeOptionGroup", { id: g.id })} />
          </>
        )} />
      )}
      {editing && <GroupForm group={editing === "new" ? null : editing} items={items.data ?? []} onClose={() => setEditing(null)} />}
    </div>
  );
}

function BulkPrices() {
  const q = useItems();
  const { busy, run } = useAction();
  const [prices, setPrices] = useState<Record<string, string>>({});
  const changed = Object.entries(prices).filter(([, v]) => v !== "").map(([id, v]) => ({ id, preco: Number(v) }));
  return (
    <div className="space-y-3">
      <div className="flex justify-end">
        <Btn loading={busy} disabled={!changed.length}
          onClick={async () => (await run(() => mutate("grill:menuItems:bulkPrice", { prices: changed }), "Preços atualizados")) && setPrices({})}>
          Salvar {changed.length || ""} preço(s)
        </Btn>
      </div>
      <QueryState q={q} />
      {q.data && (
        <Table rows={q.data} columns={[
          { label: "Item", render: (i) => i.nome },
          { label: "Preço atual", right: true, render: (i) => money(i.preco) },
          { label: "Novo preço", render: (i) => (
            <input className={`${inputClass} max-w-32`} type="number" min="0" step="0.01" value={prices[i._id] ?? ""}
              onChange={(e) => setPrices((p) => ({ ...p, [i._id]: e.target.value }))} />
          ) },
        ]} />
      )}
    </div>
  );
}

export default function CardapioScreen() {
  return (
    <Page title="Cardápio" subtitle="O que aparece no PDV e no app do garçom">
      <Tabs tabs={[
        { label: "Itens", content: () => <Items /> },
        { label: "Categorias", content: () => <Categories /> },
        { label: "Opções", content: () => <Groups /> },
        { label: "Preços em lote", content: () => <BulkPrices /> },
      ]} />
    </Page>
  );
}
