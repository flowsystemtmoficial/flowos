"use client";

// Aba Oferta: os planos como o cliente vê, o que cada um entrega e os adicionais.
import { Check, Clock, MoreHorizontal, StickyNote, X } from "lucide-react";
import { useState, type ReactNode } from "react";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import type { ModuleRow } from "@/lib/imob-gestao/business";
import { BILLINGS, normalize, type Addon, type Plan, type PlanRow, type PlanValue } from "@/lib/imob-gestao/plans";
import { SCREENS } from "@/lib/imob-gestao/screens";
import { money } from "@/lib/imob-gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, inputClass } from "../../app/ui";
import { AddonModal, PlanModal, RowModal } from "./modals";
import { countKinds, kindOf, rowKind, type Kind } from "./model";
import type { Draft } from "./useDraft";

type Editing =
  | { kind: "plan"; item: Plan | null }
  | { kind: "row"; item: PlanRow | null }
  | { kind: "addon"; item: Addon | null };

const GROUPS: { kind: Kind; title: string; hint: string; color: string }[] = [
  { kind: "ready", title: "Entrega hoje", hint: "O cliente recebe ao assinar.", color: "#10B981" },
  { kind: "soon", title: "Em breve", hint: "Aparece no site, mas ainda não existe para o cliente.", color: "#F59E0B" },
  { kind: "off", title: "Fora dos planos", hint: "Listado, sem nenhum plano incluindo.", color: "#94A3B8" },
];

const move = <T,>(list: T[], from: number, to: number) => {
  const next = [...list];
  next.splice(to, 0, ...next.splice(from, 1));
  return next;
};

const confirmRemove = (what: string, apply: () => void) => {
  if (window.confirm(`Remover ${what}?\n\nO site muda quando você tocar em "Publicar".`)) apply();
};

