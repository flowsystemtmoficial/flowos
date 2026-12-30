"use client";

// Produtos da loja e pedidos feitos pelos alunos.
import { Pencil, Plus } from "lucide-react";
import { useState } from "react";
import { Btn, Field, inputClass, Modal, Page, Pill, QueryState } from "@/components/imobgrowth/app/ui";
import { mutate } from "@/lib/academia/api";
import { cents, date } from "@/lib/academia/format";
import { Table, useAction, useFit } from "./kit";

type Product = { _id: string; name: string; description?: string | null; priceCents: number; stockQty?: number | null; active: boolean };
type Order = { _id: string; guestName: string; status: string; totalAmountCents: number; createdAt: number };

const ORDER_STATUS: Record<string, [label: string, color: string]> = {
  pending_payment: ["Aguardando pagamento", "#eab308"],
  paid: ["Pago", "#22c55e"],
  cancelled: ["Cancelado", "#9aa3b2"],
};

function ProductForm({ product, onClose }: { product: Product | null; onClose: () => void }) {
  const [name, setName] = useState(product?.name ?? "");
  const [description, setDescription] = useState(product?.description ?? "");
  const [price, setPrice] = useState(product ? String(product.priceCents / 100) : "");
  const [stock, setStock] = useState(String(product?.stockQty ?? ""));
  const [active, setActive] = useState(product?.active ?? true);
  const { busy, run } = useAction();
  return (
    <Modal open onClose={onClose} title={product ? "Editar produto" : "Novo produto"}>
      <form className="grid gap-3 sm:grid-cols-2" onSubmit={async (e) => {
        e.preventDefault();
        const ok = await run(() => mutate("store:upsertProduct", {
          id: product?._id, name, description, priceCents: Math.round(Number(price) * 100), stockQty: stock, active,
        }));
        if (ok) onClose();
      }}>
        <Field label="Nome" className="sm:col-span-2"><input className={inputClass} required value={name} onChange={(e) => setName(e.target.value)} /></Field>
        <Field label="Descrição" className="sm:col-span-2"><textarea className={inputClass} rows={3} value={description} onChange={(e) => setDescription(e.target.value)} /></Field>
        <Field label="Preço (R$)"><input className={inputClass} type="number" min="0" step="0.01" required value={price} onChange={(e) => setPrice(e.target.value)} /></Field>
        <Field label="Estoque (vazio = sem controle)"><input className={inputClass} type="number" min="0" step="1" value={stock} onChange={(e) => setStock(e.target.value)} /></Field>
        <label className="flex items-center gap-2 text-sm sm:col-span-2"><input type="checkbox" checked={active} onChange={(e) => setActive(e.target.checked)} />À venda no app</label>
        <div className="flex justify-end gap-2 sm:col-span-2">
          <Btn variant="ghost" onClick={onClose}>Cancelar</Btn>
          <Btn type="submit" loading={busy}>Salvar</Btn>
        </div>
      </form>
    </Modal>
  );
}

export default function LojaScreen() {
  const products = useFit<Product[]>("store:listAdminProducts");
  const orders = useFit<Order[]>("store:listAdminOrders");
  const [editing, setEditing] = useState<Product | "new" | null>(null);
  return (
    <Page title="Loja" actions={<Btn onClick={() => setEditing("new")}><Plus className="size-4" />Novo produto</Btn>}>
      <QueryState q={products} />
      {products.data && (
        <Table rows={products.data} empty="Nenhum produto." columns={[
          { label: "Produto", render: (p) => p.name },
          { label: "Preço", right: true, render: (p) => cents(p.priceCents) },
          { label: "Estoque", right: true, render: (p) => p.stockQty ?? "—" },
          { label: "Situação", render: (p) => (p.active ? <Pill color="#22c55e">À venda</Pill> : <Pill>Oculto</Pill>) },
        ]} actions={(p) => (
          <Btn variant="ghost" className="px-2" aria-label={`Editar ${p.name}`} onClick={() => setEditing(p)}><Pencil className="size-4" /></Btn>
        )} />
      )}
      <h2 className="text-lg font-semibold">Pedidos</h2>
      <QueryState q={orders} />
      {orders.data && (
        <Table rows={orders.data} empty="Nenhum pedido." columns={[
          { label: "Data", render: (o) => date(o.createdAt) },
          { label: "Aluno", render: (o) => o.guestName },
          { label: "Total", right: true, render: (o) => cents(o.totalAmountCents) },
          { label: "Situação", render: (o) => { const [label, color] = ORDER_STATUS[o.status] ?? [o.status, undefined]; return <Pill color={color}>{label}</Pill>; } },
        ]} />
      )}
      {editing && <ProductForm product={editing === "new" ? null : editing} onClose={() => setEditing(null)} />}
    </Page>
  );
}
