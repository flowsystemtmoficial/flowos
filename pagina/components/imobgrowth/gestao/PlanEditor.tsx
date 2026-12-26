"use client";

// Editor dos planos de /planos. "Salvar e publicar" muda o site na hora.
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toField, toNumber, type ModuleRow } from "@/lib/imob-gestao/business";
import { BILLINGS, ICONS, normalize, uniqueId, type Addon, type Catalog, type CatalogState, type Plan, type PlanRow, type PlanValue } from "@/lib/imob-gestao/plans";
import { SCREEN_GROUPS, SCREENS } from "@/lib/imob-gestao/screens";
import { money } from "@/lib/imob-gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, Field, Modal, Select, inputClass } from "../app/ui";

type Editing =
  | { kind: "plan"; item: Plan | null }
  | { kind: "row"; item: PlanRow | null }
  | { kind: "addon"; item: Addon | null };

const move = <T,>(list: T[], i: number, delta: number) => {
  const next = [...list];
  next.splice(i + delta, 0, ...next.splice(i, 1));
  return next;
};

export function PlanEditor({ state, modules, onPublished }: { state: CatalogState; modules: ModuleRow[]; onPublished: (c: Catalog) => Promise<void> }) {
  const published = state.published ? normalize(state.published) : null;
  const base = published ?? normalize(state.draft);
  const [draft, setDraft] = useState(base);
  const [editing, setEditing] = useState<Editing | null>(null);
  const { busy, run } = useAction();
  const unsaved = JSON.stringify(draft) !== JSON.stringify(published);
  const changed = JSON.stringify(draft) !== JSON.stringify(base);
  const remove = (what: string, apply: () => void) => {
    if (window.confirm(`Remover ${what}?\n\nO site muda quando você tocar em "Salvar e publicar".`)) apply();
  };
  const moduleName = (id: string | null) => {
    if (!id) return "Sem módulo";
    const m = modules.find((x) => x.id === id);
    return !m ? "Módulo removido" : m.status === "inativo" ? `${m.name} · inativo` : m.name;
  };
  const cell = (planId: string, rowId: string, value: PlanValue) =>
    setDraft((d) => ({ ...d, plans: d.plans.map((p) => (p.id === planId ? { ...p, items: { ...p.items, [rowId]: value } } : p)) }));

  const publish = () => {
    if (!window.confirm("Salvar e publicar?\n\nOs planos da página /planos mudam na hora.")) return;
    void run(async () => {
      const next = await mutate<CatalogState>("imob:adminPublishPlanCatalog", { catalog: draft });
      const live = next.published ? normalize(next.published) : draft;
      setDraft(live);
      await onPublished(live);
    }, "Preço salvo e publicado no site.");
  };

  return (
    <div className="space-y-5">
      <Card className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <div className={unsaved ? "text-sm font-bold text-amber-500" : "text-sm font-bold text-emerald-500"}>
            {!state.publishedAt ? "Ainda não publicado: o site mostra os planos padrão" : unsaved ? "Há alterações que ainda não estão no site" : "É isto que está no site"}
          </div>
          {state.publishedAt && (
            <div className="text-xs text-muted-foreground">
              Publicado em {new Date(state.publishedAt).toLocaleString("pt-BR")}{state.publishedBy ? ` por ${state.publishedBy}` : ""}
            </div>
          )}
        </div>
        <div className="flex gap-2">
          {changed && <Btn variant="ghost" disabled={busy} onClick={() => setDraft(base)}>Descartar</Btn>}
          <Btn loading={busy} disabled={!unsaved || !draft.plans.length} onClick={publish}>Salvar e publicar</Btn>
        </div>
      </Card>

      <Title title="Planos" hint="Um plano só é o preço fixo. No anual, o site aplica o desconto abaixo (0% esconde o anual)."
        action={draft.plans.length < 6 && <Btn variant="ghost" onClick={() => setEditing({ kind: "plan", item: null })}>Novo plano</Btn>} />
      <Card className="flex items-center gap-3 text-sm">
        <b>Desconto no anual</b>
        <input type="range" min={0} max={50} className="flex-1" aria-label="Desconto no anual" value={Math.round(draft.yearlyDiscount * 100)}
          onChange={(e) => setDraft({ ...draft, yearlyDiscount: Number(e.target.value) / 100 })} />
        <b>{Math.round(draft.yearlyDiscount * 100)}%</b>
      </Card>
      {!draft.plans.length && <Empty>Nenhum plano ainda. Crie o primeiro para publicar no site.</Empty>}
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        {draft.plans.map((p, i) => {
          const yearly = Math.round(p.monthlyPrice * (1 - draft.yearlyDiscount));
          return (
            <Card key={p.id} className="space-y-1">
              <div className="text-lg font-extrabold">{p.name}{p.popular ? " ★" : ""}</div>
              <div className="text-xs text-muted-foreground">{p.audience}</div>
              <div className="text-xl font-extrabold text-primary">{money(p.monthlyPrice)}/mês</div>
              <div className="text-xs text-muted-foreground">Anual: {money(yearly)}/mês · {money(yearly * 12)}/ano</div>
              <div className="text-xs text-muted-foreground">{p.setupPrice > 0 ? `Implantação: ${money(p.setupPrice)}` : p.setupNote}</div>
              <div className="text-xs font-bold text-emerald-500">{draft.rows.filter((r) => p.items[r.id] !== false).length} de {draft.rows.length} módulos</div>
              <div className="text-xs text-muted-foreground">
                {p.screens?.length ? `${SCREENS.filter((s) => p.screens!.includes(s.key)).length} de ${SCREENS.length} telas do app` : "Telas do app não definidas"}
              </div>
              <div className="flex flex-wrap gap-1 pt-1">
                <Btn variant="ghost" disabled={i === 0} aria-label="Mover para a esquerda" onClick={() => setDraft({ ...draft, plans: move(draft.plans, i, -1) })}>←</Btn>
                <Btn variant="ghost" disabled={i === draft.plans.length - 1} aria-label="Mover para a direita" onClick={() => setDraft({ ...draft, plans: move(draft.plans, i, 1) })}>→</Btn>
                <Btn variant="ghost" onClick={() => setEditing({ kind: "plan", item: p })}>Editar</Btn>
                <Btn variant="danger" onClick={() => remove(`o plano ${p.name}`, () => setDraft({ ...draft, plans: draft.plans.filter((x) => x.id !== p.id) }))}>Remover</Btn>
              </div>
            </Card>
          );
        })}
      </div>

      <Title title="Módulos em cada plano" hint="Cada linha é um módulo do Banco de Módulos com o nome que aparece no site."
        action={draft.rows.length < 30 && <Btn variant="ghost" onClick={() => setEditing({ kind: "row", item: null })}>Adicionar módulo</Btn>} />
      {!draft.rows.length ? (
        <Empty>Nenhuma linha. Adicione os módulos que o cliente recebe.</Empty>
      ) : (
        <Card className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="text-xs uppercase text-muted-foreground">
              <tr>
                <th className="p-2 text-left">Módulo no site</th>
                {draft.plans.map((p) => <th key={p.id} className="p-2">{p.name}</th>)}
                <th />
              </tr>
            </thead>
            <tbody>
              {draft.rows.map((r, i) => (
                <tr key={r.id} className="border-t border-border">
                  <td className="min-w-52 p-2">
                    <div className="font-semibold">{r.label}</div>
                    <div className="text-xs text-muted-foreground">{moduleName(r.moduleId)}</div>
                  </td>
                  {draft.plans.map((p) => <Cell key={p.id} label={`${r.label} em ${p.name}`} value={p.items[r.id] ?? false} onChange={(v) => cell(p.id, r.id, v)} />)}
                  <td className="whitespace-nowrap p-2 text-right">
                    <Btn variant="ghost" aria-label="Subir" disabled={i === 0} onClick={() => setDraft({ ...draft, rows: move(draft.rows, i, -1) })}>↑</Btn>{" "}
                    <Btn variant="ghost" aria-label="Descer" disabled={i === draft.rows.length - 1} onClick={() => setDraft({ ...draft, rows: move(draft.rows, i, 1) })}>↓</Btn>{" "}
                    <Btn variant="ghost" onClick={() => setEditing({ kind: "row", item: r })}>Editar</Btn>{" "}
                    <Btn variant="danger" onClick={() => remove(`a linha ${r.label}`, () => setDraft(normalize({ ...draft, rows: draft.rows.filter((x) => x.id !== r.id) })))}>Remover</Btn>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </Card>
      )}

      <Title title="Adicionais" hint={'Módulos vendidos à parte, mostrados em "Potencialize seu plano com adicionais".'}
        action={draft.addons.length < 12 && <Btn variant="ghost" onClick={() => setEditing({ kind: "addon", item: null })}>Novo adicional</Btn>} />
      {!draft.addons.length && <Empty>Nenhum adicional. A seção some do site quando está vazia.</Empty>}
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        {draft.addons.map((a) => (
          <Card key={a.id} className="space-y-1">
            <div className="font-bold">{a.label}</div>
            <div className="text-xs text-muted-foreground">{a.description}</div>
            <div className="text-sm font-bold text-emerald-500">{a.billing === "consulta" ? "Sob consulta" : `${money(a.price)} ${BILLINGS[a.billing]}`}</div>
            <div className="text-xs text-muted-foreground">{moduleName(a.moduleId)}</div>
            <div className="flex gap-1">
              <Btn variant="ghost" onClick={() => setEditing({ kind: "addon", item: a })}>Editar</Btn>
              <Btn variant="danger" onClick={() => remove(`o adicional ${a.label}`, () => setDraft({ ...draft, addons: draft.addons.filter((x) => x.id !== a.id) }))}>Remover</Btn>
            </div>
          </Card>
        ))}
      </div>

      {editing?.kind === "plan" && <PlanModal plan={editing.item} draft={draft} onSave={setDraft} onClose={() => setEditing(null)} />}
      {editing?.kind === "row" && <RowModal row={editing.item} draft={draft} modules={modules} onSave={setDraft} onClose={() => setEditing(null)} />}
      {editing?.kind === "addon" && <AddonModal addon={editing.item} draft={draft} modules={modules} onSave={setDraft} onClose={() => setEditing(null)} />}
    </div>
  );
}

function Title({ title, hint, action }: { title: string; hint: string; action?: React.ReactNode }) {
  return (
    <div className="flex items-start justify-between gap-3">
      <div>
        <h3 className="font-bold">{title}</h3>
        <p className="text-xs text-muted-foreground">{hint}</p>
      </div>
      {action}
    </div>
  );
}

function Cell({ label, value, onChange }: { label: string; value: PlanValue; onChange: (v: PlanValue) => void }) {
  const kind = typeof value === "string" ? "note" : value ? "yes" : "no";
  const pick = (next: string) => {
    if (next !== "note") return onChange(next === "yes");
    const note = window.prompt("Texto curto (ex.: Pago à parte)", typeof value === "string" ? value : "");
    if (note !== null) onChange(note.trim().slice(0, 60) || true);
  };
  return (
    <td className="p-2 text-center">
      <select aria-label={label} value={kind} onChange={(e) => pick(e.target.value)} className="cursor-pointer rounded-md border border-border bg-background px-1 py-1 text-xs">
        <option value="yes">✓ Incluído</option>
        <option value="no">✗ Não</option>
        <option value="note">ⓘ Com observação…</option>
      </select>
      {typeof value === "string" && (
        <button type="button" onClick={() => pick("note")} className="mt-1 block w-full cursor-pointer text-xs text-primary">{value}</button>
      )}
    </td>
  );
}

type ModalProps = { draft: Catalog; onSave: (c: Catalog) => void; onClose: () => void };

function Form({ title, wide, onClose, onSubmit, children }: { title: string; wide?: boolean; onClose: () => void; onSubmit: () => void; children: React.ReactNode }) {
  return (
    <Modal open onClose={onClose} title={title} wide={wide}>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); onSubmit(); onClose(); }}>
        {children}
        <Btn type="submit">OK</Btn>
      </form>
    </Modal>
  );
}

