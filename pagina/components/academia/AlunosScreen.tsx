"use client";

import { Pencil, Plus } from "lucide-react";
import { useState } from "react";
import { Btn, Field, inputClass, Modal, Page, Pill, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { mutate } from "@/lib/academia/api";
import { cents } from "@/lib/academia/format";
import { Table, useAction, useFit } from "./kit";

type Student = {
  _id: string; name: string; email?: string | null; whatsapp?: string | null; phone?: string | null;
  status?: string; paymentStatus?: string; monthlyAmount?: number; discountAmount?: number; finalAmount?: number; dueDay?: number;
};
type Members = { page: Student[]; isDone: boolean };

const PAGE_SIZE = 20;
const STATUS = { active: "Ativo", suspended: "Pausado", inactive: "Desativado" };

function paymentPill(status?: string) {
  if (status === "late") return <Pill color="#E11D48">Atrasado</Pill>;
  if (status === "pending") return <Pill color="#eab308">Pendente</Pill>;
  if (status === "paid" || status === "regular") return <Pill color="#22c55e">Em dia</Pill>;
  return <Pill>{status ?? "—"}</Pill>;
}

function toForm(s: Student | null) {
  return {
    name: s?.name ?? "",
    email: s?.email ?? "",
    whatsapp: s?.whatsapp ?? s?.phone ?? "",
    monthlyAmount: s?.monthlyAmount ? String(s.monthlyAmount / 100) : "",
    dueDay: String(s?.dueDay ?? 10),
    status: s?.status ?? "active",
  };
}

function StudentForm({ student, onClose }: { student: Student | null; onClose: () => void }) {
  const initial = toForm(student);
  const [values, setValues] = useState(initial);
  const { busy, run } = useAction();
  const bind = (key: keyof typeof initial) => ({
    value: values[key],
    onChange: (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement>) => setValues({ ...values, [key]: e.target.value }),
  });

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    if (student) {
      if (values.status !== initial.status && values.status !== "active" &&
        !window.confirm(`Marcar ${student.name} como ${values.status === "suspended" ? "pausado" : "desativado"}? As mensalidades em aberto serão canceladas.`)) return;
    }
    // Na edição vai só o que mudou: campo ausente fica como está no servidor.
    const changed = Object.fromEntries(
      Object.entries(values).filter(([k, v]) => !student || v !== initial[k as keyof typeof initial]),
    ) as Partial<typeof values>;
    const data = {
      ...changed,
      ...(changed.monthlyAmount !== undefined ? { monthlyAmount: Number(changed.monthlyAmount) || 0 } : {}),
      ...(changed.dueDay !== undefined ? { dueDay: Number(changed.dueDay) } : {}),
    };
    const ok = await run(() => (student
      ? mutate("members:updateStudent", { id: student._id, ...data })
      : mutate("members:createStudent", { ...data, roles: ["student"] })));
    if (ok) onClose();
  }

  return (
    <Modal open onClose={onClose} title={student ? "Editar aluno" : "Novo aluno"}>
      <form onSubmit={submit} className="grid gap-3 sm:grid-cols-2">
        <Field label="Nome" className="sm:col-span-2"><input className={inputClass} required {...bind("name")} /></Field>
        <Field label="WhatsApp"><input className={inputClass} inputMode="tel" {...bind("whatsapp")} /></Field>
        <Field label="E-mail"><input className={inputClass} type="email" {...bind("email")} /></Field>
        <Field label="Mensalidade (R$)"><input className={inputClass} type="number" min="0" step="0.01" {...bind("monthlyAmount")} /></Field>
        <Field label="Dia do vencimento (1 a 28)"><input className={inputClass} type="number" min="1" max="28" required {...bind("dueDay")} /></Field>
        {student && <Field label="Situação"><Select options={STATUS} {...bind("status")} /></Field>}
        <div className="flex justify-end gap-2 sm:col-span-2">
          <Btn variant="ghost" onClick={onClose}>Cancelar</Btn>
          <Btn type="submit" loading={busy}>Salvar</Btn>
        </div>
      </form>
    </Modal>
  );
}

export default function AlunosScreen() {
  const [search, setSearch] = useState("");
  const [page, setPage] = useState(0);
  const [editing, setEditing] = useState<Student | "new" | null>(null);
  const q = useFit<Members>("members:listByCTPaginated", {
    roleFilter: "student", search, sortBy: "name_asc",
    paginationOpts: { numItems: PAGE_SIZE, cursor: String(page * PAGE_SIZE) },
  });

  return (
    <Page title="Alunos" actions={<Btn onClick={() => setEditing("new")}><Plus className="size-4" />Novo aluno</Btn>}>
      <input className={`${inputClass} max-w-sm`} placeholder="Buscar por nome, e-mail ou telefone" value={search}
        onChange={(e) => { setSearch(e.target.value); setPage(0); }} />
      <QueryState q={q} />
      {q.data && (
        <>
          <Table rows={q.data.page} empty="Nenhum aluno encontrado." columns={[
            { label: "Nome", render: (s) => s.name },
            { label: "Contato", render: (s) => s.whatsapp || s.phone || s.email || "—" },
            { label: "Mensalidade", right: true, render: (s) => cents(s.finalAmount) },
            { label: "Vence dia", right: true, render: (s) => s.dueDay ?? "—" },
            { label: "Pagamento", render: (s) => paymentPill(s.paymentStatus) },
            { label: "Situação", render: (s) => STATUS[s.status as keyof typeof STATUS] ?? s.status ?? "—" },
          ]} actions={(s) => (
            <Btn variant="ghost" className="px-2" aria-label={`Editar ${s.name}`} onClick={() => setEditing(s)}><Pencil className="size-4" /></Btn>
          )} />
          <div className="flex justify-end gap-2">
            <Btn variant="ghost" disabled={page === 0} onClick={() => setPage(page - 1)}>Anterior</Btn>
            <Btn variant="ghost" disabled={q.data.isDone} onClick={() => setPage(page + 1)}>Próxima</Btn>
          </div>
        </>
      )}
      {editing && <StudentForm student={editing === "new" ? null : editing} onClose={() => setEditing(null)} />}
    </Page>
  );
}
