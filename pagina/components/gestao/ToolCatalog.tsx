"use client";

// Ferramentas e servidores, seus planos e o vínculo com os módulos (business_tool_catalog.dart e BizToolDialog).
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { list, str, type Obj } from "@/lib/gestao/mapping";
import { money } from "@/lib/gestao/tenants";
import { Btn, Card, Field, Modal, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { Section, useSave } from "./mapping-parts";

const CATEGORY = { ferramenta: "Ferramenta / Software", servidor: "Servidor / VPS / Hospedagem" };
const PRICING = { mensal: "Assinatura mensal", uso: "Por uso (API / créditos)", gratuito: "Gratuito / open source", outro: "Outro" };
const CYCLE = { mensal: "Mensal", anual: "Anual", uso: "Por uso / créditos", unico: "Pagamento único" };

type Plan = { id: string; name: string; price: number; billing_cycle: string; features: string[]; is_active: boolean };
const plansOf = (tool: Obj) => list(tool.plans) as unknown as Plan[];
const activePlan = (tool: Obj) => plansOf(tool).find((p) => p.id === str(tool.plan_id)) ?? plansOf(tool).find((p) => p.is_active) ?? plansOf(tool)[0];
const number = (v: string) => Math.max(0, Number(v.trim().replace(/\.(?=\d{3}(\D|$))/g, "").replace(",", ".")) || 0);
const newId = () => `p${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`;

export function ToolCatalog({ tools }: { tools: Obj[] }) {
  const { busy, save } = useSave();
  const [editing, setEditing] = useState<Obj | null>(null);
  const total = (rows: Obj[]) => rows.reduce((sum, t) => sum + (Number(t.cost_monthly) || 0), 0);
  const servers = tools.filter((t) => t.category === "servidor");
  const software = tools.filter((t) => t.category !== "servidor");

  return (
    <Section title="Ferramentas e servidores" hint={`Servidores ${money(total(servers))} · ferramentas ${money(total(software))} · total ${money(total(tools))}/mês`}
      action={
        <div className="flex gap-2">
          <Btn variant="ghost" onClick={() => setEditing({ category: "servidor", pricing_model: "mensal" })}>Novo servidor</Btn>
          <Btn variant="ghost" onClick={() => setEditing({ category: "ferramenta", pricing_model: "mensal" })}>Nova ferramenta</Btn>
        </div>
      }>
      {!tools.length && <p className="text-sm text-muted-foreground">Nada cadastrado.</p>}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {tools.map((t) => (
          <Card key={str(t.id)} className="space-y-1 text-sm">
            <p className="font-semibold">{str(t.name)}</p>
            <p className="text-xs text-muted-foreground">
              {t.category === "servidor" ? "Servidor" : "Ferramenta"}{str(t.provider) && ` · ${str(t.provider)}`} · {money(Number(t.cost_monthly) || 0)}/mês
              {activePlan(t) ? ` · plano ${activePlan(t).name}` : ""}
            </p>
            {!!str(t.notes) && <p className="line-clamp-2 text-muted-foreground">{str(t.notes)}</p>}
            <div className="flex gap-2">
              <Btn variant="ghost" onClick={() => setEditing(t)}>Editar</Btn>
              <Btn variant="danger" disabled={busy} onClick={() => {
                if (window.confirm(`Excluir "${str(t.name)}"?`)) void save(() => mutate("alinhamento:removeBusiness", { entity: "tool", id: t.id }), "Excluído.");
              }}>Excluir</Btn>
            </div>
          </Card>
        ))}
      </div>
      {editing && <ToolModal tool={editing} onClose={() => setEditing(null)} />}
    </Section>
  );
}

function ToolModal({ tool, onClose }: { tool: Obj; onClose: () => void }) {
  const { busy, save } = useSave();
  const [form, setForm] = useState({
    category: str(tool.category) || "ferramenta", name: str(tool.name), provider: str(tool.provider),
    pricing_model: str(tool.pricing_model) || "mensal", cost_monthly: Number(tool.cost_monthly) ? String(tool.cost_monthly) : "", notes: str(tool.notes),
  });
  const [plans, setPlans] = useState<Plan[]>(plansOf(tool));
  const set = (patch: Partial<typeof form>) => setForm((f) => ({ ...f, ...patch }));
  const setPlan = (i: number, patch: Partial<Plan>) => setPlans((all) => all.map((p, n) => (n === i ? { ...p, ...patch } : p)));

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await save(() => mutate("alinhamento:saveBusiness", {
      ...(tool.id ? { id: tool.id } : {}), entity: "tool", ...form, cost_monthly: number(form.cost_monthly),
      cost_unit: Number(tool.cost_unit) || 0, unit_name: str(tool.unit_name), plans: plans.filter((p) => p.name.trim()),
    }));
    if (ok) onClose();
  };

  return (
    <Modal open onClose={onClose} title={tool.id ? `Editar · ${str(tool.name)}` : "Novo cadastro"} wide>
      <form className="space-y-3" onSubmit={submit}>
        <Field label="Tipo"><Select options={CATEGORY} value={form.category} onChange={(e) => set({ category: e.target.value })} /></Field>
        <Field label="Nome"><input className={inputClass} required value={form.name} onChange={(e) => set({ name: e.target.value })} /></Field>
        <Field label="Provedor"><input className={inputClass} value={form.provider} onChange={(e) => set({ provider: e.target.value })} /></Field>
        <Field label="Precificação"><Select options={PRICING} value={form.pricing_model} onChange={(e) => set({ pricing_model: e.target.value })} /></Field>
        <Field label="Custo por mês (R$)"><input className={inputClass} inputMode="decimal" value={form.cost_monthly} onChange={(e) => set({ cost_monthly: e.target.value })} /></Field>
        <Field label="Observações"><textarea className={inputClass} rows={2} value={form.notes} onChange={(e) => set({ notes: e.target.value })} /></Field>
        <div className="space-y-2">
          <p className="text-sm font-semibold">Planos</p>
          {plans.map((p, i) => (
            <div key={p.id} className="grid gap-2 rounded-lg border border-border p-2 sm:grid-cols-3">
              <input className={inputClass} placeholder="Nome do plano" aria-label="Nome do plano" value={p.name} onChange={(e) => setPlan(i, { name: e.target.value })} />
              <input className={inputClass} type="number" min={0} step="0.01" aria-label="Preço (R$)" value={p.price} onChange={(e) => setPlan(i, { price: Number(e.target.value) || 0 })} />
              <Select options={CYCLE} aria-label="Ciclo" value={p.billing_cycle} onChange={(e) => setPlan(i, { billing_cycle: e.target.value })} />
              <input className={`${inputClass} sm:col-span-3`} placeholder="Recursos, limites ou especificações (separados por vírgula)" aria-label="Recursos"
                defaultValue={p.features.join(", ")} onChange={(e) => setPlan(i, { features: e.target.value.split(",").map((f) => f.trim()).filter(Boolean) })} />
              <label className="flex cursor-pointer items-center gap-2 text-sm">
                <input type="radio" name="ativo" className="size-4" checked={p.is_active} onChange={() => {
                  setPlans((all) => all.map((x, n) => ({ ...x, is_active: n === i })));
                  set({ cost_monthly: String(p.price) });
                }} />
                Plano em uso
              </label>
              <Btn type="button" variant="ghost" onClick={() => setPlans((all) => all.filter((_, n) => n !== i))}>Remover plano</Btn>
            </div>
          ))}
          <Btn type="button" variant="ghost" onClick={() => setPlans((all) => [...all, { id: newId(), name: "", price: 0, billing_cycle: "mensal", features: [], is_active: !all.length }])}>
            Adicionar plano
          </Btn>
        </div>
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}

type Linked = { tool_id: string; plan_id: string; plan_name: string; cost_monthly: number };

/** `module.tools[].id` é o id da ferramenta; o servidor regrava a lista inteira. */
export function ModuleToolsModal({ module, tools, onClose }: { module: Obj; tools: Obj[]; onClose: () => void }) {
  const { busy, save } = useSave();
  const [linked, setLinked] = useState<Linked[]>(() => list(module.tools).map((t) => ({
    tool_id: str(t.id), plan_id: str(t.plan_id), plan_name: str(t.plan_name), cost_monthly: Number(t.cost_monthly) || 0,
  })));
  const tool = (id: string) => tools.find((t) => str(t.id) === id);
  const set = (i: number, patch: Partial<Linked>) => setLinked((all) => all.map((l, n) => (n === i ? { ...l, ...patch } : l)));
  const available = tools.filter((t) => !linked.some((l) => l.tool_id === str(t.id)));

  const add = (id: string) => {
    const t = tool(id);
    if (!t) return;
    const plan = activePlan(t);
    setLinked((all) => [...all, { tool_id: id, plan_id: plan?.id ?? "", plan_name: plan?.name ?? "", cost_monthly: plan?.price ?? (Number(t.cost_monthly) || 0) }]);
  };

  return (
    <Modal open onClose={onClose} title={`Ferramentas · ${str(module.name)}`} wide>
      <div className="space-y-3">
        {!linked.length && <p className="text-sm text-muted-foreground">Conecte ferramentas para escolher o plano e somar o custo do módulo.</p>}
        {linked.map((l, i) => {
          const plans = plansOf(tool(l.tool_id) ?? {});
          return (
            <div key={l.tool_id} className="grid gap-2 rounded-lg border border-border p-2 sm:grid-cols-4">
              <p className="self-center text-sm font-semibold">{str(tool(l.tool_id)?.name) || "Ferramenta"}</p>
              <Select aria-label="Plano" placeholder="Sem plano" options={Object.fromEntries(plans.map((p) => [p.id, `${p.name} · ${money(p.price)}`]))} value={l.plan_id}
                onChange={(e) => {
                  const plan = plans.find((p) => p.id === e.target.value);
                  set(i, { plan_id: plan?.id ?? "", plan_name: plan?.name ?? "", ...(plan ? { cost_monthly: plan.price } : {}) });
                }} />
              <input className={inputClass} type="number" min={0} step="0.01" aria-label="Custo por mês" value={l.cost_monthly} onChange={(e) => set(i, { cost_monthly: Number(e.target.value) || 0 })} />
              <Btn variant="ghost" onClick={() => setLinked((all) => all.filter((_, n) => n !== i))}>Desconectar</Btn>
            </div>
          );
        })}
        {!!available.length && (
          <Select aria-label="Conectar ferramenta" placeholder="Conectar ferramenta…" options={Object.fromEntries(available.map((t) => [str(t.id), str(t.name)]))} value=""
            onChange={(e) => add(e.target.value)} />
        )}
        <p className="text-sm">Custo das ferramentas: <strong>{money(linked.reduce((sum, l) => sum + l.cost_monthly, 0))}/mês</strong></p>
        <Btn loading={busy} onClick={async () => {
          if (await save(() => mutate("alinhamento:saveBusiness", { ...module, entity: "module", tools: linked }))) onClose();
        }}>Salvar</Btn>
      </div>
    </Modal>
  );
}