function PlanModal({ plan, draft, onSave, onClose }: ModalProps & { plan: Plan | null }) {
  const [f, setF] = useState({
    name: plan?.name ?? "", audience: plan?.audience ?? "", monthly: toField(plan?.monthlyPrice), setup: toField(plan?.setupPrice),
    setupNote: plan?.setupNote ?? "Consulte valor de implantação",
  });
  const [popular, setPopular] = useState(plan?.popular ?? false);
  const [screens, setScreens] = useState(() => new Set(plan?.screens));
  const submit = () => {
    const id = plan?.id ?? uniqueId(f.name, draft.plans.map((p) => p.id), "plano");
    const next: Plan = {
      id, name: f.name.trim(), audience: f.audience.trim(), monthlyPrice: toNumber(f.monthly), setupPrice: toNumber(f.setup),
      setupNote: f.setupNote.trim(), popular, items: plan?.items ?? Object.fromEntries(draft.rows.map((r) => [r.id, true])),
      // Na ordem do catálogo, para a comparação com o publicado não acusar mudança à toa.
      screens: SCREENS.map((s) => s.key).filter((k) => screens.has(k)),
    };
    const plans = plan ? draft.plans.map((p) => (p.id === id ? next : p)) : [...draft.plans, next];
    onSave(normalize({ ...draft, plans: popular ? plans.map((p) => ({ ...p, popular: p.id === id })) : plans }));
  };
  const input = (label: string, k: keyof typeof f, placeholder?: string) => (
    <Field label={label}>
      <input className={inputClass} required={k === "name"} placeholder={placeholder} value={f[k]} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
    </Field>
  );
  return (
    <Form title={plan ? "Editar plano" : "Novo plano"} wide onClose={onClose} onSubmit={submit}>
      {input("Nome", "name", "Ex.: Profissional")}
      {input("Para quem é", "audience", "Ex.: Corretor ou imobiliária em crescimento")}
      <div className="grid grid-cols-2 gap-3">
        {input("Mensalidade (R$)", "monthly")}
        {input("Implantação (R$)", "setup")}
      </div>
      {input("Nota de implantação", "setupNote")}
      <label className="flex cursor-pointer items-center gap-2 text-sm">
        <input type="checkbox" className="size-4" checked={popular} onChange={(e) => setPopular(e.target.checked)} /> Destacar como &quot;Mais popular&quot;
      </label>
      <ScreenPicker value={screens} onChange={setScreens} />
    </Form>
  );
}

