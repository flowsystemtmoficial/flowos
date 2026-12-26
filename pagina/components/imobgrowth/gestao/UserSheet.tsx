"use client";

// Ficha lateral do usuário e a edição dos dados de acesso.
import { MessageCircle, Pencil, Power, SlidersHorizontal, Trash2 } from "lucide-react";
import { useState } from "react";
import { Sheet, SheetContent, SheetDescription, SheetTitle } from "@/components/ui/sheet";
import { getSession, rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import type { AdminTenant } from "@/lib/imob-gestao/tenants";
import { BROKER, MANAGER, ROLES, USAGE, linkUser, roleLabel, seenLabel, updateUser, usageOf, type User } from "@/lib/imob-gestao/users";
import { Btn, Field, Modal, Pill, Select, inputClass } from "../app/ui";
import { Avatar } from "./parts";

const date = (at: number | null) => (at ? new Date(at).toLocaleDateString("pt-BR") : "—");

type Props = {
  user: User;
  now: number;
  tenants: AdminTenant[];
  /** Cliente atual; vazio em conta sem vínculo. */
  tenant?: AdminTenant;
  logoUrl?: string | null;
  /** WhatsApp do cliente: o usuário não tem telefone próprio. */
  whatsapp: string | null;
  lastManager: boolean;
  onClose: () => void;
  onEdit: () => void;
  onScreens: () => void;
};

export function UserSheet({ user: u, now, tenants, tenant, logoUrl, whatsapp, lastManager, onClose, onEdit, onScreens }: Props) {
  const { busy, run } = useAction();
  const self = u.email.toLowerCase() === getSession()?.email.toLowerCase();
  const usage = USAGE[usageOf(u, now)];

  const remove = () => {
    const warn = [
      `${u.name}\n${u.email}`,
      u.extraOnly ? "A conta é de outro produto: só o acesso a esta plataforma será removido." : "A conta será apagada. Não dá para desfazer.",
      lastManager ? "É o único gestor deste cliente, que ficará sem login." : "",
    ].filter(Boolean).join("\n\n");
    if (!window.confirm(`${u.extraOnly ? "Remover acesso?" : "Excluir usuário?"}\n\n${warn}`)) return;
    void run(
      // Conta de outro produto sai pelo desvínculo, que também solta a equipe e os atendimentos.
      () => (u.extraOnly ? linkUser({ userId: u.id, tenantId: null }) : rest("DELETE", `/auth/users/${u.id}`)),
      u.extraOnly ? "Acesso removido." : "Usuário excluído.",
    );
  };

  const facts: [string, string][] = [
    ["Cargo", roleLabel(u)],
    ["Atividade", seenLabel(u, now)],
    ["Conta criada em", date(u.createdAt)],
  ];

  return (
    <Sheet open onOpenChange={(v) => !v && onClose()}>
      <SheetContent className="flex w-full flex-col gap-5 overflow-y-auto border-border text-foreground sm:max-w-md">
        <div className="flex items-center gap-3 pr-8">
          <Avatar name={u.name} url={u.photoUrl || logoUrl} />
          <div className="min-w-0">
            <SheetTitle className="truncate">{u.name}</SheetTitle>
            <SheetDescription className="truncate">{u.email}</SheetDescription>
          </div>
        </div>

        <div>{u.isAdmin ? <Pill color="#A78BFA">Admin</Pill> : <Pill color={usage.color}>{usage.one}</Pill>}</div>

        <dl className="divide-y divide-border rounded-xl border border-border">
          {facts.map(([label, value]) => (
            <div key={label} className="flex justify-between gap-3 px-3 py-2 text-sm">
              <dt className="text-muted-foreground">{label}</dt>
              <dd className="truncate text-right font-medium">{value}</dd>
            </div>
          ))}
        </dl>

        {u.isAdmin ? (
          <p className="text-sm text-muted-foreground">Conta de administrador da plataforma. Aqui ela é só para consulta.</p>
        ) : (
          <>
            <LinkSection user={u} tenants={tenants} tenant={tenant} lastManager={lastManager} />

            <div className="grid gap-2">
              {whatsapp && (
                <a href={whatsapp} target="_blank" rel="noreferrer"
                  className="inline-flex items-center justify-center gap-2 rounded-lg bg-primary px-3.5 py-2 text-sm font-semibold text-primary-foreground hover:opacity-90">
                  <MessageCircle className="size-4" /> WhatsApp do cliente
                </a>
              )}
              <Btn variant="ghost" onClick={onEdit}><Pencil className="size-4" /> Editar dados e senha</Btn>
              <Btn variant="ghost" onClick={onScreens}><SlidersHorizontal className="size-4" /> Telas deste usuário</Btn>
              <Btn variant="ghost" loading={busy}
                onClick={() => {
                  const elsewhere = !(u.mainRole in ROLES) || u.extraOnly;
                  if (u.active && elsewhere && !window.confirm(`Desativar ${u.email}?\n\nA conta para de entrar em todos os produtos, não só no ImobGrowth.`)) return;
                  void run(() => updateUser(u, { active: !u.active }), u.active ? "Usuário desativado." : "Usuário ativado!");
                }}>
                <Power className="size-4" /> {u.active ? "Desativar" : "Ativar"}
              </Btn>
            </div>

            {!self && (
              <Btn variant="danger" className="mt-auto" disabled={busy} onClick={remove}>
                <Trash2 className="size-4" /> {u.extraOnly ? "Remover acesso" : "Excluir usuário"}
              </Btn>
            )}
          </>
        )}
      </SheetContent>
    </Sheet>
  );
}

function LinkSection({ user: u, tenants, tenant, lastManager }: { user: User; tenants: AdminTenant[]; tenant?: AdminTenant; lastManager: boolean }) {
  const [tenantId, setTenantId] = useState(tenant?.id ?? "");
  const [role, setRole] = useState(u.role in ROLES ? u.role : BROKER);
  const { busy, run } = useAction();
  const unchanged = tenantId === (tenant?.id ?? "") && (!tenant || role === u.role);

  const save = (target: string | null) => {
    const leaving = !!tenant && target !== tenant.id;
    const losesManager = lastManager && (leaving || role !== MANAGER);
    const warn = [
      leaving ? `${u.name} sai de ${tenant.name}. Os atendimentos abertos e as tarefas pendentes ficam sem responsável.` : "",
      losesManager ? "É o único gestor deste cliente, que ficará sem gestor." : "",
    ].filter(Boolean).join("\n\n");
    if (warn && !window.confirm(`${target ? "Alterar vínculo?" : "Desvincular?"}\n\n${warn}`)) return;
    void run(() => linkUser({ userId: u.id, tenantId: target, role }), target ? "Vínculo salvo." : "Usuário desvinculado.");
  };

  return (
    <div className="space-y-2 rounded-xl border border-border p-3">
      <div className="text-xs font-bold uppercase text-muted-foreground">Vínculo</div>
      <Field label="Cliente">
        <Select placeholder="Escolha o cliente" options={Object.fromEntries(tenants.map((t) => [t.id, t.name]))} value={tenantId} onChange={(e) => setTenantId(e.target.value)} />
      </Field>
      <Field label="Cargo"><Select options={ROLES} value={role} onChange={(e) => setRole(e.target.value)} /></Field>
      <div className="flex justify-between gap-2">
        {tenant ? <Btn variant="ghost" disabled={busy} onClick={() => save(null)}>Desvincular</Btn> : <span />}
        <Btn loading={busy} disabled={!tenantId || unchanged} onClick={() => save(tenantId)}>Salvar</Btn>
      </div>
    </div>
  );
}

/** Vincula a um cliente uma conta FlowOS que já existe, pelo e-mail. */
export function LinkModal({ tenant, users, onClose }: { tenant: AdminTenant; users: User[]; onClose: () => void }) {
  const [email, setEmail] = useState("");
  const [role, setRole] = useState(BROKER);
  const { busy, run } = useAction();

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const value = email.trim().toLowerCase();
    const current = users.find((u) => u.email.toLowerCase() === value);
    if (current?.slug && current.slug !== tenant.slug.toLowerCase() &&
      !window.confirm(`${value} já está em outro cliente.\n\nMover para ${tenant.name}? Os atendimentos abertos e as tarefas pendentes de lá ficam sem responsável.`)) return;
    const ok = await run(() => linkUser({ email: value, tenantId: tenant.id, role }), "Usuário vinculado!");
    if (ok) onClose();
  };

  return (
    <Modal open onClose={onClose} title={`Vincular usuário · ${tenant.name}`}>
      <form className="space-y-3" onSubmit={submit}>
        <Field label="E-mail da conta *"><input className={inputClass} type="email" required autoFocus value={email} onChange={(e) => setEmail(e.target.value)} /></Field>
        <Field label="Cargo"><Select options={ROLES} value={role} onChange={(e) => setRole(e.target.value)} /></Field>
        <p className="text-xs text-muted-foreground">A conta precisa existir. Se for de outro produto, o acesso a ele continua.</p>
        <Btn type="submit" loading={busy}>Vincular</Btn>
      </form>
    </Modal>
  );
}

