"use client";

// Peças da "Sala de Guerra" (tela de Estratégia): norte do ano, escalada, trilha, mapa de batalha e foco do trimestre.
import { ChevronRight, Flag, Pencil, Rocket, Target, TrendingUp, type LucideIcon } from "lucide-react";
import Link from "next/link";
import { str, texts, type Obj } from "@/lib/imob-gestao/mapping";
import { cn } from "@/lib/utils";
import { Btn } from "../app/ui";

export const QUARTERS = [1, 2, 3, 4];
const MONTHS = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"];

const KINDS: Record<string, { icon: LucideIcon; text: string; badge: string; border: string }> = {
  objetivos: { icon: Target, text: "text-violet-500", badge: "bg-violet-500/15 text-violet-500", border: "border-t-violet-500" },
  metas: { icon: TrendingUp, text: "text-amber-500", badge: "bg-amber-500/15 text-amber-500", border: "border-t-amber-500" },
  projetos: { icon: Rocket, text: "text-emerald-500", badge: "bg-emerald-500/15 text-emerald-500", border: "border-t-emerald-500" },
};

type Targets = [string, string][];
type Phase = "passado" | "agora" | "futuro";
const PHASE_LABEL: Record<Phase, string> = { passado: "Encerrado", agora: "Agora", futuro: "A seguir" };

const phaseOf = (ano: number, q: number): Phase => {
  const now = new Date();
  if (now >= new Date(ano, q * 3, 1)) return "passado";
  return now >= new Date(ano, (q - 1) * 3, 1) ? "agora" : "futuro";
};

const items = (temas: Obj, kind: string, q: number) => texts(temas[`${kind}_q${q}`]);

/** Destaca os números da meta: R$, percentuais e quantidades. */
function Highlight({ text }: { text: string }) {
  const parts = text.split(/(R\$\s?\d+(?:[.,]\d+)*|\d+(?:[.,]\d+)*%?)/);
  return <>{parts.map((p, i) => (i % 2 ? <strong key={i} className="font-extrabold tabular-nums text-amber-500">{p}</strong> : p))}</>;
}

function List({ list, kind }: { list: string[]; kind: string }) {
  if (!list.length) return <p className="text-sm text-muted-foreground">—</p>;
  return (
    <ol className="space-y-2">
      {list.map((item, i) => (
        <li key={i} className="flex gap-2 text-sm leading-snug">
          <span className={cn("flex size-5 shrink-0 items-center justify-center rounded-md text-[11px] font-bold", KINDS[kind].badge)}>{i + 1}</span>
          <span className="min-w-0 break-words">{kind === "metas" ? <Highlight text={item} /> : item}</span>
        </li>
      ))}
    </ol>
  );
}

function KindTitle({ kind, label }: { kind: string; label: string }) {
  const Icon = KINDS[kind].icon;
  return (
    <p className={cn("flex items-center gap-1.5 text-[11px] font-bold uppercase tracking-wider", KINDS[kind].text)}>
      <Icon className="size-3.5" aria-hidden />{label}
    </p>
  );
}

const EditButton = ({ label, onClick }: { label: string; onClick: () => void }) => (
  <button type="button" aria-label={label} title={label} onClick={onClick}
    className="shrink-0 cursor-pointer rounded-lg border border-border p-1.5 text-muted-foreground transition hover:border-violet-500/60 hover:text-foreground">
    <Pencil className="size-3.5" />
  </button>
);

/** Em que ponto do calendário o ano está. */
function clockOf(ano: number) {
  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
  const start = new Date(ano, 0, 1).getTime(), end = new Date(ano + 1, 0, 1).getTime();
  const days = (ms: number) => Math.round(ms / 86_400_000);
  if (today < start) {
    const left = days(start - today);
    return { big: String(left), label: left === 1 ? "dia para começar" : "dias para começar", pct: 0 };
  }
  if (today >= end) return { big: String(ano), label: "ano encerrado", pct: 100 };
  const day = days(today - start) + 1, total = days(end - start);
  return { big: String(day), label: `dia de ${total}`, pct: Math.round((day / total) * 100) };
}