function ScreenPicker({ value, onChange }: { value: Set<string>; onChange: (v: Set<string>) => void }) {
  const set = (keys: string[], on: boolean) => {
    const next = new Set(value);
    for (const k of keys) {
      if (on) next.add(k);
      else next.delete(k);
    }
    onChange(next);
  };
  return (
    <fieldset className="space-y-2">
      <legend className="text-sm font-bold">Telas que o plano libera</legend>
      <p className="text-xs text-muted-foreground">Vira o atalho &quot;Aplicar plano&quot; nas telas do cliente. Não bloqueia nada.</p>
      {SCREEN_GROUPS.map((g) => {
        const keys = g.screens.map((s) => s.key);
        const all = keys.every((k) => value.has(k));
        return (
          <div key={g.name}>
            <div className="flex items-center justify-between">
              <span className="text-xs font-bold uppercase text-muted-foreground">{g.name}</span>
              <button type="button" className="cursor-pointer text-xs text-primary" onClick={() => set(keys, !all)}>
                {all ? "Nenhuma" : "Todas"}
              </button>
            </div>
            <div className="flex flex-wrap gap-1.5 pt-1">
              {g.screens.map((s) => {
                const on = value.has(s.key);
                return (
                  <button key={s.key} type="button" aria-pressed={on} onClick={() => set([s.key], !on)}
                    className={cn("cursor-pointer rounded-full border px-2.5 py-1 text-xs font-semibold",
                      on ? "border-primary bg-primary/15 text-primary" : "border-border text-muted-foreground hover:bg-muted")}>
                    {s.label}
                  </button>
                );
              })}
            </div>
          </div>
        );
      })}
    </fieldset>
  );
}

