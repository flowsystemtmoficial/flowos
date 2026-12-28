"use client";

// Lançamento de compra em cartão: um passo por vez, gravando direto em Investimentos, sem passar pela IA.
import { ArrowLeft, CheckCircle2, X } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toNumber } from "@/lib/gestao/business";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Field, inputClass } from "@/components/imobgrowth/app/ui";
import { SAAS } from "../costs/model";
import { SaasChips } from "../costs/SaasChips";

const STEPS = ["tipo", "nome", "valor", "extras", "resumo"] as const;
const QUESTION: Record<(typeof STEPS)[number], string> = {
  tipo: "O que você comprou?",
  nome: "Como se chama?",
  valor: "Quanto custou no total? (R$)",
  extras: "Quer detalhar?",
  resumo: "Confira antes de gravar",
};
/** O servidor só conhece `investimento` e `compra`. */
const TYPES = {
  investimento: ["Equipamento", "Computador, celular, móvel. Bem que fica com você."],
  compra: ["Material", "Impressos, brindes, itens de consumo."],
} as const;

// Data local (AAAA-MM-DD): à noite o toISOString já seria o dia seguinte.
const today = () => new Date().toLocaleDateString("en-CA");
const empty = () => ({ type: "investimento" as keyof typeof TYPES, name: "", total: "", quantity: "1", date: today(), supplier: "", link: "", notes: "", platforms: [INFRA_KEY] });

const chip = "cursor-pointer rounded-full border border-border px-3 py-1.5 text-xs transition hover:border-primary/60 hover:bg-primary/10";