export function EditModal({ user, onClose }: { user: User; onClose: () => void }) {
  const [name, setName] = useState(user.name);
  const [email, setEmail] = useState(user.email);
  const [password, setPassword] = useState("");
  const [role, setRole] = useState(user.mainRole);
  const { busy, run } = useAction();

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await run(async () => {
      await updateUser(user, { email: email.trim().toLowerCase(), username: name.trim(), role, ...(password ? { password } : {}) });
      return true;
    }, "Usuário atualizado!");
    if (ok) onClose();
  };

  return (
    <Modal open onClose={onClose} title="Editar usuário">
      <form className="space-y-3" onSubmit={submit}>
        <Field label="Nome / Usuário"><input className={inputClass} value={name} onChange={(e) => setName(e.target.value)} /></Field>
        <Field label="E-mail *"><input className={inputClass} type="email" required value={email} onChange={(e) => setEmail(e.target.value)} /></Field>
        <Field label="Nova senha (deixe em branco para manter)">
          <input className={inputClass} type="password" minLength={6} autoComplete="new-password" value={password} onChange={(e) => setPassword(e.target.value)} />
        </Field>
        {user.mainRole in ROLES && (
          <Field label="Perfil"><Select options={ROLES} value={role} onChange={(e) => setRole(e.target.value)} /></Field>
        )}
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}
