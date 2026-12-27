"use client";

// Grade genérica das tabelas do produto: busca, ordem, página, edição por célula, criação e exclusão.
import { keepPreviousData, useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { useEffect, useState } from "react";
import { toast } from "sonner";
import { mutate, query, rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { DB_TABLES, display, slugify, type DbColumn, type DbDeletePreview, type DbPage, type DbRow } from "@/lib/gestao/database";
import { cn } from "@/lib/utils";
import { Btn, Card, Field, Modal, Page, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";

type Editing = { row: DbRow; index: number };

export function DatabaseScreen({ table }: { table: string }) {
  const [typed, setTyped] = useState("");
  const [search, setSearch] = useState("");
  const [sort, setSort] = useState<{ key: string; desc: boolean } | null>(null);
  const [page, setPage] = useState(0);
  const [openId, setOpenId] = useState<string | null>(null);
  const [editing, setEditing] = useState<Editing | null>(null);
  const [creating, setCreating] = useState(false);
  const [deleting, setDeleting] = useState<{ row: DbRow; preview: DbDeletePreview } | null>(null);
  const { busy, run } = useAction();

  useEffect(() => {
    const timer = setTimeout(() => {
      setSearch(typed);
      setPage(0);
    }, 400);
    return () => clearTimeout(timer);
  }, [typed]);

  const q = useQuery({
    queryKey: ["imobDb", table, search, sort, page],
    queryFn: () => query<DbPage>(`${P.ns}:adminDbRows`, { table, search, desc: sort?.desc ?? false, page, ...(sort ? { sort: sort.key } : {}) }),
    placeholderData: keepPreviousData,
    refetchInterval: 15_000,
  });
  const counts = useQuery({
    queryKey: ["imobDbCounts"],
    queryFn: () => query<{ key: string; count: number }[]>(`${P.ns}:adminDbTables`),
    refetchInterval: 15_000,
  });
  const data = q.data;
  const pages = data ? Math.max(1, Math.ceil(data.total / data.pageSize)) : 1;

  // Excluiu a última linha da página: volta uma.
  if (data && !q.isPlaceholderData && !data.rows.length && page > 0) setPage(page - 1);

  const save = (row: DbRow, column: DbColumn, value: unknown) =>
    run(async () => (await mutate(`${P.ns}:adminDbSave`, { table, id: row.id, values: { [column.key]: value } }), true), "Salvo.");

  const edit = (row: DbRow, index: number) => {
    const column = data!.columns[index];
    if (column.type === "bool" && column.editable && !row.locked) {
      if (window.confirm(`${row.title}\n\n${row.cells[index] === true ? "Desmarcar" : "Marcar"} "${column.label}"?`)) {
        void save(row, column, row.cells[index] !== true);
      }
      return;
    }
    setEditing({ row, index });
  };

  // Cresce → decresce → ordem padrão.
  const sortBy = (key: string) => {
    setSort(sort?.key !== key ? { key, desc: false } : sort.desc ? null : { key, desc: true });
    setPage(0);
  };

  const askDelete = async (row: DbRow) => {
    try {
      setDeleting({ row, preview: await query<DbDeletePreview>(`${P.ns}:adminDbDeletePreview`, { table, id: row.id }) });
      setOpenId(null);
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  const open = data?.rows.find((r) => r.id === openId);
  const label = DB_TABLES.find(([key]) => key === table)?.[1] ?? "";

  return (
    <Page title={`${P.name} · ${label}`} subtitle="Banco de dados (produção)"
      actions={<Btn variant="ghost" loading={q.isFetching} onClick={() => void q.refetch()}>Atualizar</Btn>}>
      <div className="flex flex-wrap gap-2">
        {DB_TABLES.map(([key, name]) => (
          <Link key={key} href={`/gestao/banco-de-dados/${key}`}
            className={cn("rounded-full border px-3 py-1 text-xs", key === table ? "border-primary bg-primary/15 font-semibold" : "border-border text-muted-foreground")}>
            {name} {counts.data?.find((c) => c.key === key)?.count ?? ""}
          </Link>
        ))}
      </div>
      <div className="flex gap-2">
        <input className={inputClass} placeholder="Buscar" aria-label="Buscar" value={typed} onChange={(e) => setTyped(e.target.value)} />
        {data?.createMode && <Btn onClick={() => setCreating(true)}>Novo</Btn>}
      </div>
      {data?.note && <p className="text-xs text-muted-foreground">{data.note}</p>}
      <QueryState q={q} />
      {data && (
        <>
          <Card className="max-h-[70vh] overflow-auto p-0">
            <table className="w-full text-sm">
              <thead className="sticky top-0 bg-card">
                <tr>
                  <th className="w-10" />
                  {data.columns.map((c) => (
                    <th key={c.key} className="whitespace-nowrap border-b border-l border-border px-2 py-2 text-left text-xs text-muted-foreground">
                      <button type="button" disabled={c.type === "json"} className="cursor-pointer font-bold" onClick={() => sortBy(c.key)}>
                        {c.label}{sort?.key === c.key ? (sort.desc ? " ↓" : " ↑") : ""}
                      </button>
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {data.rows.map((row) => (
                  <tr key={row.id} className="border-b border-border">
                    <td className="text-center">
                      <button type="button" className="cursor-pointer px-2 py-1" aria-label={`Abrir ${row.title}`} onClick={() => setOpenId(row.id)}>
                        {row.locked ? "🔒" : "⤢"}
                      </button>
                    </td>
                    {data.columns.map((c, i) => (
                      <td key={c.key} className="border-l border-border p-0">
                        <button type="button" disabled={busy} onClick={() => edit(row, i)}
                          className="block h-10 w-full min-w-32 max-w-72 cursor-pointer truncate px-2 text-left hover:bg-muted">
                          {c.type === "bool" ? (row.cells[i] === true ? "☑" : "☐") : display(c, row.cells[i])}
                        </button>
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
            {!data.rows.length && <p className="p-4 text-sm text-muted-foreground">Nenhum registro.</p>}
          </Card>
          <div className="flex items-center justify-end gap-2 text-xs text-muted-foreground">
            {data.total} registro(s) · página {page + 1} de {pages}
            <Btn variant="ghost" aria-label="Página anterior" disabled={page === 0} onClick={() => setPage(page - 1)}>‹</Btn>
            <Btn variant="ghost" aria-label="Próxima página" disabled={page + 1 >= pages} onClick={() => setPage(page + 1)}>›</Btn>
          </div>
        </>
      )}

      {data && open && !editing && (
        <Modal open onClose={() => setOpenId(null)} title={open.title} wide>
          <div className="space-y-2">
            {data.columns.map((c, i) => (
              <button key={c.key} type="button" onClick={() => edit(open, i)} className="flex w-full cursor-pointer gap-3 py-1 text-left text-sm hover:bg-muted">
                <span className="w-40 shrink-0 text-muted-foreground">{c.label}</span>
                <span className="min-w-0 flex-1 whitespace-pre-wrap break-words">{display(c, open.cells[i]) || "Vazio"}</span>
              </button>
            ))}
            {data.canDelete && !open.locked && <Btn variant="danger" onClick={() => void askDelete(open)}>Excluir</Btn>}
          </div>
        </Modal>
      )}
      {data && editing && (
        <CellModal data={data} editing={editing} busy={busy} onClose={() => setEditing(null)}
          onSave={async (value) => {
            if (await save(editing.row, data.columns[editing.index], value)) setEditing(null);
          }} />
      )}
      {deleting && <DeleteModal table={table} {...deleting} onClose={() => setDeleting(null)} />}
      {data && creating && data.createMode === "row" && <NewRowModal table={table} data={data} onClose={() => setCreating(false)} />}
      {creating && data?.createMode === "tenant" && <NewClientModal onClose={() => setCreating(false)} />}
    </Page>
  );
}

/** Campo de edição conforme o tipo da coluna. `group` limita relações ao cliente dono (imóvel do lead). */
function ValueInput({ column, value, group, onChange }: { column: DbColumn; value: string; group?: string; onChange: (v: string) => void }) {
  if (column.type === "select" || column.type === "relation") {
    const options = (column.options ?? []).filter((o) => !group || !o.group || o.group === group);
    return <Select placeholder="—" value={value} onChange={(e) => onChange(e.target.value)} options={Object.fromEntries(options.map((o) => [o.value, o.label ?? o.value]))} />;
  }
  if (["longtext", "urls", "json"].includes(column.type)) {
    return <textarea className={inputClass} rows={6} value={value} onChange={(e) => onChange(e.target.value)} />;
  }
  const hint: Record<string, string> = { color: "#RRGGBB", url: "https://" };
  const type = column.type === "date" ? "date" : column.type === "month" ? "month" : "text";
  return <input className={inputClass} type={type} placeholder={hint[column.type]} value={value} onChange={(e) => onChange(e.target.value)} />;
}

function CellModal({ data, editing: { row, index }, busy, onSave, onClose }:
  { data: DbPage; editing: Editing; busy: boolean; onSave: (v: string) => void; onClose: () => void }) {
  const column = data.columns[index];
  const original = String(row.cells[index] ?? "");
  const [value, setValue] = useState(original);
  const tenant = data.columns.findIndex((c) => c.key === "tenant_id");
  if (!column.editable || row.locked) {
    return (
      <Modal open onClose={onClose} title={column.label} wide>
        <p className="whitespace-pre-wrap break-words text-sm">{display(column, row.cells[index]) || "Vazio"}</p>
      </Modal>
    );
  }
  return (
    <Modal open onClose={onClose} title={`${column.label} · ${row.title}`}>
      <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); if (value === original) onClose(); else onSave(value); }}>
        <ValueInput column={column} value={value} group={tenant < 0 ? undefined : String(row.cells[tenant])} onChange={setValue} />
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}

function DeleteModal({ table, row, preview, onClose }: { table: string; row: DbRow; preview: DbDeletePreview; onClose: () => void }) {
  const [typed, setTyped] = useState("");
  const { busy, run } = useAction();
  const need = preview.requireText?.trim();
  const remove = async () => {
    const ok = await run(async () => (await mutate(`${P.ns}:adminDbDelete`, { table, id: row.id, confirm: typed.trim() }), true), "Registro excluído.");
    if (ok) onClose();
  };
  return (
    <Modal open onClose={onClose} title={`Excluir ${preview.title || row.title}?`}>
      <div className="space-y-3 text-sm">
        {preview.blocked ? (
          <p className="text-red-500">{preview.blocked}</p>
        ) : (
          <>
            {preview.warning && <p className="text-amber-500">{preview.warning}</p>}
            {!!preview.cascade?.length && (
              <div>
                <p>Também será apagado:</p>
                <ul className="list-disc pl-5">{preview.cascade.map((c) => <li key={c.label}>{c.count} · {c.label}</li>)}</ul>
              </div>
            )}
            <p>Não dá para desfazer.</p>
            {need && (
              <Field label={`Digite "${need}" para confirmar`}>
                <input className={inputClass} value={typed} onChange={(e) => setTyped(e.target.value)} />
              </Field>
            )}
            <Btn variant="danger" loading={busy} disabled={!!need && typed.trim() !== need} onClick={() => void remove()}>Excluir</Btn>
          </>
        )}
      </div>
    </Modal>
  );
}

function NewRowModal({ table, data, onClose }: { table: string; data: DbPage; onClose: () => void }) {
  const [values, setValues] = useState<Record<string, string | boolean>>({});
  const { busy, run } = useAction();
  const set = (key: string, v: string | boolean) =>
    // Trocar o cliente invalida o imóvel escolhido.
    setValues((old) => ({ ...old, [key]: v, ...(key === "tenant_id" ? { property_id: "" } : {}) }));
  const create = async (e: React.FormEvent) => {
    e.preventDefault();
    const filled = Object.fromEntries(Object.entries(values).filter(([, v]) => v === true || (typeof v === "string" && v.trim())));
    const ok = await run(async () => (await mutate(`${P.ns}:adminDbSave`, { table, values: filled }), true), "Registro criado.");
    if (ok) onClose();
  };
  return (
    <Modal open onClose={onClose} title={`Novo · ${data.label}`} wide>
      <form className="space-y-3" onSubmit={create}>
        {data.columns.filter((c) => c.creatable).map((c) =>
          c.type === "bool" ? (
            <label key={c.key} className="flex cursor-pointer items-center gap-2 text-sm">
              <input type="checkbox" className="size-4" checked={values[c.key] === true} onChange={(e) => set(c.key, e.target.checked)} /> {c.label}
            </label>
          ) : (
            <Field key={c.key} label={`${c.label}${c.required ? " *" : ""}`}>
              <ValueInput column={c} value={String(values[c.key] ?? "")} group={String(values.tenant_id ?? "")} onChange={(v) => set(c.key, v)} />
            </Field>
          ),
        )}
        <Btn type="submit" loading={busy}>Criar</Btn>
      </form>
    </Modal>
  );
}

/** Cria o cliente e o login de dono dele (mesmo fluxo do cadastro no app atual). */
function NewClientModal({ onClose }: { onClose: () => void }) {
  const [f, setF] = useState({ name: "", slug: "", email: "", password: "", whatsapp: "", city: "", monthlyFee: "" });
  const [saving, setSaving] = useState(false);
  const { run } = useAction();
  const slug = slugify(f.slug || f.name);
  const ready = !!f.name.trim() && slug.length >= 3 && f.email.includes("@") && f.password.length >= 6;

  const create = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!ready || saving) return;
    setSaving(true);
    const ok = await run(async () => {
      const fee = Number(f.monthlyFee.replace(/\./g, "").replace(",", ".")) || 0;
      const name = f.name.trim(), email = f.email.trim();
      const tenant = await mutate<{ name: string; slug: string }>("imob:adminCreateTenant", {
        name, slug, ownerName: name, email, whatsapp: f.whatsapp.trim(), city: f.city.trim(),
        ...(fee > 0 ? { monthlyFee: fee.toFixed(2) } : {}), startedAt: new Date().toLocaleDateString("sv-SE"),
      });
      try {
        await rest("POST", "/auth/register", {
          email, password: f.password, role: "imobgrowth_admin", username: `imob-${tenant.slug}`, organizationSlug: tenant.slug,
        });
      } catch (error) {
        // O cliente já existe: fecha para não tentar criar de novo.
        toast.error(`O cliente "${tenant.name}" foi criado, mas o login falhou: ${(error as Error).message}. Ajuste o e-mail/senha em Gerenciar.`);
        return true;
      }
      toast.success("Cliente criado.");
      return true;
    });
    setSaving(false);
    if (ok) onClose();
  };

  const input = (label: string, k: keyof typeof f, type = "text") => (
    <Field label={label}>
      <input className={inputClass} type={type} autoComplete={type === "password" ? "new-password" : "off"} value={f[k]} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
    </Field>
  );

  return (
    <Modal open onClose={onClose} title="Novo cliente">
      <form className="space-y-3" onSubmit={create}>
        {input("Nome *", "name")}
        {input("Slug do site (opcional)", "slug")}
        {slug && <p className="text-xs text-muted-foreground">Site: /imoveis/{slug}</p>}
        {input("E-mail do login *", "email", "email")}
        {input("Senha (mín. 6) *", "password", "password")}
        {input("WhatsApp", "whatsapp")}
        {input("Cidade", "city")}
        {input("Mensalidade (R$)", "monthlyFee")}
        <Btn type="submit" loading={saving} disabled={!ready}>Criar cliente</Btn>
      </form>
    </Modal>
  );
}
