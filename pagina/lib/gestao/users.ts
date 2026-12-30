// Usuários do produto vistos pelo admin: quem está usando o sistema e o que cobrar de quem.
import { mutate, rest } from "@/lib/imob-app/api";
import { isActive, isCanceled, isDemo, whatsappUrl, type AdminTenant } from "./tenants";
import { P } from "@/lib/gestao/product";

export const MANAGER = P.users.manager;
export const MEMBER = P.users.member;
export const ROLES: Record<string, string> = P.users.roles;
const APP = P.users.app;
const ADMIN_ROLES = ["flowos_admin", "alinhamento_admin"];

type ExtraApp = { app?: string; role?: string; organization_slug?: string | null };

type AuthUser = {
  id: number; username?: string; name?: string; email?: string; role?: string; organization_slug?: string | null;
  app?: string; extra_apps?: (ExtraApp | string)[]; active?: boolean; photo_url?: string | null;
  created_at?: string | null; last_login_at?: string | null; last_seen_at?: string | null;
};

export type User = {
  id: number; name: string; email: string; active: boolean;
  /** Cargo e cliente no ImobGrowth; em conta de outro produto vêm do acesso extra. */
  role: string; slug: string;
  /** Cargo e slug do login, que é o que `updateUser` regrava. */
  mainRole: string; mainSlug: string;
  /** Admin da plataforma: a tela só consulta, nunca altera. */
  isAdmin: boolean;
  photoUrl: string; extraOnly: boolean; createdAt: number | null; lastSeen: number | null;
  /** Falso com API antiga, que só informa o último login com senha. */
  preciseSeen: boolean;
};

const extraApps = (u: AuthUser) => (u.extra_apps ?? []).map((e) => String(typeof e === "string" ? e : (e.app ?? "")).toLowerCase());
const time = (v?: string | null) => (v ? new Date(v).getTime() : null);

function toUser(u: AuthUser): User {
  const email = (u.email ?? "").trim();
  const mainSlug = u.organization_slug ?? "";
  const mainRole = (u.role ?? "").trim().toLowerCase() || APP;
  // Mesma regra da API: cargo principal do produto vence; senão vale o acesso extra.
  const extra = mainRole in ROLES ? undefined
    : (u.extra_apps ?? []).find((e): e is ExtraApp => typeof e !== "string" && e.app === APP && (e.role ?? "") in ROLES);
  return {
    id: u.id, email, mainRole, mainSlug,
    // Mesma regra da API.
    isAdmin: ADMIN_ROLES.includes(mainRole)
      || (u.extra_apps ?? []).some((e) => typeof e !== "string" && (e.app === "flowos" || ADMIN_ROLES.includes(e.role ?? ""))),
    role: extra?.role ?? mainRole,
    slug: ((extra ? extra.organization_slug : mainSlug) ?? "").trim().toLowerCase(),
    name: u.username ?? u.name ?? email.split("@")[0],
    active: u.active !== false, photoUrl: u.photo_url ?? "",
    extraOnly: (u.app ?? "").toLowerCase() !== APP && extraApps(u).includes(APP),
    createdAt: time(u.created_at), lastSeen: time(u.last_seen_at ?? u.last_login_at),
    preciseSeen: u.last_seen_at !== undefined,
  };
}

export async function listUsers(): Promise<User[]> {
  const byEmail = new Map<string, User>();
  const add = (u: AuthUser) => {
    const key = (u.email ?? "").trim().toLowerCase();
    // Aluno do FitFlow não é equipe da academia: fica fora da tela de Usuários.
    if (u.role === "fitflow_user") return;
    if (key && !byEmail.has(key)) byEmail.set(key, toUser(u));
  };
  (await rest<{ users: AuthUser[] }>("GET", `/auth/users?app=${APP}`)).users.forEach(add);
  // Contas antigas sem o app gravado: procura também na lista geral.
  if (byEmail.size < 10) {
    (await rest<{ users: AuthUser[] }>("GET", "/auth/users")).users
      .filter((u) => u.app?.toLowerCase() === APP || u.role?.toLowerCase().startsWith(P.users.rolePrefix) || extraApps(u).includes(APP))
      .forEach(add);
  }
  return [...byEmail.values()];
}

/** Todas as contas, de qualquer app: o vínculo da Equipe inclui administradores. */
export const listAccounts = async () => (await rest<{ users: AuthUser[] }>("GET", "/auth/users")).users.map(toUser);

export const updateUser = (u: User, patch: { email?: string; username?: string; role?: string; active?: boolean; password?: string; organizationSlug?: string | null }) =>
  rest("PUT", `/auth/users/${u.id}`, {
    email: u.email, username: u.name, role: u.mainRole, organizationSlug: u.mainSlug || null, active: u.active, ...patch,
  });