export function Offer({ d, modules, planId, onPlan }: { d: Draft; modules: ModuleRow[]; planId: string; onPlan: (id: string) => void }) {
  const { draft, setDraft } = d;
  const [editing, setEditing] = useState<Editing | null>(null);
  const moduleName = (id: string | null) => {
    if (!id) return "Sem módulo";
    const m = modules.find((x) => x.id === id);
    return !m ? "Módulo removido" : m.status === "inativo" ? `${m.name} · inativo` : m.name;
  };
  const cell = (plan: string, row: string, value: PlanValue) =>
    setDraft((old) => ({ ...old, plans: old.plans.map((p) => (p.id === plan ? { ...p, items: { ...p.items, [row]: value } } : p)) }));

  return (
    <div className="space-y-8">
      <section className="space-y-3">
        <Title title="Vitrine" hint="Como os planos chegam ao cliente em /planos."
          action={draft.plans.length < 6 && <Btn variant="ghost" onClick={() => setEditing({ kind: "plan", item: null })}>Novo plano</Btn>} />
        <Card className="flex flex-wrap items-center gap-3 text-sm">
          <b>Desconto no anual</b>
          <input type="range" min={0} max={50} className="min-w-40 flex-1 cursor-pointer accent-primary" aria-label="Desconto no anual"
            value={Math.round(draft.yearlyDiscount * 100)} onChange={(e) => setDraft({ ...draft, yearlyDiscount: Number(e.target.value) / 100 })} />
          <b className="tabular-nums">{draft.yearlyDiscount > 0 ? `${Math.round(draft.yearlyDiscount * 100)}%` : "sem anual"}</b>
        </Card>
        {!draft.plans.length && <Empty>Nenhum plano ainda. Crie o primeiro para publicar no site.</Empty>}
        <div className="grid items-start gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {draft.plans.map((p, i) => {
            const yearly = Math.round(p.monthlyPrice * (1 - draft.yearlyDiscount));
            const count = countKinds(p, draft.rows);
            const ready = draft.rows.filter((r) => kindOf(p.items[r.id]) === "ready");
            const total = draft.rows.length || 1;
            return (
              <Card key={p.id} className={cn("relative space-y-3 p-5", p.id === planId && "border-primary shadow-lg shadow-primary/15")}>
                <div className="flex items-start justify-between gap-2">
                  <button type="button" onClick={() => onPlan(p.id)} title="Levar para a arena" className="cursor-pointer text-left">
                    <div className="text-lg font-black">{p.name}{p.popular ? " ★" : ""}</div>
                    <div className="text-xs text-muted-foreground">{p.audience}</div>
                  </button>
                  <Menu label={`Ações do plano ${p.name}`}>
                    <DropdownMenuItem onSelect={() => setEditing({ kind: "plan", item: p })}>Editar</DropdownMenuItem>
                    <DropdownMenuItem disabled={i === 0} onSelect={() => setDraft({ ...draft, plans: move(draft.plans, i, i - 1) })}>Mover para a esquerda</DropdownMenuItem>
                    <DropdownMenuItem disabled={i === draft.plans.length - 1} onSelect={() => setDraft({ ...draft, plans: move(draft.plans, i, i + 1) })}>Mover para a direita</DropdownMenuItem>
                    <DropdownMenuSeparator />
                    <DropdownMenuItem className="text-red-500" onSelect={() => confirmRemove(`o plano ${p.name}`, () => setDraft({ ...draft, plans: draft.plans.filter((x) => x.id !== p.id) }))}>Remover</DropdownMenuItem>
                  </Menu>
                </div>

                <div>
                  <span className="text-4xl font-black tabular-nums text-primary">{money(p.monthlyPrice)}</span>
                  <span className="text-sm text-muted-foreground">/mês</span>
                  {draft.yearlyDiscount > 0 && <div className="text-xs text-muted-foreground">No anual: {money(yearly)}/mês · {money(yearly * 12)}/ano</div>}
                  <div className="text-xs text-muted-foreground">{p.setupPrice > 0 ? `Implantação: ${money(p.setupPrice)}` : p.setupNote}</div>
                </div>

                <div className="space-y-1">
                  <div className="flex h-2 overflow-hidden rounded-full bg-muted" aria-hidden>
                    <span className="bg-emerald-500" style={{ width: `${(count.ready / total) * 100}%` }} />
                    <span className="bg-amber-500" style={{ width: `${(count.soon / total) * 100}%` }} />
                  </div>
                  <div className="text-xs font-bold">
                    <span className="text-emerald-500">{count.ready} {count.ready === 1 ? "pronto" : "prontos"}</span>
                    {count.soon > 0 && <span className="text-amber-500"> · {count.soon} em breve</span>}
                  </div>
                </div>

                <ul className="space-y-1 text-xs">
                  {ready.slice(0, 5).map((r) => (
                    <li key={r.id} className="flex gap-1.5"><Check className="size-3.5 shrink-0 text-emerald-500" /> {r.label}</li>
                  ))}
                  {ready.length > 5 && <li className="text-muted-foreground">+ {ready.length - 5} na matriz abaixo</li>}
                </ul>
                <div className="text-xs text-muted-foreground">
                  {p.screens?.length ? `${SCREENS.filter((s) => p.screens!.includes(s.key)).length} de ${SCREENS.length} telas do app` : "Telas do app não definidas"}
                </div>
              </Card>
            );
          })}
        </div>
      </section>

      <section className="space-y-3">
        <Title title="Matriz de módulos" hint="Cada linha é um módulo do Banco de Módulos com o nome que aparece no site."
          action={draft.rows.length < 30 && <Btn variant="ghost" onClick={() => setEditing({ kind: "row", item: null })}>Adicionar módulo</Btn>} />
        {!draft.rows.length && <Empty>Nenhuma linha. Adicione os módulos que o cliente recebe.</Empty>}
        {GROUPS.map((g) => {
          const rows = draft.rows.filter((r) => rowKind(r, draft.plans) === g.kind);
          if (!rows.length) return null;
          // Subir e descer trocam com o vizinho do mesmo grupo.
          const swap = (a: PlanRow, b: PlanRow) => {
            const next = [...draft.rows];
            const i = next.indexOf(a), j = next.indexOf(b);
            [next[i], next[j]] = [b, a];
            setDraft({ ...draft, rows: next });
          };
          return (
            <Card key={g.kind} className="space-y-1 overflow-x-auto" >
              <div className="flex items-baseline gap-2 pb-1">
                <span className="size-2.5 self-center rounded-full" style={{ backgroundColor: g.color }} />
                <h4 className="font-black uppercase tracking-wider" style={{ color: g.color }}>{g.title} · {rows.length}</h4>
                <span className="text-xs text-muted-foreground">{g.hint}</span>
              </div>
              {rows.map((r, i) => (
                <div key={r.id} className="flex flex-wrap items-center gap-3 border-t border-border py-2">
                  <div className="min-w-52 flex-1">
                    <div className="text-sm font-semibold">{r.label}</div>
                    <div className="text-xs text-muted-foreground">{moduleName(r.moduleId)}</div>
                  </div>
                  {draft.plans.map((p) => (
                    <Cell key={p.id} label={`${r.label} em ${p.name}`} plan={draft.plans.length > 1 ? p.name : ""}
                      value={p.items[r.id] ?? false} onChange={(v) => cell(p.id, r.id, v)} />
                  ))}
                  <Menu label={`Ações de ${r.label}`}>
                    <DropdownMenuItem onSelect={() => setEditing({ kind: "row", item: r })}>Editar</DropdownMenuItem>
                    <DropdownMenuItem disabled={i === 0} onSelect={() => swap(r, rows[i - 1])}>Subir</DropdownMenuItem>
                    <DropdownMenuItem disabled={i === rows.length - 1} onSelect={() => swap(r, rows[i + 1])}>Descer</DropdownMenuItem>
                    <DropdownMenuSeparator />
                    <DropdownMenuItem className="text-red-500" onSelect={() => confirmRemove(`a linha ${r.label}`, () => setDraft(normalize({ ...draft, rows: draft.rows.filter((x) => x.id !== r.id) })))}>Remover</DropdownMenuItem>
                  </Menu>
                </div>
              ))}
            </Card>
          );
        })}
      </section>

      <section className="space-y-3">
        <Title title="Adicionais" hint={'Vendidos à parte, em "Potencialize seu plano com adicionais".'}
          action={draft.addons.length < 12 && <Btn variant="ghost" onClick={() => setEditing({ kind: "addon", item: null })}>Novo adicional</Btn>} />
        {!draft.addons.length && <Empty>Nenhum adicional. A seção some do site quando está vazia.</Empty>}
        <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {draft.addons.map((a) => (
            <Card key={a.id} className="space-y-1">
              <div className="flex items-start justify-between gap-2">
                <div className="font-bold">{a.label}</div>
                <Menu label={`Ações de ${a.label}`}>
                  <DropdownMenuItem onSelect={() => setEditing({ kind: "addon", item: a })}>Editar</DropdownMenuItem>
                  <DropdownMenuItem className="text-red-500" onSelect={() => confirmRemove(`o adicional ${a.label}`, () => setDraft({ ...draft, addons: draft.addons.filter((x) => x.id !== a.id) }))}>Remover</DropdownMenuItem>
                </Menu>
              </div>
              <div className="text-sm font-black text-emerald-500">{a.billing === "consulta" ? "Sob consulta" : `${money(a.price)} ${BILLINGS[a.billing]}`}</div>
              <div className="text-xs text-muted-foreground">{a.description}</div>
              <div className="text-xs text-muted-foreground">{moduleName(a.moduleId)}</div>
            </Card>
          ))}
        </div>
      </section>

      {editing?.kind === "plan" && <PlanModal plan={editing.item} draft={draft} onSave={setDraft} onClose={() => setEditing(null)} />}
      {editing?.kind === "row" && <RowModal row={editing.item} draft={draft} modules={modules} onSave={setDraft} onClose={() => setEditing(null)} />}
      {editing?.kind === "addon" && <AddonModal addon={editing.item} draft={draft} modules={modules} onSave={setDraft} onClose={() => setEditing(null)} />}
    </div>
  );
}

