"use client";

// Cadastro/edição de insumo, reposição, baixa avulsa e montagem de kit.
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toField, toNumber } from "@/lib/gestao/business";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { Btn, Field, Modal, inputClass } from "@/components/imobgrowth/app/ui";
import { qty, type Item } from "../investments/model";
import { idOf, unitOf, type Part } from "./model";

/** Grava e fecha o modal só quando dá certo. */
function useSubmit(onClose: () => void) {
  const { busy, run } = useAction();
  const submit = async (name: string, args: object, ok: string) => {
    const done = await run(async () => { await mutate(name, args); return true; }, ok);
    if (done) onClose();
  };
  return { busy, submit };
}

export function ItemModal({ item, onClose }: { item: Item; onClose: () => void }) {
  const id = idOf(item);
  const [f, setF] = useState({
    nome: item.nome ?? "", unidade: item.unidade ?? "un", quantidadeAtual: toField(item.quantidadeAtual),
    estoqueMinimo: id ? toField(item.estoqueMinimo) : "3", custoUnitario: toField(item.custoUnitario),
    kitPorProduto: id ? toField(item.kitPorProduto) : "1", fornecedor: item.fornecedor ?? "", linkRecompra: item.linkRecompra ?? "",
  });
  const [essencial, setEssencial] = useState(item.essencial !== false);
  const { busy, submit } = useSubmit(onClose);

  const save = (e: React.FormEvent) => {
    e.preventDefault();
    void submit("platform_inventory:upsertItem", {
      itemId: id || undefined, platform: INFRA_KEY, nome: f.nome.trim(), unidade: f.unidade.trim() || "un",
      quantidadeAtual: toNumber(f.quantidadeAtual), estoqueMinimo: toNumber(f.estoqueMinimo),
      custoUnitario: toNumber(f.custoUnitario), kitPorProduto: toNumber(f.kitPorProduto),
      fornecedor: f.fornecedor.trim(), linkRecompra: f.linkRecompra.trim(), essencial, observacoes: item.observacoes,
    }, "Insumo salvo.");
  };

  const input = (label: string, k: keyof typeof f, numeric = false) => (
    <Field label={label}>
      <input className={inputClass} required={k === "nome"} inputMode={numeric ? "decimal" : undefined} value={f[k]} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
    </Field>
  );

  return (
    <Modal open onClose={onClose} title={id ? "Editar insumo" : "Novo insumo"} wide>
      <form className="space-y-3" onSubmit={save}>
        {input("Nome do material / insumo *", "nome")}
        <div className="grid gap-3 sm:grid-cols-3">
          {input("Saldo atual", "quantidadeAtual", true)}
          {input("Estoque mínimo", "estoqueMinimo", true)}
          {input("Unidade", "unidade")}
        </div>
        {!id && <p className="text-xs text-muted-foreground">Saldo inicial não entra em Investimentos. Comprou agora? Salve com saldo vazio e use Repor.</p>}
        <div className="grid gap-3 sm:grid-cols-2">
          {input("Custo unitário (R$)", "custoUnitario", true)}
          {input("Qtd usada por kit (0 se avulso)", "kitPorProduto", true)}
        </div>
        {input("Fornecedor padrão", "fornecedor")}
        {input("Link de recompra (Mercado Livre, etc.)", "linkRecompra")}
        <label className="flex cursor-pointer items-center gap-2 text-sm">
          <input type="checkbox" className="size-4" checked={essencial} onChange={(e) => setEssencial(e.target.checked)} /> Insumo essencial do kit montado
        </label>
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}

export function RestockModal({ item, suggested, onClose }: { item: Item; suggested?: number; onClose: () => void }) {
  const unitCost = toNumber(item.custoUnitario);
  const [quantity, setQuantity] = useState(toField(suggested));
  // Enquanto o total não é digitado, ele acompanha a quantidade pelo último custo.
  const [typed, setTyped] = useState<string | null>(null);
  const [date, setDate] = useState(() => new Date().toLocaleDateString("en-CA"));
  const [supplier, setSupplier] = useState(item.fornecedor ?? "");
  const [link, setLink] = useState(item.linkRecompra ?? "");
  const { busy, submit } = useSubmit(onClose);
  const amount = toNumber(quantity);
  const total = typed ?? toField(amount * unitCost);

  const save = (e: React.FormEvent) => {
    e.preventDefault();
    void submit("platform_inventory:registerPurchase", {
      platform: INFRA_KEY, tipo: "compra", inventoryItemId: idOf(item), nome: `Reposição: ${item.nome}`, quantidade: amount,
      valorTotal: toNumber(total), dataCompra: date, fornecedor: supplier.trim() || null, linkProduto: link.trim() || null,
    }, "Estoque reposto.");
  };

  return (
    <Modal open onClose={onClose} title={`Repor ${item.nome}`}>
      <form className="space-y-3" onSubmit={save}>
        <div className="grid grid-cols-2 gap-3">
          <Field label={`Quantidade (${unitOf(item)})`}><input autoFocus className={inputClass} inputMode="decimal" value={quantity} onChange={(e) => setQuantity(e.target.value)} /></Field>
          <Field label="Total pago (R$)"><input className={inputClass} inputMode="decimal" value={total} onChange={(e) => setTyped(e.target.value)} /></Field>
        </div>
        <Field label="Data da compra"><input type="date" className={inputClass} value={date} onChange={(e) => setDate(e.target.value)} /></Field>
        <Field label="Fornecedor"><input className={inputClass} value={supplier} onChange={(e) => setSupplier(e.target.value)} /></Field>
        <Field label="Link do produto"><input className={inputClass} value={link} onChange={(e) => setLink(e.target.value)} /></Field>
        <p className="rounded-lg bg-muted p-2 text-xs">
          Saldo vai para {qty(toNumber(item.quantidadeAtual) + Math.max(0, amount))} {unitOf(item)} e a compra entra em Investimentos.
        </p>
        <Btn type="submit" loading={busy} disabled={!(amount > 0)}>Confirmar compra</Btn>
      </form>
    </Modal>
  );
}

export function ConsumeModal({ item, onClose }: { item: Item; onClose: () => void }) {
  const [quantity, setQuantity] = useState("1");
  const [notes, setNotes] = useState("");
  const { busy, submit } = useSubmit(onClose);
  const amount = toNumber(quantity);
  const stock = toNumber(item.quantidadeAtual);

  const save = (e: React.FormEvent) => {
    e.preventDefault();
    void submit("platform_inventory:consumeStock", {
      platform: INFRA_KEY, inventoryItemId: idOf(item), quantidade: amount, observacoes: notes.trim() || null,
    }, "Baixa registrada.");
  };

  return (
    <Modal open onClose={onClose} title={`Baixa de ${item.nome}`}>
      <form className="space-y-3" onSubmit={save}>
        <Field label={`Quantidade (disponível: ${qty(stock)} ${unitOf(item)})`}>
          <input autoFocus className={inputClass} inputMode="decimal" value={quantity} onChange={(e) => setQuantity(e.target.value)} />
        </Field>
        <Field label="Motivo (opcional)"><input className={inputClass} placeholder="Ex.: perda, brinde avulso" value={notes} onChange={(e) => setNotes(e.target.value)} /></Field>
        <Btn type="submit" loading={busy} disabled={!(amount > 0 && amount <= stock)}>Dar baixa</Btn>
      </form>
    </Modal>
  );
}

export function KitModal({ parts, kits, onClose }: { parts: Part[]; kits: number; onClose: () => void }) {
  const [quantity, setQuantity] = useState("1");
  const [notes, setNotes] = useState("");
  const { busy, submit } = useSubmit(onClose);
  const amount = toNumber(quantity);
  const valid = Number.isInteger(amount) && amount >= 1 && amount <= kits;
  const cost = parts.reduce((s, p) => s + p.unitCost * p.perKit, 0) * (valid ? amount : 0);

  const save = (e: React.FormEvent) => {
    e.preventDefault();
    void submit("platform_inventory:consumeStock", {
      platform: INFRA_KEY, mode: "kit", quantidade: amount, observacoes: notes.trim() || null,
    }, "Kit montado e baixado do estoque.");
  };

  return (
    <Modal open onClose={onClose} title="Montar kit">
      <form className="space-y-3" onSubmit={save}>
        <Field label={`Quantos kits (máximo ${kits})`}>
          <input autoFocus className={inputClass} inputMode="numeric" value={quantity} onChange={(e) => setQuantity(e.target.value)} />
        </Field>
        <Field label="Para quem (opcional)"><input className={inputClass} placeholder="Ex.: nome do cliente" value={notes} onChange={(e) => setNotes(e.target.value)} /></Field>
        <ul className="space-y-1 text-sm">
          {parts.map((p) => (
            <li key={p.id} className="flex justify-between gap-3 border-t border-border pt-1">
              <span className="truncate">{p.item.nome}</span>
              <span className="shrink-0 tabular-nums">{qty(p.stock)} → {qty(p.stock - p.perKit * (valid ? amount : 0))} {unitOf(p.item)}</span>
            </li>
          ))}
        </ul>
        <p className="rounded-lg bg-muted p-2 text-xs">
          Custo desta saída: {money(cost)}. Excluir depois o lançamento não devolve o saldo das peças.
        </p>
        <Btn type="submit" loading={busy} disabled={!valid}>Montar e dar baixa</Btn>
      </form>
    </Modal>
  );
}
