"use client";

// Cadastro de custo em cartão: um passo por vez, gravando direto, sem passar pela IA.
import { useQuery } from "@tanstack/react-query";
import { ArrowLeft, CheckCircle2, X } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { currentNiche, nichesOf, saveNiche, toNumber, useWorkspace } from "@/lib/gestao/business";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { money } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, inputClass } from "@/components/imobgrowth/app/ui";
import { CATEGORIES, SAAS } from "../CostsScreen";
import { CATEGORIES as NICHE_CATEGORIES } from "../NicheEconomics";

type Kind = "operacao" | "cliente";
type Step = "tipo" | "nome" | "valor" | "recorrencia" | "categoria" | "extras" | "nicho" | "resumo";
type Cost = { nome?: string; valor?: number | string; recorrencia?: string; ativo?: boolean; platform?: string; platforms?: string[] };

const STEPS: Record<Kind, Step[]> = {
  operacao: ["tipo", "nome", "valor", "recorrencia", "categoria", "extras", "resumo"],
  cliente: ["tipo", "nome", "valor", "recorrencia", "categoria", "nicho", "resumo"],
};
const RECURRENCE: Record<Kind, Record<string, string>> = {
  operacao: { mensal: "Mensal", anual: "Anual", unico: "Único / Setup" },
  cliente: { mensal: "Mensal", unico: "Único" },
};
const QUESTION: Record<Step, string> = {
  tipo: "Que tipo de custo é?",
  nome: "Como ele se chama?",
  valor: "Quanto custa? (R$)",
  recorrencia: "Com que frequência?",
  categoria: "Em qual categoria?",
  extras: "Divide com outro SaaS? Alguma observação?",
  nicho: "Para qual nicho?",
  resumo: "Confira antes de gravar",
};
const EMPTY = { name: "", value: "", recurrence: "mensal", category: "", platforms: [] as string[], notes: "", niche: "" };

const chip = (on: boolean) =>
  cn("cursor-pointer rounded-full border px-3 py-1.5 text-xs transition disabled:cursor-default disabled:opacity-50",
    on ? "border-primary bg-primary/15 font-semibold" : "border-border hover:border-primary/60 hover:bg-primary/10");

/** Quanto o custo pesa por mês no OPEX, já com o rateio. */
const monthlyOf = (value: number, recurrence: string, platforms: number) =>
  recurrence === "unico" ? 0 : value / platforms / (recurrence === "anual" ? 12 : 1);

