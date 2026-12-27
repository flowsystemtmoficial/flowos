"use client";

// "A conta" e "Custos" do nicho em foco (Precificação e Financeiro › Custos).
import { useState } from "react";
import { useAction } from "@/lib/imob-app/queries";
import { costsTotal, saveNiche, toField, toNumber, type CostItem, type Market, type Niche } from "@/lib/gestao/business";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, Field, Modal, Select, inputClass } from "@/components/imobgrowth/app/ui";

export const CATEGORIES = ["Equipe", "Aluguel / estrutura", "Equipamentos", "Marketing", "Outros"];

export function account(n: Niche | undefined) {
  const a = n?.account ?? {};
  const opportunities = Math.max(0, toNumber(a.monthly_opportunities));
  const conversion = Math.max(0, toNumber(a.conversion_improvement_percent));
  const margin = Math.max(0, toNumber(a.contribution_margin_per_sale));
  const sales = (opportunities * conversion) / 100;
  return { opportunities, conversion, margin, sales, gain: sales * margin };
}

export function NicheCosts({ market, niche }: { market: Market; niche: Niche }) {
  const [editing, setEditing] = useState(false);
  const items = niche.costs ?? [];
  return (
    <Card className="space-y-2">
      <div className="flex items-start justify-between gap-2">
        <div>
          <h3 className="font-bold">Custos · {niche.name}</h3>
          <p className="text-xs text-muted-foreground">Quanto custa atender cada cliente deste nicho. Não entra no custo mensal (OPEX) nem na margem.</p>
        </div>
        <Btn variant="ghost" onClick={() => setEditing(true)}>Editar</Btn>
      </div>
      {items.length === 0 ? (
        <p className="text-sm text-muted-foreground">Nenhum custo cadastrado.</p>
      ) : (
        <>
          <p className="text-sm font-bold">
            Mensal por cliente {money(costsTotal(niche, true))} · Único por cliente {money(costsTotal(niche, false))}
          </p>
          {items.map((c, i) => (
            <div key={c.id ?? i} className="flex justify-between gap-2 text-sm">
              <span className="truncate">{c.name || c.category} · {c.category}</span>
              <b className="shrink-0">{money(toNumber(c.amount))}{c.recurrence === "unico" ? " único" : "/mês"}</b>
            </div>
          ))}
        </>
      )}
      {editing && <CostsModal market={market} niche={niche} onClose={() => setEditing(false)} />}
    </Card>
  );
}

export function CostsModal({ market, niche, onClose }: { market: Market; niche: Niche; onClose: () => void }) {
  const [items, setItems] = useState(() => (niche.costs ?? []).map((c, i) => ({ ...c, id: c.id ?? String(i), amount: toField(c.amount) })));
  const { busy, run } = useAction();
  const patch = (id: string, change: Partial<(typeof items)[number]>) => setItems((list) => list.map((c) => (c.id === id ? { ...c, ...change } : c)));
  const save = async () => {
    const costs = items
      .filter((c) => c.name?.trim() || toNumber(c.amount))
      .map((c) => ({ ...c, name: c.name?.trim() ?? "", category: c.category || "Outros", amount: toNumber(c.amount), recurrence: c.recurrence === "unico" ? "unico" : "mensal" }));
    if (await run(async () => (await saveNiche(market, niche, { costs }), true), "Custos salvos.")) onClose();
  };
  return (
    <Modal open onClose={onClose} title={`Custos · ${niche.name}`} wide>
      <div className="space-y-2">
        {items.map((c) => (
          <div key={c.id} className="grid grid-cols-2 gap-2 sm:grid-cols-[1fr_10rem_7rem_7rem_auto]">
            <input className={inputClass} aria-label="Nome" placeholder="Nome" value={c.name ?? ""} onChange={(e) => patch(c.id, { name: e.target.value })} />
            <Select aria-label="Categoria" options={Object.fromEntries([...new Set([...CATEGORIES, c.category || "Outros"])].map((v) => [v, v]))}
              value={c.category || "Outros"} onChange={(e) => patch(c.id, { category: e.target.value })} />
            <input className={inputClass} aria-label="Valor" placeholder="R$" inputMode="decimal" value={c.amount} onChange={(e) => patch(c.id, { amount: e.target.value })} />
            <Select aria-label="Recorrência" options={{ mensal: "Mensal", unico: "Único" }} value={c.recurrence === "unico" ? "unico" : "mensal"} onChange={(e) => patch(c.id, { recurrence: e.target.value })} />
            <Btn variant="danger" onClick={() => setItems((list) => list.filter((x) => x.id !== c.id))}>Remover</Btn>
          </div>
        ))}
        <div className="flex justify-between gap-2">
          <Btn variant="ghost" onClick={() => setItems((list) => [...list, { id: String(Date.now()), name: "", category: "Outros", amount: "", recurrence: "mensal" }])}>Adicionar item</Btn>
          <Btn loading={busy} onClick={() => void save()}>Salvar</Btn>
        </div>
      </div>
    </Modal>
  );
}

