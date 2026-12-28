"use client";

// Correção de um lançamento. Baixas não são editadas (o servidor recusa).
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toField, toNumber } from "@/lib/gestao/business";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { Btn, Field, Modal, inputClass } from "@/components/imobgrowth/app/ui";
import { SaasChips } from "../costs/SaasChips";
import { KINDS, dayOf, kindOf, type Investment } from "./model";

export function EditModal({ inv, onClose }: { inv: Investment; onClose: () => void }) {
  const [f, setF] = useState({
    tipo: kindOf(inv) as string, nome: inv.nome ?? "", valorTotal: toField(inv.valorTotal), quantidade: toField(inv.quantidade) || "1",
    dataCompra: dayOf(inv), fornecedor: inv.fornecedor ?? "", linkProduto: inv.linkProduto ?? "", observacoes: inv.observacoes ?? "",
  });
  const set = (patch: Partial<typeof f>) => setF((old) => ({ ...old, ...patch }));
  const { busy, run } = useAction();
  const linked = Boolean(inv.itemNome);
  const [platforms, setPlatforms] = useState(() => (inv.platforms?.length ? inv.platforms : [INFRA_KEY]));
  // Ligado ao estoque, a infra do insumo (a primeira da lista) não sai.
  const [locked] = useState(() => (linked ? platforms[0] : undefined));

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await run(async () => {
      await mutate("platform_inventory:updateInvestment", {
        ...f, platforms, investmentId: String(inv._id ?? inv.id ?? ""), valorTotal: toNumber(f.valorTotal), quantidade: toNumber(f.quantidade) || 1,
      });
      return true;
    }, "Lançamento atualizado.");
    if (ok) onClose();
  };

  return (
    <Modal open onClose={onClose} title="Editar lançamento" wide>
      <form className="space-y-3" onSubmit={save}>
        <Field label="Nome *">
          <input className={inputClass} required value={f.nome} onChange={(e) => set({ nome: e.target.value })} />
        </Field>
        <Field label={linked ? "Tipo (fixo: ligado ao estoque)" : "Tipo"}>
          <select className={inputClass} disabled={linked} value={f.tipo} onChange={(e) => set({ tipo: e.target.value })}>
            <option value="investimento">{KINDS.investimento.label}</option>
            <option value="compra">{KINDS.compra.label}</option>
          </select>
        </Field>
        <div className="grid gap-3 sm:grid-cols-3">
          <Field label="Valor total (R$)">
            <input className={inputClass} inputMode="decimal" value={f.valorTotal} onChange={(e) => set({ valorTotal: e.target.value })} />
          </Field>
          <Field label="Quantidade">
            <input className={inputClass} inputMode="decimal" value={f.quantidade} onChange={(e) => set({ quantidade: e.target.value })} />
          </Field>
          <Field label="Data da compra">
            <input type="date" className={inputClass} value={f.dataCompra} onChange={(e) => set({ dataCompra: e.target.value })} />
          </Field>
        </div>
        <Field label="Loja / fornecedor">
          <input className={inputClass} value={f.fornecedor} onChange={(e) => set({ fornecedor: e.target.value })} />
        </Field>
        <Field label="Link do produto">
          <input className={inputClass} value={f.linkProduto} onChange={(e) => set({ linkProduto: e.target.value })} />
        </Field>
        <Field label="Observações">
          <textarea className={inputClass} rows={2} value={f.observacoes} onChange={(e) => set({ observacoes: e.target.value })} />
        </Field>
        <div>
          <div className="mb-1 text-xs font-medium text-muted-foreground">Infras que dividem este lançamento ({platforms.length})</div>
          <SaasChips value={platforms} onChange={setPlatforms} locked={locked} />
          {platforms.length > 1 && <p className="mt-1 text-xs text-primary">Cada infra conta {money(toNumber(f.valorTotal) / platforms.length)}.</p>}
        </div>
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}