export function CostWizard({ onClose }: { onClose: () => void }) {
  const [kind, setKind] = useState<Kind>("operacao");
  const [index, setIndex] = useState(0);
  const [d, setD] = useState(EMPTY);
  const [saved, setSaved] = useState("");
  const set = (patch: Partial<typeof EMPTY>) => setD((old) => ({ ...old, ...patch }));
  const { busy, run } = useAction();
  const ws = useWorkspace();
  const costs = useQuery({
    queryKey: ["platform_costs", INFRA_KEY],
    queryFn: async () => (await query<Cost[]>("platform_costs:list", { platform: INFRA_KEY })) ?? [],
  });

  const market = ws.data?.market;
  const niches = nichesOf(market).filter((n) => n.status !== "arquivado");
  const niche = niches.find((n) => n.name === d.niche) ?? currentNiche(niches);
  const steps = STEPS[kind];
  const step = steps[index];
  const value = toNumber(d.value);
  const platforms = [INFRA_KEY, ...d.platforms];
  const name = d.name.trim();
  const duplicate = !!name && (kind === "operacao"
    ? (costs.data ?? []).some((c) => c.nome?.trim().toLowerCase() === name.toLowerCase())
    : (niche?.costs ?? []).some((c) => c.name?.trim().toLowerCase() === name.toLowerCase()));
  const monthlyNow = (costs.data ?? []).filter((c) => c.ativo !== false).reduce((sum, c) => {
    const split = new Set([c.platform, ...(c.platforms ?? [])].map((p) => (p ?? "").trim().toLowerCase()).filter(Boolean)).size || 1;
    return sum + monthlyOf(toNumber(c.valor), c.recorrencia ?? "mensal", split);
  }, 0);

  const next = () => setIndex((i) => i + 1);
  const pickKind = (k: Kind) => {
    setKind(k);
    set({ category: "", recurrence: "mensal" });
    next();
  };

  const save = async () => {
    const ok = await run(async () => {
      if (kind === "operacao") {
        await mutate("platform_costs:create", {
          platform: INFRA_KEY, platforms, nome: name, valor: value, recorrencia: d.recurrence,
          categoria: d.category, observacoes: d.notes.trim() || null,
        });
      } else {
        if (!market || !niche) throw new Error("Nenhum nicho disponível.");
        const item = { id: String(Date.now()), name, category: d.category, amount: value, recurrence: d.recurrence };
        await saveNiche(market, niche, { costs: [...(niche.costs ?? []), item] });
      }
      return true;
    });
    if (ok) setSaved(`${name} · ${money(value)}${kind === "cliente" ? ` por cliente de ${niche?.name}` : ""}`);
  };

  const again = () => {
    setSaved("");
    setD(EMPTY);
    setIndex(0);
  };

  if (saved) {
    return (
      <div className="space-y-2 rounded-2xl border border-emerald-500/40 bg-emerald-500/10 p-3">
        <p className="flex items-center gap-2 text-sm font-semibold"><CheckCircle2 className="size-4 text-emerald-500" />Custo gravado</p>
        <p className="text-sm">{saved}</p>
        <div className="flex flex-wrap items-center gap-2">
          <button type="button" className={chip(false)} onClick={again}>Cadastrar outro</button>
          <Link href="/gestao/financeiro" className={chip(false)}>Ver em Custos</Link>
          <button type="button" className={chip(false)} onClick={onClose}>Fechar</button>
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
        <p className="flex-1 text-xs font-semibold text-muted-foreground">Novo custo · {index + 1} de {steps.length}</p>
        <button type="button" aria-label="Cancelar cadastro" className="cursor-pointer rounded-lg p-1 hover:bg-muted" onClick={onClose}>
          <X className="size-4" />
        </button>
      </div>
      <div className="h-1 overflow-hidden rounded-full bg-muted">
        <div className="h-full rounded-full bg-primary transition-all" style={{ width: `${((index + 1) / steps.length) * 100}%` }} />
      </div>
      <p className="text-sm font-bold">{QUESTION[step]}</p>

      {step === "tipo" && (
        <div className="grid gap-2">
          <button type="button" className="cursor-pointer rounded-xl border border-border p-3 text-left hover:border-primary/60 hover:bg-primary/10" onClick={() => pickKind("operacao")}>
            <b className="block text-sm">Custo da operação</b>
            <span className="text-xs text-muted-foreground">VPS, APIs, domínio, ferramentas. Entra no custo mensal.</span>
          </button>
          <button type="button" disabled={!niches.length} className="cursor-pointer rounded-xl border border-border p-3 text-left hover:border-primary/60 hover:bg-primary/10 disabled:cursor-default disabled:opacity-50" onClick={() => pickKind("cliente")}>
            <b className="block text-sm">Custo por cliente do nicho</b>
            <span className="text-xs text-muted-foreground">{niches.length ? "Equipe, estrutura, atendimento. Fica fora do custo mensal." : "Crie um nicho para usar esta opção."}</span>
          </button>
        </div>
      )}

      {(step === "nome" || step === "valor") && (
        <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); if (step === "nome" ? name : value > 0) next(); }}>
          <input key={step} autoFocus className={inputClass} maxLength={120} inputMode={step === "valor" ? "decimal" : undefined}
            aria-label={QUESTION[step]} placeholder={step === "nome" ? "Ex.: VPS Contabo" : "0,00"}
            value={step === "nome" ? d.name : d.value} onChange={(e) => set(step === "nome" ? { name: e.target.value } : { value: e.target.value })} />
          <Btn type="submit" disabled={step === "nome" ? !name : !(value > 0)}>Avançar</Btn>
        </form>
      )}
      {step === "nome" && duplicate && <p className="text-xs text-amber-500">Já existe um custo com esse nome.</p>}

      {(step === "recorrencia" || step === "categoria") && (
        <div className="flex flex-wrap gap-2">
          {(step === "recorrencia"
            ? Object.entries(RECURRENCE[kind])
            : (kind === "operacao" ? CATEGORIES : NICHE_CATEGORIES).map((c) => [c, c])
          ).map(([key, label]) => (
            <button key={key} type="button" className={chip(key === (step === "recorrencia" ? d.recurrence : d.category))}
              onClick={() => { set(step === "recorrencia" ? { recurrence: key } : { category: key }); next(); }}>
              {label}
            </button>
          ))}
        </div>
      )}

      {step === "extras" && (
        <div className="space-y-2">
          <div className="no-scrollbar flex max-h-32 flex-wrap gap-2 overflow-y-auto">
            {Object.entries(SAAS).filter(([slug]) => slug !== INFRA_KEY).map(([slug, label]) => {
              const on = d.platforms.includes(slug);
              return (
                <button key={slug} type="button" aria-pressed={on} className={chip(on)}
                  onClick={() => set({ platforms: on ? d.platforms.filter((p) => p !== slug) : [...d.platforms, slug] })}>
                  {label}
                </button>
              );
            })}
          </div>
          <textarea className={inputClass} rows={2} maxLength={500} placeholder="Observações (opcional)" aria-label="Observações" value={d.notes} onChange={(e) => set({ notes: e.target.value })} />
          <Btn onClick={next}>{d.platforms.length || d.notes.trim() ? "Avançar" : "Pular"}</Btn>
        </div>
      )}

      {step === "nicho" && (
        <div className="flex flex-wrap gap-2">
          {niches.map((n) => (
            <button key={n.id ?? n.name} type="button" className={chip(n === niche)} onClick={() => { set({ niche: n.name ?? "" }); next(); }}>
              {n.name}{n === currentNiche(niches) ? " · em foco" : ""}
            </button>
          ))}
        </div>
      )}

      {step === "resumo" && (
        <div className="space-y-2">
          <dl className="grid grid-cols-[auto_minmax(0,1fr)] gap-x-3 gap-y-1 text-sm">
            {[
              ["Tipo", kind === "operacao" ? "Operação" : `Por cliente · ${niche?.name ?? "-"}`],
              ["Nome", name],
              ["Valor", `${money(value)} · ${RECURRENCE[kind][d.recurrence]}`],
              ["Categoria", d.category],
              ...(d.platforms.length ? [["Rateio", platforms.map((p) => SAAS[p] ?? p).join(", ")]] : []),
              ...(d.notes.trim() ? [["Obs.", d.notes.trim()]] : []),
            ].map(([label, text]) => (
              <div key={label} className="contents">
                <dt className="text-muted-foreground">{label}</dt>
                <dd className="break-words font-medium">{text}</dd>
              </div>
            ))}
          </dl>
          {kind === "operacao" && costs.data && (
            <p className="rounded-lg bg-muted p-2 text-xs">
              Custo mensal: {money(monthlyNow)} → <b>{money(monthlyNow + monthlyOf(value, d.recurrence, platforms.length))}</b>
            </p>
          )}
          {duplicate && <p className="text-xs text-amber-500">Já existe um custo com o nome “{name}”. Volte e troque, ou confirme para criar mesmo assim.</p>}
          <Btn className="w-full" loading={busy} onClick={() => void save()}>Confirmar e gravar</Btn>
        </div>
      )}
    </div>
  );
}