function ModulePicker({ modules, value, disabled, onChange }: { modules: ModuleRow[]; value: string; disabled?: string[]; onChange: (id: string, m?: ModuleRow) => void }) {
  return (
    <Field label="Módulo do Banco de Módulos">
      <select className={inputClass} value={value} onChange={(e) => onChange(e.target.value, modules.find((m) => m.id === e.target.value))}>
        <option value="">Nenhum (linha livre)</option>
        {modules.filter((m) => m.status !== "inativo" || m.id === value).map((m) => (
          <option key={m.id} value={m.id} disabled={disabled?.includes(m.id)}>
            {m.name}{m.status === "inativo" ? " (inativo)" : ""}{disabled?.includes(m.id) ? " · já no site" : ""}
          </option>
        ))}
      </select>
    </Field>
  );
}

function RowModal({ row, draft, modules, onSave, onClose }: ModalProps & { row: PlanRow | null; modules: ModuleRow[] }) {
  const [label, setLabel] = useState(row?.label ?? "");
  const [moduleId, setModuleId] = useState(row?.moduleId ?? "");
  const used = draft.rows.filter((r) => r.id !== row?.id && r.moduleId).map((r) => r.moduleId!);
  const submit = () => {
    const next = { id: row?.id ?? uniqueId(label, draft.rows.map((r) => r.id), "recurso"), moduleId: moduleId || null, label: label.trim() };
    onSave(normalize({ ...draft, rows: row ? draft.rows.map((r) => (r.id === row.id ? next : r)) : [...draft.rows, next] }));
  };
  return (
    <Form title={row ? "Editar linha" : "Adicionar módulo ao site"} onClose={onClose} onSubmit={submit}>
      <ModulePicker modules={modules} value={moduleId} disabled={used} onChange={(id, m) => { setModuleId(id); if (m && !label.trim()) setLabel(m.name); }} />
      <Field label="Nome no site"><input className={inputClass} required value={label} onChange={(e) => setLabel(e.target.value)} placeholder="Ex.: Site com catálogo, busca e filtros" /></Field>
    </Form>
  );
}