export function YearNorth({ ano, palavra, temas, targets, onEdit }: { ano: number; palavra: string; temas: Obj; targets: Targets; onEdit: () => void }) {
  const clock = clockOf(ano);
  const planned = QUARTERS.filter((q) => str(temas[String(q)]) || targets.some(([k]) => items(temas, k, q).length)).length;
  return (
    <div className="relative overflow-hidden rounded-2xl border border-violet-500/30 bg-gradient-to-br from-violet-600/25 via-card to-card p-5 md:p-7">
      <div aria-hidden className="pointer-events-none absolute -right-16 -top-24 size-72 rounded-full bg-violet-500/20 blur-3xl" />
      <div className="relative flex flex-col gap-6 md:flex-row md:items-stretch md:justify-between">
        <div className="min-w-0 space-y-3">
          <p className="flex items-center gap-2 text-[11px] font-bold uppercase tracking-[0.2em] text-violet-500">
            <Flag className="size-3.5" aria-hidden />O norte de {ano}
          </p>
          <h2 className="break-words text-3xl font-black tracking-tight md:text-4xl">{palavra || "Defina o tema do ano"}</h2>
          <p className="max-w-2xl text-sm text-muted-foreground">{str(temas.dir_ano) || "Sem direcionamento central. Escreva em uma frase para onde o ano aponta."}</p>
          <div className="flex flex-wrap items-center gap-2 pt-1">
            {targets.map(([k, label]) => (
              <span key={k} className={cn("rounded-full px-2.5 py-1 text-xs font-semibold", KINDS[k].badge)}>
                {QUARTERS.reduce((sum, q) => sum + items(temas, k, q).length, 0)} {label.toLowerCase()}
              </span>
            ))}
            <span className="rounded-full bg-muted px-2.5 py-1 text-xs font-semibold text-muted-foreground">{planned}/4 trimestres planejados</span>
          </div>
        </div>
        <div className="flex shrink-0 flex-row items-end justify-between gap-4 md:flex-col md:items-end">
          <EditButton label={`Editar o tema de ${ano}`} onClick={onEdit} />
          <div className="w-44 text-right">
            <p className="text-4xl font-black tabular-nums">{clock.big}</p>
            <p className="text-xs text-muted-foreground">{clock.label}</p>
            <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-muted">
              <div className="h-full rounded-full bg-violet-500" style={{ width: `${clock.pct}%` }} />
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

/** Carteira planejada por trimestre, lida das metas ("20 clientes pagantes"). Some se menos de 2 trimestres a citam. */
export function Climb({ temas }: { temas: Obj }) {
  const steps = QUARTERS.map((q) => {
    const match = items(temas, "metas", q).join("\n").match(/(\d+(?:\.\d{3})*)\s+clientes?\s+pagantes?/i);
    return match ? Number(match[1].replace(/\./g, "")) : null;
  });
  if (steps.filter((s) => s !== null).length < 2) return null;
  const max = Math.max(1, ...steps.map((s) => s ?? 0));
  return (
    <div className="rounded-2xl border border-border bg-card p-4">
      <p className="mb-3 flex items-center gap-2 text-[11px] font-bold uppercase tracking-[0.2em] text-amber-500">
        <TrendingUp className="size-3.5" aria-hidden />Escalada de clientes pagantes
      </p>
      <div className="grid grid-cols-4 items-end gap-3">
        {steps.map((s, i) => (
          <div key={i} className="flex flex-col items-center gap-1">
            <span className="text-xl font-black tabular-nums">{s ?? "—"}</span>
            <div className="flex h-16 w-full items-end">
              <div className={cn("w-full rounded-t-md bg-gradient-to-t from-amber-500/20 to-amber-500/80", s === null && "opacity-20")}
                style={{ height: `${Math.max(6, ((s ?? 0) / max) * 100)}%` }} />
            </div>
            <span className="text-xs text-muted-foreground">T{i + 1}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

export function Trail({ ano, temas, value, onChange }: { ano: number; temas: Obj; value: number; onChange: (q: number) => void }) {
  return (
    <nav aria-label="Trimestres" className="space-y-3">
      <button type="button" aria-pressed={value === 0} onClick={() => onChange(0)}
        className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs", value === 0 ? "border-violet-500 bg-violet-500/15 font-semibold" : "border-border text-muted-foreground")}>
        Ano todo
      </button>
      <div className="relative grid grid-cols-2 gap-3 lg:grid-cols-4">
        <div aria-hidden className="absolute inset-x-8 top-8 hidden h-px bg-gradient-to-r from-violet-500/70 to-violet-500/10 lg:block" />
        {QUARTERS.map((q) => {
          const phase = phaseOf(ano, q);
          return (
            <button key={q} type="button" aria-pressed={value === q} onClick={() => onChange(value === q ? 0 : q)}
              className={cn("relative cursor-pointer rounded-2xl border bg-card p-3 text-left transition hover:border-violet-500/60 motion-safe:hover:-translate-y-0.5",
                value === q ? "border-violet-500 shadow-lg shadow-violet-500/20" : "border-border")}>
              <span className="flex items-center justify-between gap-2">
                <span className={cn("flex size-10 items-center justify-center rounded-full border-2 text-sm font-black",
                  phase === "agora" ? "border-violet-500 bg-violet-500 text-white" : phase === "passado" ? "border-violet-500/60 bg-card text-violet-500" : "border-border bg-card")}>
                  T{q}
                </span>
                <span className={cn("text-[10px] font-bold uppercase tracking-wider", phase === "agora" ? "text-violet-500" : "text-muted-foreground")}>{PHASE_LABEL[phase]}</span>
              </span>
              <span className="mt-2 block truncate font-bold">{str(temas[String(q)]) || "Sem tema"}</span>
              <span className="block truncate text-xs text-muted-foreground">{str(temas[`papel_${q}`]) || "Papel não definido"}</span>
            </button>
          );
        })}
      </div>
    </nav>
  );
}

/** Mapa de batalha: os 4 trimestres lado a lado, com as linhas de cada tipo alinhadas (subgrid). */
export function BattleMap({ ano, temas, targets, onEdit }: { ano: number; temas: Obj; targets: Targets; onEdit: (q: number) => void }) {
  return (
    <div className="grid gap-3 md:grid-cols-2 lg:grid-cols-4">
      {QUARTERS.map((q) => {
        const empty = !targets.some(([k]) => items(temas, k, q).length);
        const now = phaseOf(ano, q) === "agora";
        return (
          <article key={q} style={{ gridRow: `span ${targets.length + 1}` }}
            className={cn("grid grid-rows-subgrid gap-y-0 overflow-hidden rounded-2xl border bg-card", now ? "border-violet-500" : "border-border")}>
            <header className={cn("flex items-start justify-between gap-2 p-3", now ? "bg-violet-500/15" : "bg-muted/50")}>
              <div className="min-w-0">
                <p className="text-[11px] font-bold uppercase tracking-wider text-violet-500">T{q}{now && " · agora"}</p>
                <h3 className="break-words font-bold">{str(temas[String(q)]) || "Sem tema"}</h3>
              </div>
              <EditButton label={`Editar os alvos do ${q}º trimestre`} onClick={() => onEdit(q)} />
            </header>
            {targets.map(([k, label], i) => (
              <div key={k} className="space-y-2 border-t border-border p-3">
                <KindTitle kind={k} label={label} />
                {empty && i === 0
                  ? <Btn variant="ghost" className="w-full text-xs" onClick={() => onEdit(q)}>Planejar este trimestre</Btn>
                  : <List list={items(temas, k, q)} kind={k} />}
              </div>
            ))}
          </article>
        );
      })}
    </div>
  );
}

export function QuarterFocus({ ano, q, temas, targets, onEditTheme, onEditTargets }: {
  ano: number; q: number; temas: Obj; targets: Targets; onEditTheme: () => void; onEditTargets: () => void;
}) {
  const empty = !targets.some(([k]) => items(temas, k, q).length);
  return (
    <div className="space-y-3 motion-safe:animate-in motion-safe:fade-in">
      <div className="rounded-2xl border border-border bg-card p-4">
        <div className="flex items-start justify-between gap-3">
          <div className="min-w-0">
            <p className="text-[11px] font-bold uppercase tracking-wider text-violet-500">{q}º trimestre de {ano}</p>
            <h3 className="break-words text-2xl font-black">{str(temas[String(q)]) || "Sem tema"}</h3>
          </div>
          <EditButton label={`Editar o tema do ${q}º trimestre`} onClick={onEditTheme} />
        </div>
        <dl className="mt-3 grid gap-3 text-sm md:grid-cols-2">
          {([["Papel estratégico", `papel_${q}`], ["Foco dominante", `foco_${q}`]] as const).map(([label, key]) => (
            <div key={key}>
              <dt className="text-xs text-muted-foreground">{label}</dt>
              <dd className="break-words">{str(temas[key]) || "—"}</dd>
            </div>
          ))}
        </dl>
      </div>

      {empty ? (
        <div className="flex flex-col items-center gap-3 rounded-2xl border border-dashed border-border p-8 text-center">
          <Target className="size-8 text-violet-500" aria-hidden />
          <p className="max-w-sm text-sm text-muted-foreground">Este trimestre ainda não tem alvos. Diga o que ele precisa conquistar.</p>
          <Btn onClick={onEditTargets}>Planejar este trimestre</Btn>
        </div>
      ) : (
        <div className={cn("grid gap-5", targets.length > 1 && "lg:grid-cols-3")}>
          {targets.map(([k, label], i) => (
            <section key={k} className={cn("relative space-y-3 rounded-2xl border border-t-4 border-border bg-card p-4", KINDS[k].border)}>
              {i > 0 && <ChevronRight aria-hidden className="absolute -left-[1.125rem] top-1/2 hidden size-4 -translate-y-1/2 text-muted-foreground lg:block" />}
              <div className="flex items-center justify-between gap-2">
                <KindTitle kind={k} label={label} />
                <EditButton label="Editar os alvos" onClick={onEditTargets} />
              </div>
              <List list={items(temas, k, q)} kind={k} />
            </section>
          ))}
        </div>
      )}

      <div className="rounded-2xl border border-border bg-card p-4">
        <div className="mb-3 flex items-center justify-between gap-2">
          <p className="text-[11px] font-bold uppercase tracking-wider text-muted-foreground">Execução mês a mês</p>
          <Link href="/gestao/odisseia" className="text-xs font-semibold text-violet-500 hover:underline">Editar na Odisseia</Link>
        </div>
        <div className="grid gap-3 md:grid-cols-3">
          {[1, 2, 3].map((offset) => {
            const m = (q - 1) * 3 + offset;
            return (
              <div key={m} className="border-l-2 border-violet-500/50 pl-3 text-sm">
                <p className="text-xs text-muted-foreground">{MONTHS[m - 1]}</p>
                <p className="break-words font-semibold">{str(temas[`mes_${m}_tema`]) || "—"}</p>
                <p className="break-words text-muted-foreground">{str(temas[`mes_${m}_marco`])}</p>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}
