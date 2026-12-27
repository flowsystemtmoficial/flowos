"use client";

// Formulários de plano, linha da tabela e adicional.
import { useState } from "react";
import { toField, toNumber, type ModuleRow } from "@/lib/gestao/business";
import { BILLINGS, ICONS, normalize, uniqueId, type Addon, type Catalog, type Plan, type PlanRow } from "@/lib/gestao/plans";
import { SCREEN_GROUPS, SCREENS } from "@/lib/gestao/screens";
import { cn } from "@/lib/utils";
import { Btn, Field, Modal, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";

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

export function PlanModal({ plan, draft, onSave, onClose }: ModalProps & { plan: Plan | null }) {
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
      {input("Para quem é", "audience", `Ex.: ${P.audience} em crescimento`)}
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

export function RowModal({ row, draft, modules, onSave, onClose }: ModalProps & { row: PlanRow | null; modules: ModuleRow[] }) {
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

export function AddonModal({ addon, draft, modules, onSave, onClose }: ModalProps & { addon: Addon | null; modules: ModuleRow[] }) {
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