function Title({ title, hint, action }: { title: string; hint: string; action?: ReactNode }) {
  return (
    <div className="flex items-start justify-between gap-3">
      <div>
        <h3 className="text-lg font-black">{title}</h3>
        <p className="text-xs text-muted-foreground">{hint}</p>
      </div>
      {action}
    </div>
  );
}

function Menu({ label, children }: { label: string; children: ReactNode }) {
  return (
    <DropdownMenu>
      <DropdownMenuTrigger aria-label={label} className="shrink-0 cursor-pointer rounded-lg p-1.5 text-muted-foreground hover:bg-muted">
        <MoreHorizontal className="size-4" />
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end">{children}</DropdownMenuContent>
    </DropdownMenu>
  );
}

/** ✓ incluído · observação · ✗ fora. A observação é escrita no próprio lugar. */
function Cell({ label, plan, value, onChange }: { label: string; plan: string; value: PlanValue; onChange: (v: PlanValue) => void }) {
  const [writing, setWriting] = useState(false);
  const note = typeof value === "string" ? value : "";
  const kind = note ? "note" : value ? "yes" : "no";
  const commit = (text: string) => {
    setWriting(false);
    const next = text.trim().slice(0, 60);
    if (next !== note) onChange(next || true);
  };
  const soon = kindOf(value) === "soon";
  const options = [
    ["yes", "Incluído", Check, "bg-emerald-500 text-white", () => { setWriting(false); onChange(true); }],
    ["note", "Com observação", soon ? Clock : StickyNote, soon ? "bg-amber-500 text-white" : "bg-primary text-primary-foreground", () => setWriting(true)],
    ["no", "Não incluído", X, "bg-muted-foreground text-background", () => { setWriting(false); onChange(false); }],
  ] as const;

  return (
    <div className="flex w-48 flex-col items-center gap-1">
      {plan && <span className="text-[10px] font-bold uppercase text-muted-foreground">{plan}</span>}
      <div className="flex rounded-full border border-border p-0.5" role="group" aria-label={label}>
        {options.map(([key, title, Icon, on, pick]) => (
          <button key={key} type="button" title={title} aria-label={title} aria-pressed={kind === key} onClick={pick}
            className={cn("flex h-7 w-9 cursor-pointer items-center justify-center rounded-full", kind === key ? on : "text-muted-foreground hover:bg-muted")}>
            <Icon className="size-3.5" />
          </button>
        ))}
      </div>
      {writing ? (
        <input autoFocus className={cn(inputClass, "py-1 text-xs")} maxLength={60} defaultValue={note} aria-label={`Observação: ${label}`}
          placeholder="Ex.: Em breve, como adicional" onBlur={(e) => commit(e.target.value)}
          onKeyDown={(e) => { if (e.key === "Enter") e.currentTarget.blur(); if (e.key === "Escape") setWriting(false); }} />
      ) : note && (
        <button type="button" onClick={() => setWriting(true)} className={cn("cursor-pointer text-xs", soon ? "text-amber-500" : "text-primary")}>{note}</button>
      )}
    </div>
  );
}
