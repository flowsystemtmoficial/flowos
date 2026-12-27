"use client";

import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toField, toNumber } from "@/lib/gestao/business";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Field, Modal, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { CATEGORIES, SAAS, idOf, platformsOf, type Cost } from "./model";
import { P } from "@/lib/gestao/product";

export type Domain = { _id?: string; id?: string; domain?: string; annualCost?: number };

/** Cria (custo sem id) ou edita um custo. */
export function CostModal({ cost, domains, onClose }: { cost: Cost; domains: Domain[]; onClose: () => void }) {
  const creating = !idOf(cost);
  const [f, setF] = useState({
    nome: cost.nome ?? "", valor: toField(cost.valor), recorrencia: cost.recorrencia ?? "mensal",
    categoria: CATEGORIES.includes(cost.categoria ?? "") ? cost.categoria! : "Outros",
    observacoes: cost.observacoes ?? "", ativo: cost.ativo !== false,
    domainId: String(cost.domain_id ?? cost.domainId ?? "").trim(), domainName: (cost.domain_name ?? cost.domainName ?? "").trim(),
  });
  const [platforms, setPlatforms] = useState(() => platformsOf(cost));
  const { busy, run } = useAction();
  const set = (patch: Partial<typeof f>) => setF((old) => ({ ...old, ...patch }));

  const options: Record<string, string> = {};
  for (const d of domains) {
    if (idOf(d)) options[idOf(d)] = `${d.domain ?? "-"}${d.annualCost ? ` (${money(d.annualCost)}/ano)` : ""}`;
  }
  if (f.domainId && !options[f.domainId]) options[f.domainId] = f.domainName || f.domainId;

  const pickDomain = (id: string) => {
    const d = domains.find((x) => idOf(x) === id);
    if (!id || !d) return set({ domainId: id, domainName: "" });
    const name = d.domain ?? "";
    set({
      domainId: id, domainName: name, categoria: "Domínio / SSL", recorrencia: "anual",
      nome: !f.nome.trim() || f.nome.startsWith("Domínio ") ? `Domínio ${name}` : f.nome,
      valor: d.annualCost && !f.valor.trim() ? toField(d.annualCost) : f.valor,
    });
  };

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await run(async () => {
      await mutate(creating ? "platform_costs:create" : "platform_costs:update", {
        ...(creating ? {} : { costId: idOf(cost) }),
        platform: platforms[0], platforms, nome: f.nome.trim(), categoria: f.categoria, valor: toNumber(f.valor),
        recorrencia: f.recorrencia, ativo: f.ativo, observacoes: f.observacoes.trim(),
        domainId: f.domainId || null, domainName: f.domainName || null,
      });
      return true;
    }, "Custo salvo.");
    if (ok) onClose();
  };

  return (
    <Modal open onClose={onClose} title={`${creating ? "Novo" : "Editar"} custo · ${P.name}`} wide>
      <form className="space-y-3" onSubmit={save}>
        {Object.keys(options).length > 0 && (
          <Field label="Conectar Domínio (opcional)">
            <Select placeholder="Nenhum domínio conectado" options={options} value={f.domainId} onChange={(e) => pickDomain(e.target.value)} />
          </Field>
        )}
        <Field label="Descrição do custo *">
          <input className={inputClass} required placeholder="Ex: VPS Contabo, API Gemini, Domínio .com.br" value={f.nome} onChange={(e) => set({ nome: e.target.value })} />
        </Field>
        <div className="grid gap-3 sm:grid-cols-2">
          <Field label="Valor (R$) *"><input className={inputClass} required inputMode="decimal" placeholder="0,00" value={f.valor} onChange={(e) => set({ valor: e.target.value })} /></Field>
          <Field label="Recorrência">
            <Select options={{ mensal: "Mensal", anual: "Anual", unico: "Único / Setup" }} value={f.recorrencia} onChange={(e) => set({ recorrencia: e.target.value })} />
          </Field>
        </div>
        <Field label="Categoria">
          <Select options={Object.fromEntries(CATEGORIES.map((c) => [c, c]))} value={f.categoria} onChange={(e) => set({ categoria: e.target.value })} />
        </Field>
        <Field label="Observações (opcional)"><textarea className={inputClass} rows={2} value={f.observacoes} onChange={(e) => set({ observacoes: e.target.value })} /></Field>
        <div>
          <div className="mb-1 text-xs font-medium text-muted-foreground">SaaS que dividem este custo ({platforms.length})</div>
          <div className="flex flex-wrap gap-2">
            {Object.entries(SAAS).map(([slug, label]) => {
              const on = platforms.includes(slug);
              return (
                <button key={slug} type="button" aria-pressed={on}
                  onClick={() => setPlatforms(on ? (platforms.length > 1 ? platforms.filter((p) => p !== slug) : platforms) : [...platforms, slug])}
                  className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs", on ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground")}>
                  {label}
                </button>
              );
            })}
          </div>
          {platforms.length > 1 && <p className="mt-1 text-xs text-primary">Rateio automático entre {platforms.length} SaaS (valor ÷ {platforms.length} para cada um).</p>}
        </div>
        <label className="flex cursor-pointer items-center gap-2 text-sm">
          <input type="checkbox" className="size-4" checked={f.ativo} onChange={(e) => set({ ativo: e.target.checked })} /> Custo ativo
        </label>
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}