export function PurchaseWizard({ onClose }: { onClose: () => void }) {
  const [index, setIndex] = useState(0);
  const [d, setD] = useState(empty);
  const [saved, setSaved] = useState("");
  const set = (patch: Partial<ReturnType<typeof empty>>) => setD((old) => ({ ...old, ...patch }));
  const { busy, run } = useAction();

  const step = STEPS[index];
  const total = toNumber(d.total);
  const quantity = toNumber(d.quantity) || 1;
  const name = d.name.trim();
  const next = () => setIndex((i) => i + 1);

  const save = async () => {
    const ok = await run(async () => {
      await mutate("platform_inventory:registerPurchase", {
        platform: INFRA_KEY, platforms: d.platforms, tipo: d.type, nome: name, valorTotal: total, quantidade: quantity, dataCompra: d.date,
        fornecedor: d.supplier.trim() || null, linkProduto: d.link.trim() || null, observacoes: d.notes.trim() || null,
      });
      return true;
    });
    if (ok) setSaved(`${name} · ${money(total)}`);
  };

  if (saved) {
    return (
      <div className="space-y-2 rounded-2xl border border-emerald-500/40 bg-emerald-500/10 p-3">
        <p className="flex items-center gap-2 text-sm font-semibold"><CheckCircle2 className="size-4 text-emerald-500" />Compra lançada</p>
        <p className="text-sm">{saved}</p>
        <div className="flex flex-wrap items-center gap-2">
          <button type="button" className={chip} onClick={() => { setSaved(""); setD(empty()); setIndex(0); }}>Lançar outra</button>
          <Link href="/gestao/financeiro/investimentos" className={chip}>Ver em Investimentos</Link>
          <button type="button" className={chip} onClick={onClose}>Fechar</button>
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-3 rounded-2xl border border-primary/40 bg-card p-3">
      <div className="flex items-center gap-2">
        {index > 0 && (
          <button type="button" aria-label="Voltar" className="cursor-pointer rounded-lg p-1 hover:bg-muted" onClick={() => setIndex(index - 1)}>
            <ArrowLeft className="size-4" />
          </button>
        )}
        <p className="flex-1 text-xs font-semibold text-muted-foreground">Nova compra · {index + 1} de {STEPS.length}</p>
        <button type="button" aria-label="Cancelar lançamento" className="cursor-pointer rounded-lg p-1 hover:bg-muted" onClick={onClose}>
          <X className="size-4" />
        </button>
      </div>
      <div className="h-1 overflow-hidden rounded-full bg-muted">
        <div className="h-full rounded-full bg-primary transition-all" style={{ width: `${((index + 1) / STEPS.length) * 100}%` }} />
      </div>
      <p className="text-sm font-bold">{QUESTION[step]}</p>

      {step === "tipo" && (
        <div className="grid gap-2">
          {(Object.keys(TYPES) as (keyof typeof TYPES)[]).map((key) => (
            <button key={key} type="button" className="cursor-pointer rounded-xl border border-border p-3 text-left hover:border-primary/60 hover:bg-primary/10"
              onClick={() => { set({ type: key }); next(); }}>
              <b className="block text-sm">{TYPES[key][0]}</b>
              <span className="text-xs text-muted-foreground">{TYPES[key][1]}</span>
            </button>
          ))}
        </div>
      )}

      {(step === "nome" || step === "valor") && (
        <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); if (step === "nome" ? name : total > 0) next(); }}>
          <input key={step} autoFocus className={inputClass} maxLength={120} inputMode={step === "valor" ? "decimal" : undefined}
            aria-label={QUESTION[step]} placeholder={step === "nome" ? "Ex.: Notebook Dell" : "0,00"}
            value={step === "nome" ? d.name : d.total} onChange={(e) => set(step === "nome" ? { name: e.target.value } : { total: e.target.value })} />
          <Btn type="submit" disabled={step === "nome" ? !name : !(total > 0)}>Avançar</Btn>
        </form>
      )}

      {step === "extras" && (
        <form className="space-y-2" onSubmit={(e) => { e.preventDefault(); next(); }}>
          <div className="grid grid-cols-2 gap-2">
            <Field label="Data da compra"><input type="date" className={inputClass} value={d.date} onChange={(e) => set({ date: e.target.value })} /></Field>
            <Field label="Quantidade"><input className={inputClass} inputMode="decimal" value={d.quantity} onChange={(e) => set({ quantity: e.target.value })} /></Field>
          </div>
          <input className={inputClass} maxLength={120} placeholder="Loja / fornecedor (opcional)" aria-label="Fornecedor" value={d.supplier} onChange={(e) => set({ supplier: e.target.value })} />
          <input className={inputClass} maxLength={500} placeholder="Link do produto (opcional)" aria-label="Link do produto" value={d.link} onChange={(e) => set({ link: e.target.value })} />
          <textarea className={inputClass} rows={2} maxLength={500} placeholder="Observações (opcional)" aria-label="Observações" value={d.notes} onChange={(e) => set({ notes: e.target.value })} />
          <div>
            <div className="mb-1 text-xs font-medium text-muted-foreground">Infras que dividem (partes iguais)</div>
            <SaasChips value={d.platforms} onChange={(platforms) => set({ platforms })} locked={INFRA_KEY} />
          </div>
          <Btn type="submit">Avançar</Btn>
        </form>
      )}

      {step === "resumo" && (
        <div className="space-y-2">
          <dl className="grid grid-cols-[auto_minmax(0,1fr)] gap-x-3 gap-y-1 text-sm">
            {[
              ["Tipo", TYPES[d.type][0]],
              ["Nome", name],
              ["Total", `${money(total)}${quantity !== 1 ? ` · ${quantity.toLocaleString("pt-BR")} un` : ""}`],
              ["Data", d.date.split("-").reverse().join("/") || "hoje"],
              ...(d.platforms.length > 1
                ? [["Rateio", `${d.platforms.map((p) => SAAS[p] ?? p).join(", ")} · ${money(total / d.platforms.length)} cada`]] : []),
              ...(d.supplier.trim() ? [["Loja", d.supplier.trim()]] : []),
              ...(d.link.trim() ? [["Link", d.link.trim()]] : []),
              ...(d.notes.trim() ? [["Obs.", d.notes.trim()]] : []),
            ].map(([label, text]) => (
              <div key={label} className="contents">
                <dt className="text-muted-foreground">{label}</dt>
                <dd className="break-words font-medium">{text}</dd>
              </div>
            ))}
          </dl>
          <p className="rounded-lg bg-muted p-2 text-xs">Entra no Total Investido. Não muda o custo mensal nem o estoque.</p>
          <Btn className="w-full" loading={busy} onClick={() => void save()}>Confirmar e gravar</Btn>
        </div>
      )}
    </div>
  );
}