/** Vincula ou move uma conta; sem `tenantId`, desvincula. */
export const linkUser = (args: { userId?: number; email?: string; tenantId: string | null; role?: string }) =>
  mutate<{ email: string }>("imob:adminLinkUser", args);

export const roleLabel = (u: User) => (u.isAdmin ? "Admin" : ROLES[u.role] ?? (u.extraOnly ? "Outro produto" : "Sem cargo"));

export const USAGE = {
  ativo: { label: "Ativos", one: "Ativo", hint: "até 7 dias", color: "#10B981" },
  esfriando: { label: "Esfriando", one: "Esfriando", hint: "8 a 30 dias", color: "#F59E0B" },
  parado: { label: "Parados", one: "Parado", hint: "mais de 30 dias", color: "#EF4444" },
  nunca: { label: "Nunca entraram", one: "Nunca entrou", hint: "sem primeiro acesso", color: "#A78BFA" },
  desativado: { label: "Desativados", one: "Desativado", hint: "sem acesso", color: "#64748B" },
};
export type Usage = keyof typeof USAGE;
export const USAGE_KEYS = Object.keys(USAGE) as Usage[];

const DAY = 86_400_000;
export const daysSince = (at: number, now: number) => Math.max(0, Math.floor((now - at) / DAY));

export function usageOf(u: User, now: number): Usage {
  if (!u.active) return "desativado";
  if (!u.lastSeen) return "nunca";
  const days = daysSince(u.lastSeen, now);
  return days <= 7 ? "ativo" : days <= 30 ? "esfriando" : "parado";
}

export function seenLabel(u: User, now: number) {
  if (!u.lastSeen) return "nunca entrou";
  const days = daysSince(u.lastSeen, now);
  const what = u.preciseSeen ? "último uso" : "último login";
  return days === 0 ? `${what} hoje` : `${what} há ${days} d`;
}

export type NextAction = {
  key: string; rank: number; color: string; title: string; detail: string; slug: string;
  /** Sem e-mail, a ação é sobre o cliente e não sobre uma pessoa. */
  email?: string; whatsapp: string | null;
};

/** O que cobrar hoje, do mais urgente para o menos. Demo e cliente inativo ficam de fora. */
export function nextActions(tenants: AdminTenant[], users: User[], now: number): NextAction[] {
  const out: NextAction[] = [];
  for (const t of tenants.filter((x) => !isDemo(x) && isActive(x) && !isCanceled(x))) {
    const slug = t.slug.toLowerCase();
    const team = users.filter((u) => u.slug === slug);
    const phone = whatsappUrl(t.whatsapp);
    const add = (rank: number, color: string, title: string, detail: string, message: string, u?: User) =>
      out.push({
        key: `${slug}-${rank}-${u?.email ?? ""}`, rank, color, title, detail: `${t.name} · ${detail}`, slug, email: u?.email,
        whatsapp: phone ? `${phone}?text=${encodeURIComponent(message)}` : null,
      });

    if (!team.length) {
      add(1, USAGE.parado.color, "Cliente sem nenhum login", "pedir o cadastro ao TRI",
        `Olá! A equipe da ${t.name} ainda não tem acesso ao ${P.name}. Vamos liberar os logins?`);
      continue;
    }
    if (!team.some((u) => u.role === MANAGER && u.active)) {
      add(2, USAGE.parado.color, "Cliente sem gestor ativo", "ninguém cuida da equipe",
        `Olá! A ${t.name} está sem um gestor ativo no ${P.name}. Quem vai cuidar da equipe por aí?`);
    }
    for (const u of team) {
      const usage = usageOf(u, now);
      if (usage !== "nunca" && usage !== "parado") continue;
      const manager = u.role === MANAGER;
      const who = manager ? "Gestor" : P.users.memberNoun;
      if (usage === "nunca") {
        add(manager ? 3 : 4, USAGE.nunca.color, `${who} nunca entrou`, u.name,
          `Olá! ${u.name} ainda não entrou no ${P.name}. Quer ajuda com o primeiro acesso?`, u);
      } else {
        const days = daysSince(u.lastSeen!, now);
        add(manager ? 3 : 5, USAGE.parado.color, `${who} parado há ${days} dias`, u.name,
          `Olá! Notei que ${u.name} não usa o ${P.name} há ${days} dias. Posso ajudar em alguma coisa?`, u);
      }
    }
  }
  return out.sort((a, b) => a.rank - b.rank);
}
