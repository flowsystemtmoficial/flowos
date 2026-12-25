"use client";

import { useQuery } from "@tanstack/react-query";
import { Pencil, Power, SlidersHorizontal, Trash2 } from "lucide-react";
import { useState } from "react";
import { getSession, rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { DEMO_SLUG, isDemo, useTenants } from "@/lib/imob-gestao/tenants";
import { Btn, Card, Empty, Field, Modal, Page, Pill, QueryState, Select, inputClass } from "../app/ui";
import { OnboardingModal } from "./OnboardingModal";
import { Avatar, Kpi } from "./parts";
import { ScreenAccessModal, type ScreenTarget } from "./ScreenAccessModal";

const MANAGER = "imobgrowth_admin";
const BROKER = "imobgrowth_corretor";
const ROLES: Record<string, string> = { [MANAGER]: "Gestor", [BROKER]: "Corretor" };

type AuthUser = {
  id: number; username?: string; name?: string; email?: string; role?: string; organization_slug?: string | null;
  app?: string; extra_apps?: ({ app?: string } | string)[]; active?: boolean; photo_url?: string | null;
};
type User = {
  id: number; name: string; email: string; role: string; slug: string; rawSlug: string; active: boolean;
  photoUrl: string; extraOnly: boolean;
};

const extraApps = (u: AuthUser) => (u.extra_apps ?? []).map((e) => String(typeof e === "string" ? e : (e.app ?? "")).toLowerCase());

function toUser(u: AuthUser): User {
  const email = (u.email ?? "").trim();
  const role = (u.role ?? "").trim().toLowerCase() || "imobgrowth";
  const rawSlug = u.organization_slug ?? "";
  return {
    id: u.id, email, role, rawSlug, slug: rawSlug.trim().toLowerCase(),
    name: u.username ?? u.name ?? email.split("@")[0],
    active: u.active !== false, photoUrl: u.photo_url ?? "",
    extraOnly: (u.app ?? "").toLowerCase() !== "imobgrowth" && extraApps(u).includes("imobgrowth"),
  };
}

async function listUsers(): Promise<User[]> {
  const byEmail = new Map<string, User>();
  const add = (u: AuthUser) => {
    const key = (u.email ?? "").trim().toLowerCase();
    if (key && !byEmail.has(key)) byEmail.set(key, toUser(u));
  };
  (await rest<{ users: AuthUser[] }>("GET", "/auth/users?app=imobgrowth")).users.forEach(add);
  // Contas antigas sem o app gravado: procura também na lista geral.
  if (byEmail.size < 10) {
    (await rest<{ users: AuthUser[] }>("GET", "/auth/users")).users
      .filter((u) => u.app?.toLowerCase() === "imobgrowth" || u.role?.toLowerCase().startsWith("imobgrowth") || extraApps(u).includes("imobgrowth"))
      .forEach(add);
  }
  return [...byEmail.values()];
}

const updateUser = (u: User, patch: { email?: string; username?: string; role?: string; active?: boolean; password?: string }) =>
  rest("PUT", `/auth/users/${u.id}`, {
    email: u.email, username: u.name, role: u.role, organizationSlug: u.rawSlug || null, active: u.active, ...patch,
  });

export function UsersScreen() {
  const q = useQuery({ queryKey: ["users"], queryFn: listUsers, refetchInterval: 15_000 });
  const tenants = useTenants().data ?? [];
  const [search, setSearch] = useState("");
  const [role, setRole] = useState("all");
  const [status, setStatus] = useState("all");
  const [org, setOrg] = useState("");
  const [editing, setEditing] = useState<User | null>(null);
  const [screens, setScreens] = useState<ScreenTarget | null>(null);
  const [onboarding, setOnboarding] = useState<string | null>(null);

  const users = q.data ?? [];
  const tenantOf = (slug: string) => tenants.find((t) => t.slug.toLowerCase() === slug);
  const orgName = (slug: string) => tenantOf(slug)?.name ?? (slug ? slug.toUpperCase() : "Sem vínculo");
  const count = (r: string, slug?: string) => users.filter((u) => u.role === r && (slug === undefined || u.slug === slug)).length;
  // Os cartões do topo ignoram a demo; a lista continua mostrando todos.
  const realUsers = users.filter((u) => u.slug !== DEMO_SLUG);
  const realCount = (r: string) => realUsers.filter((u) => u.role === r).length;

  const term = search.trim().toLowerCase();
  const filtered = users.filter(
    (u) =>
      (role === "all" || u.role === role) &&
      (status === "all" || u.active === (status === "active")) &&
      (!org || u.slug === org) &&
      (!term || [u.name, u.email, orgName(u.slug), u.role, ROLES[u.role] ?? ""].some((v) => v.toLowerCase().includes(term))),
  );
  // "Sem vínculo" (sem slug) fica por último.
  const slugs = [...new Set(filtered.map((u) => u.slug))].sort((a, b) =>
    !a || !b ? (!a ? 1 : -1) : orgName(a).localeCompare(orgName(b), "pt-BR"),
  );
  const rank = (u: User) => (u.role === MANAGER ? 0 : 1);

  return (
    <Page title="Usuários" subtitle="Gestores e corretores de cada imobiliária. O cadastro é feito pelo TRI.">
      <QueryState q={q} />
      {q.data && (
        <>
          <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
            <Kpi label="Imobiliárias" value={tenants.filter((t) => !isDemo(t)).length} />
            <Kpi label="Gestores" value={realCount(MANAGER)} />
            <Kpi label="Corretores" value={realCount(BROKER)} />
            <Kpi label="Inativos / Bloq." value={realUsers.filter((u) => !u.active).length} />
          </div>
          <Card className="grid gap-2 sm:grid-cols-[1fr_auto_auto_auto]">
            <input className={inputClass} placeholder="Buscar por nome, e-mail, cargo ou unidade..." value={search} onChange={(e) => setSearch(e.target.value)} />
            <Select options={{ all: "Cargo: Todos", [MANAGER]: "Gestores", [BROKER]: "Corretores" }} value={role} onChange={(e) => setRole(e.target.value)} />
            <Select options={{ all: "Status: Todos", active: "Ativos", inactive: "Inativos" }} value={status} onChange={(e) => setStatus(e.target.value)} />
            <Select placeholder="Unidade: Todas" options={Object.fromEntries(tenants.map((t) => [t.slug.toLowerCase(), t.name]))} value={org} onChange={(e) => setOrg(e.target.value)} />
          </Card>
          {filtered.length === 0 && <Empty>Nenhum usuário encontrado</Empty>}
          {slugs.map((slug) => (
            <section key={slug} className="space-y-2">
              <div className="flex items-center gap-3 pt-2">
                <Avatar name={orgName(slug)} url={tenantOf(slug)?.logoUrl} />
                <div className="min-w-0 flex-1">
                  <div className="truncate font-bold">{orgName(slug)}</div>
                  <div className="text-xs text-muted-foreground">
                    {count(MANAGER, slug)} {count(MANAGER, slug) === 1 ? "gestor" : "gestores"} · {count(BROKER, slug)} {count(BROKER, slug) === 1 ? "corretor" : "corretores"}
                  </div>
                </div>
                {slug && count(MANAGER, slug) === 0 && <Pill color="#F59E0B">SEM GESTOR</Pill>}
                {slug && (
                  <Btn variant="ghost" onClick={() => setScreens({ title: `Telas de ${orgName(slug)}`, orgSlug: slug, userEmail: "" })}>Telas do cliente</Btn>
                )}
              </div>
              {filtered
                .filter((u) => u.slug === slug)
                .sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name, "pt-BR"))
                .map((u) => (
                  <UserRow
                    key={u.email}
                    user={u}
                    lastManager={u.role === MANAGER && count(MANAGER, slug) === 1}
                    logoUrl={tenantOf(slug)?.logoUrl}
                    onOpen={() => slug && setOnboarding(slug)}
                    onEdit={() => setEditing(u)}
                    onScreens={() => setScreens({ title: `Telas de ${u.name}`, orgSlug: slug, userEmail: u.email })}
                  />
                ))}
            </section>
          ))}
        </>
      )}
      {editing && <EditModal user={editing} onClose={() => setEditing(null)} />}
      {screens && <ScreenAccessModal target={screens} onClose={() => setScreens(null)} />}
      {onboarding && <OnboardingModal slug={onboarding} onClose={() => setOnboarding(null)} />}
    </Page>
  );
}