export function NicheAccount({ market, niche }: { market: Market; niche: Niche }) {
  const [editing, setEditing] = useState(false);
  const a = account(niche);
  const text = (k: string) => String(niche.account?.[k] ?? "");
  const empty = !a.opportunities && !a.conversion && !a.margin;
  return (
    <Card className="space-y-2">
      <div className="flex items-start justify-between gap-2">
        <div>
          <h3 className="font-bold">A conta</h3>
          <p className="text-xs text-muted-foreground">Ganho mensal que a infraestrutura gera</p>
        </div>
        <Btn variant="ghost" onClick={() => setEditing(true)}>Editar</Btn>
      </div>
      {empty ? (
        <p className="text-sm text-muted-foreground">A conta ainda não foi feita.</p>
      ) : (
        <div className="space-y-1 text-sm">
          <p>Oportunidades/mês: <b>{a.opportunities}</b> · Melhora na conversão: <b>{a.conversion}%</b> · Margem por venda: <b>{money(a.margin)}</b></p>
          <p>Vendas a mais/mês: <b>{a.sales.toLocaleString("pt-BR", { maximumFractionDigits: 1 })}</b> · Contribuição a mais/mês: <b className="text-emerald-500">{money(a.gain)}</b></p>
          {text("implementation_description") && <p className="text-muted-foreground">Implantação: {text("implementation_description")}</p>}
          {text("recurrence_description") && <p className="text-muted-foreground">Recorrência: {text("recurrence_description")}</p>}
        </div>
      )}
      {editing && <AccountModal market={market} niche={niche} onClose={() => setEditing(false)} />}
    </Card>
  );
}

function AccountModal({ market, niche, onClose }: { market: Market; niche: Niche; onClose: () => void }) {
  const a = account(niche);
  const [f, setF] = useState(() => [
    toField(a.opportunities), toField(a.conversion), toField(a.margin),
    String(niche.account?.implementation_description ?? ""), String(niche.account?.recurrence_description ?? ""),
  ]);
  const { busy, run } = useAction();
  const save = async () => {
    const next = {
      ...niche.account,
      monthly_opportunities: toNumber(f[0]), conversion_improvement_percent: toNumber(f[1]), contribution_margin_per_sale: toNumber(f[2]),
      implementation_description: f[3].trim(), recurrence_description: f[4].trim(),
    };
    if (await run(async () => (await saveNiche(market, niche, { account: next }), true), "Conta salva.")) onClose();
  };
  const labels = ["Oportunidades por mês", "Melhora na conversão (%)", "Margem por venda (R$)", "Implantação", "Recorrência"];
  return (
    <Modal open onClose={onClose} title={`A conta · ${niche.name}`}>
      <div className="space-y-3">
        {labels.map((label, i) => (
          <Field key={label} label={label}>
            {i < 3
              ? <input className={inputClass} inputMode="decimal" value={f[i]} onChange={(e) => setF(f.map((v, j) => (j === i ? e.target.value : v)))} />
              : <textarea className={inputClass} rows={2} value={f[i]} onChange={(e) => setF(f.map((v, j) => (j === i ? e.target.value : v)))} />}
          </Field>
        ))}
        <Btn loading={busy} onClick={() => void save()}>Salvar</Btn>
      </div>
    </Modal>
  );
}
