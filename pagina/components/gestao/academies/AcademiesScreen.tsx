"use client";

import { Plus } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Btn, Card, Empty, Field, Modal, Page, Pill, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { money } from "@/lib/gestao/tenants";
import { Chips, Kpi } from "../parts";
import { lifecycleOf, monthlyFee, useAcademies, type Academy } from "./data";

const FILTERS: Record<string, (a: Academy) => boolean> = {
  Todas: () => true,
  Pagantes: (a) => a.lifecycleStatus === "active" && monthlyFee(a) > 0,
  "Em piloto": (a) => a.lifecycleStatus === "pilot",
  Atrasadas: (a) => !!a.isOverdue,
  Parcerias: (a) => a.lifecycleStatus === "partnership",
  Paradas: (a) => a.lifecycleStatus === "paused" || a.lifecycleStatus === "closed",
};

export function AcademiesScreen() {
  const q = useAcademies();
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState("Todas");
  const [creating, setCreating] = useState(false);
  const all = q.data ?? [];
  const term = search.trim().toLowerCase();
  const list = all.filter((a) => FILTERS[filter](a) && (!term || [a.name, a.slug, a.ownerName].some((v) => v?.toLowerCase().includes(term))));

  return (
    <Page title="Academias" subtitle="Cada academia cliente, o contrato e a situação dela"
      actions={<Btn onClick={() => setCreating(true)}><Plus className="size-4" /> Nova academia</Btn>}>
      <QueryState q={q} />
      {q.data && (
        <>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
            <Kpi label="MRR" value={money(all.reduce((s, a) => s + monthlyFee(a), 0))} />
            <Kpi label="Pagantes" value={all.filter(FILTERS.Pagantes).length} />
            <Kpi label="Em piloto" value={all.filter(FILTERS["Em piloto"]).length} />
            <Kpi label="Atrasadas" value={all.filter(FILTERS.Atrasadas).length} color={all.some((a) => a.isOverdue) ? "#EF4444" : undefined} />
          </div>
          <input className={inputClass} placeholder="Buscar por nome, endereço ou dono" value={search} onChange={(e) => setSearch(e.target.value)} />
          <Chips options={Object.fromEntries(Object.entries(FILTERS).map(([k, f]) => [k, `${k} ${all.filter(f).length}`]))} value={filter} onChange={setFilter} />
          {list.length === 0 && <Empty>Nenhuma academia encontrada.</Empty>}
          <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
            {list.map((a) => (
              <Link key={a.id} href={`/gestao/clientes/${a.slug}`}>
                <Card className="h-full space-y-2 transition hover:border-primary">
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <div className="truncate font-bold">{a.name}</div>
                      <div className="truncate text-xs text-muted-foreground">{a.ownerName || a.slug}</div>
                    </div>
                    <div className="flex shrink-0 gap-1">
                      {a.isOverdue && <Pill color="#EF4444">Atrasada</Pill>}
                      <Pill color={lifecycleOf(a).color}>{lifecycleOf(a).label}</Pill>
                    </div>
                  </div>
                  <div className="flex justify-between text-sm">
                    <span className="font-semibold">{money(monthlyFee(a))}/mês</span>
                    <span className="text-muted-foreground">
                      {a.lastSeenAt ? `usou o app em ${new Date(a.lastSeenAt).toLocaleDateString("pt-BR")}` : "sem uso recente"}
                    </span>
                  </div>
                </Card>
              </Link>
            ))}
          </div>
        </>
      )}
      {creating && <NewAcademy onClose={() => setCreating(false)} onCreated={() => void q.refetch()} />}
    </Page>
  );
}

const CONTRACTS = { commercial_pilot: "Piloto comercial", commercial_active: "Ativa", partnership: "Parceria (sem cobrança)" };

function NewAcademy({ onClose, onCreated }: { onClose: () => void; onCreated: () => void }) {
  const [form, setForm] = useState({
    name: "", slug: "", ownerName: "", phone: "", adminEmail: "", adminPassword: "", contractType: "commercial_pilot",
  });
  const { busy, run } = useAction();
  const set = (k: keyof typeof form) => (e: { target: { value: string } }) => setForm({ ...form, [k]: e.target.value });
  const input = (label: string, k: keyof typeof form, type = "text") => (
    <Field label={label}>
      <input className={inputClass} type={type} autoComplete="off" value={form[k]} onChange={set(k)} />
    </Field>
  );
  const ready = form.name.trim() && form.slug.trim() && form.adminEmail.trim() && form.adminPassword.length >= 6;
  const save = () =>
    void run(async () => {
      await mutate("organizations:onboardCt", { ...form, adminName: form.ownerName });
      onCreated();
      onClose();
    }, "Academia criada.");

  return (
    <Modal open onClose={onClose} title="Nova academia">
      <div className="space-y-3">
        {input("Nome da academia", "name")}
        {input("Endereço (slug): letras, números e hífen", "slug")}
        {input("Dono", "ownerName")}
        {input("WhatsApp", "phone")}
        {input("E-mail do administrador", "adminEmail", "email")}
        {input("Senha inicial (6 ou mais)", "adminPassword", "password")}
        <Field label="Contrato"><Select options={CONTRACTS} value={form.contractType} onChange={set("contractType")} /></Field>
        <Btn className="w-full" loading={busy} disabled={!ready} onClick={save}>Criar</Btn>
      </div>
    </Modal>
  );
}