function UserRow({ user: u, logoUrl, lastManager, onOpen, onEdit, onScreens }: {
  user: User; logoUrl?: string | null; lastManager: boolean; onOpen: () => void; onEdit: () => void; onScreens: () => void;
}) {
  const { busy, run } = useAction();
  const self = u.email.toLowerCase() === getSession()?.email.toLowerCase();

  const remove = () => {
    const warn = [
      `${u.name}\n${u.email}`,
      u.extraOnly ? "A conta é de outro produto: só o acesso a esta plataforma será removido." : "A conta será apagada. Não dá para desfazer.",
      lastManager ? "É o único gestor deste cliente, que ficará sem login." : "",
    ].filter(Boolean).join("\n\n");
    if (!window.confirm(`${u.extraOnly ? "Remover acesso?" : "Excluir usuário?"}\n\n${warn}`)) return;
    void run(
      () => rest("DELETE", u.extraOnly ? `/auth/users/${u.id}/extra-app/imobgrowth` : `/auth/users/${u.id}`),
      u.extraOnly ? "Acesso removido." : "Usuário excluído.",
    );
  };

  return (
    <Card className={u.role === BROKER ? "ml-7 flex flex-wrap items-center gap-3" : "flex flex-wrap items-center gap-3"}>
      <button type="button" onClick={onOpen} className="flex min-w-0 flex-1 cursor-pointer items-center gap-3 text-left" title="Ver onboarding">
        <Avatar name={u.name} url={u.photoUrl || logoUrl} />
        <span className="min-w-0">
          <span className="flex flex-wrap items-center gap-2">
            <span className="truncate text-sm font-bold">{u.name}</span>
            <Pill color={u.active ? "#10B981" : "#EF4444"}>{u.active ? "ATIVO" : "INATIVO"}</Pill>
            <Pill color={u.role === MANAGER ? "#F59E0B" : "#0EA5E9"}>{(ROLES[u.role] ?? u.role).toUpperCase()}</Pill>
          </span>
          <span className="block truncate text-xs text-muted-foreground">{u.email}</span>
        </span>
      </button>
      <div className="flex gap-1">
        <Btn variant="ghost" loading={busy} aria-label={u.active ? "Desativar" : "Ativar"} title={u.active ? "Desativar" : "Ativar"}
          onClick={() => void run(() => updateUser(u, { active: !u.active }), u.active ? "Usuário desativado." : "Usuário ativado!")}>
          <Power className="size-4" />
        </Btn>
        <Btn variant="ghost" aria-label="Telas deste usuário" title="Telas deste usuário" onClick={onScreens}><SlidersHorizontal className="size-4" /></Btn>
        <Btn variant="ghost" aria-label="Editar" title="Editar" onClick={onEdit}><Pencil className="size-4" /></Btn>
        {!self && (
          <Btn variant="danger" aria-label={u.extraOnly ? "Remover acesso" : "Excluir"} title={u.extraOnly ? "Remover acesso" : "Excluir"} disabled={busy} onClick={remove}>
            <Trash2 className="size-4" />
          </Btn>
        )}
      </div>
    </Card>
  );
}

function EditModal({ user, onClose }: { user: User; onClose: () => void }) {
  const [name, setName] = useState(user.name);
  const [email, setEmail] = useState(user.email);
  const [password, setPassword] = useState("");
  const [role, setRole] = useState(user.role);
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
        {user.role in ROLES && (
          <Field label="Perfil"><Select options={ROLES} value={role} onChange={(e) => setRole(e.target.value)} /></Field>
        )}
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}
