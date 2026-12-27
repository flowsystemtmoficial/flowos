"use client";

// Comando: em que estágio a BU está, quanto entra por mês e quanto falta para se pagar.
import { Pencil } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { BU_STAGES, type BuMetrics } from "@/lib/gestao/types";
import { cn } from "@/lib/utils";
import { Btn, Field, inputClass, Modal, Select } from "@/components/imobgrowth/app/ui";
import { brl, breakEven, plural } from "./rules";

const GRID = "linear-gradient(to right, color-mix(in oklab, var(--foreground) 7%, transparent) 1px, transparent 1px), linear-gradient(to bottom, color-mix(in oklab, var(--foreground) 7%, transparent) 1px, transparent 1px)";

export function Command({ m }: { m: BuMetrics }) {
  const k = m.kpis;
  const even = breakEven(k, m.ticketMedio);
  const stage = BU_STAGES[m.perfil.estagio] ? m.perfil.estagio : "ideia";

  return (
    <section className="relative overflow-hidden rounded-3xl border border-primary/30 bg-card p-5 md:p-8">
      <div aria-hidden className="absolute inset-0 [mask-image:radial-gradient(ellipse_at_top_left,black,transparent_75%)]" style={{ backgroundImage: GRID, backgroundSize: "32px 32px" }} />
      <div aria-hidden className="absolute -left-24 -top-24 size-80 rounded-full bg-primary/20 blur-3xl" />

      <div className="relative space-y-8">
        <StageTrack stage={stage} perfil={m.perfil} />

        <div className="grid items-end gap-6 lg:grid-cols-[auto_1fr] lg:gap-12">
          <div>
            <p className="text-[11px] font-bold uppercase tracking-[0.2em] text-muted-foreground">Receita recorrente mensal</p>
            <p className="mt-1 text-5xl font-black tabular-nums tracking-tight text-primary md:text-7xl">{brl(k.mrr)}</p>
          </div>

          <div className="space-y-3">
            <p className="text-xl font-semibold leading-snug md:text-2xl">
              {even.faltam === 0 ? (
                k.mrr > 0 ? <>A operação <span className="text-emerald-500">se paga</span>. Agora é crescer.</> : <>Sem custo e sem receita: <span className="text-primary">faça a primeira venda</span>.</>
              ) : even.faltam == null ? (
                <>Feche o <span className="text-amber-500">primeiro piloto com preço</span> para saber quantos clientes pagam a conta.</>
              ) : (
                <>{even.faltam === 1 ? "Falta" : "Faltam"} <span className="text-amber-500">{plural(even.faltam, "cliente", "clientes")}</span> para pagar os custos.</>
              )}
            </p>

            <div className="h-3 overflow-hidden rounded-full bg-muted" role="progressbar" aria-label="Receita em relação ao custo mensal" aria-valuenow={Math.round(even.pct)} aria-valuemin={0} aria-valuemax={100}>
              <motion.div className={cn("h-full rounded-full", even.pct >= 100 ? "bg-emerald-500" : "bg-gradient-to-r from-amber-500 to-primary")} initial={{ width: 0 }} animate={{ width: `${even.pct}%` }} transition={{ duration: 1, ease: "easeOut" }} />
            </div>

            <div className="flex flex-wrap justify-between gap-2 text-xs text-muted-foreground">
              <span>Equilíbrio: {brl(k.custoMensal)}/mês de custo</span>
              <span className={cn("font-bold", k.margemMensal < 0 ? "text-red-500" : "text-emerald-500")}>
                Margem {brl(k.margemMensal)}{k.margemPct == null ? "" : ` (${k.margemPct.toFixed(1)}%)`}
              </span>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}

function StageTrack({ stage, perfil }: { stage: string; perfil: BuMetrics["perfil"] }) {
  const { busy, run } = useAction();
  const [form, setForm] = useState<BuMetrics["perfil"] | null>(null);
  const keys = Object.keys(BU_STAGES);
  const at = keys.indexOf(stage);
  const edit = () => setForm({ ...perfil, estagio: stage });

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    const ok = await run(async () => {
      await mutate("alinhamento:saveBuProfile", { key: INFRA_KEY, responsible: form!.responsavel.trim(), stage: form!.estagio });
      return true;
    }, "Perfil da BU salvo.");
    if (ok) setForm(null);
  }

  return (
    <div className="flex flex-wrap items-center gap-3">
      <ol className="flex min-w-0 flex-1 items-center" aria-label="Estágio da operação">
        {keys.map((key, i) => (
          <li key={key} aria-current={i === at ? "step" : undefined} className={cn("flex items-center", i > 0 && "flex-1")}>
            {i > 0 && <span aria-hidden className={cn("mx-2 h-px flex-1", i <= at ? "bg-primary" : "bg-border")} />}
            <button type="button" onClick={edit} title="Editar responsável e estágio" className="flex cursor-pointer items-center gap-2">
              <span className="relative flex size-3 shrink-0">
                {i === at && <span className="absolute inset-0 animate-ping rounded-full bg-primary opacity-60 motion-reduce:hidden" />}
                <span className={cn("relative size-3 rounded-full border-2", i <= at ? "border-primary bg-primary" : "border-muted-foreground/50")} />
              </span>
              <span className={cn("text-xs font-bold uppercase tracking-wider", i === at ? "text-primary" : "hidden text-muted-foreground sm:inline")}>{BU_STAGES[key]}</span>
            </button>
          </li>
        ))}
      </ol>
      <Btn variant="ghost" className="py-1.5 text-xs" onClick={edit}>
        <Pencil className="size-3.5" /> {perfil.responsavel || "Definir responsável"}
      </Btn>

      <Modal open={!!form} onClose={() => setForm(null)} title="Responsável e estágio">
        {form && (
          <form onSubmit={submit} className="space-y-3">
            <Field label="Responsável">
              <input className={inputClass} maxLength={120} value={form.responsavel} onChange={(e) => setForm({ ...form, responsavel: e.target.value })} />
            </Field>
            <Field label="Estágio">
              <Select options={BU_STAGES} value={form.estagio} onChange={(e) => setForm({ ...form, estagio: e.target.value })} />
            </Field>
            <Btn type="submit" loading={busy} className="w-full">Salvar</Btn>
          </form>
        )}
      </Modal>
    </div>
  );
}