function AddonModal({ addon, draft, modules, onSave, onClose }: ModalProps & { addon: Addon | null; modules: ModuleRow[] }) {
  const [f, setF] = useState({
    moduleId: addon?.moduleId ?? "", label: addon?.label ?? "", description: addon?.description ?? "", price: toField(addon?.price),
    billing: addon?.billing ?? "consulta", icon: addon?.icon ?? "sparkles", href: addon?.href ?? "",
  });
  const set = (patch: Partial<typeof f>) => setF((old) => ({ ...old, ...patch }));
  const submit = () => {
    const next: Addon = {
      id: addon?.id ?? uniqueId(f.label, draft.addons.map((a) => a.id), "adicional"), moduleId: f.moduleId || null, label: f.label.trim(),
      description: f.description.trim(), price: f.billing === "consulta" ? 0 : toNumber(f.price), billing: f.billing, icon: f.icon,
      href: f.href.trim() || null,
    };
    onSave(normalize({ ...draft, addons: addon ? draft.addons.map((a) => (a.id === addon.id ? next : a)) : [...draft.addons, next] }));
  };
  return (
    <Form title={addon ? "Editar adicional" : "Novo adicional"} onClose={onClose} onSubmit={submit}>
      <ModulePicker modules={modules} value={f.moduleId}
        onChange={(id, m) => set({ moduleId: id, label: f.label.trim() || (m?.name ?? ""), description: f.description.trim() || (m?.description ?? "") })} />
      <Field label="Nome no site"><input className={inputClass} required value={f.label} onChange={(e) => set({ label: e.target.value })} placeholder="Ex.: Domínio próprio" /></Field>
      <Field label="Descrição"><textarea className={inputClass} rows={2} value={f.description} onChange={(e) => set({ description: e.target.value })} /></Field>
      <div className="grid grid-cols-2 gap-3">
        <Field label="Cobrança"><Select options={BILLINGS} value={f.billing} onChange={(e) => set({ billing: e.target.value })} /></Field>
        <Field label="Preço (R$)"><input className={inputClass} inputMode="decimal" disabled={f.billing === "consulta"} value={f.price} onChange={(e) => set({ price: e.target.value })} /></Field>
        <Field label="Ícone"><Select options={Object.fromEntries(ICONS.map((i) => [i, i]))} value={f.icon} onChange={(e) => set({ icon: e.target.value })} /></Field>
        <Field label="Link (opcional)"><input className={inputClass} placeholder="/produtos/sites" value={f.href} onChange={(e) => set({ href: e.target.value })} /></Field>
      </div>
    </Form>
  );
}
