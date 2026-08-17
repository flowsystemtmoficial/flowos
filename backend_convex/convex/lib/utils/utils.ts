import { MutationCtx, QueryCtx } from "../../_generated/server";
import { Doc, Id } from "../../_generated/dataModel";
import { generateSecureToken } from "./cryptoUtils";
import { getInternalUser } from "../authHelpers";

function getSuperAdminPassword(): string {
  const password = process.env.SUPER_ADMIN_PASSWORD;
  if (!password) {
    throw new Error("SUPER_ADMIN_PASSWORD não configurada no ambiente Convex.");
  }
  return password;
}

export function assertSuperAdminPassword(password: string): void {
  if (password !== getSuperAdminPassword()) {
    throw new Error("Acesso negado. Senha administrativa inválida.");
  }
}

export function isSuperAdminPassword(password: string): boolean {
  try {
    return password === getSuperAdminPassword();
  } catch {
    return false;
  }
}

/** Painel admin: token de sessão ou senha super-admin (não aceita token de usuário CT). */
export async function assertPlatformAdminAccess(
  ctx: QueryCtx | MutationCtx,
  credential: string,
): Promise<void> {
  if (await isValidAdminSession(ctx, credential)) {
    return;
  }
  if (isSuperAdminPassword(credential)) {
    return;
  }
  throw new Error("Não autorizado");
}

const ADMIN_SESSION_TTL_MS = 7 * 24 * 60 * 60 * 1000;

export async function isValidAdminSession(
  ctx: QueryCtx | MutationCtx,
  sessionToken: string,
): Promise<boolean> {
  const session = await ctx.db
    .query("adminSessions")
    .withIndex("by_token", (q) => q.eq("token", sessionToken))
    .unique();
  return !!session && session.expiresAt > Date.now();
}

export async function assertAdminAccess(
  ctx: QueryCtx | MutationCtx,
  credential: string,
  userToken?: string,
): Promise<void> {
  if (await isValidAdminSession(ctx, credential)) {
    return;
  }
  if (isSuperAdminPassword(credential)) {
    return;
  }
  if (userToken) {
    const user = await getUserId(ctx, userToken);
    if (user.role === "admin") {
      return;
    }
  }
  throw new Error("Acesso negado. Permissões insuficientes ou sessão administrativa inválida.");
}

export async function createAdminSessionRecord(ctx: MutationCtx): Promise<string> {
  const token = generateSecureToken();
  const now = Date.now();
  await ctx.db.insert("adminSessions", {
    token,
    expiresAt: now + ADMIN_SESSION_TTL_MS,
    createdAt: now,
  });
  return token;
}

export async function getUserId(ctx: QueryCtx | MutationCtx, token: string | undefined) {
  if (!token) {
    throw new Error("Não autenticado: Token ausente");
  }

  const session = await ctx.db
    .query("sessions")
    .withIndex("by_token", (q) => q.eq("token", token))
    .unique();

  if (!session || session.expiresAt < Date.now()) {
    throw new Error("Sessão expirada ou inválida");
  }

  const user = await ctx.db.get(session.userId);
  if (!user) {
    throw new Error("Usuário não encontrado");
  }

  return user;
}

export async function getAuthCTId(
  ctx: QueryCtx | MutationCtx,
  token: string | undefined,
): Promise<Id<"cts">> {
  const user = await getUserId(ctx, token);

  if (!user.ctId) {
    throw new Error("Usuário não possui um CT associado");
  }

  return user.ctId;
}

export async function requireAdminRole(
  ctx: QueryCtx | MutationCtx,
  token: string | undefined,
): Promise<Doc<"users">> {
  const user = await getUserId(ctx, token);
  if (user.role !== "admin") {
    throw new Error("Acesso negado: requer permissão de administrador do CT");
  }
  return user;
}

export async function getAuthAdminCTId(
  ctx: QueryCtx | MutationCtx,
  token: string | undefined,
): Promise<Id<"cts">> {
  const user = await requireAdminRole(ctx, token);
  if (!user.ctId) {
    throw new Error("Usuário não possui um CT associado");
  }
  return user.ctId;
}

export async function requireInstructorRole(
  ctx: QueryCtx | MutationCtx,
  token: string | undefined,
): Promise<Doc<"users">> {
  const user = await getUserId(ctx, token);
  if (user.role !== "instructor") {
    throw new Error("Acesso negado: requer permissão de instrutor");
  }
  return user;
}

export async function getAuthInstructor(
  ctx: QueryCtx | MutationCtx,
  token: string | undefined,
): Promise<Doc<"members">> {
  const user = await requireInstructorRole(ctx, token);
  const { requireActiveInstructorMember } = await import("../memberHelpers");
  return await requireActiveInstructorMember(ctx, user);
}

export async function getAuthMember(
  ctx: QueryCtx | MutationCtx,
  token: string | undefined,
): Promise<Doc<"members">> {
  const user = await getUserId(ctx, token);
  const { requireAuthMember } = await import("../memberHelpers");
  return await requireAuthMember(ctx, user);
}

export { hashPassword, generateSecureToken } from "./cryptoUtils";

/**
 * Validates if the authenticated user has access to a specific CT.
 * If requestedCtId is provided, it checks if it matches the user's ctId.
 * Returns the validated ctId.
 */
export async function resolveCtByDomain(ctx: QueryCtx, subdomain: string, isCustom?: boolean) {
  const normalizedSubdomain = subdomain.toLowerCase().trim();
  if (isCustom) {
    return await ctx.db
      .query("cts")
      .withIndex("by_custom_domain", (q) => q.eq("customDomain", normalizedSubdomain))
      .unique();
  }
  return await ctx.db
    .query("cts")
    .withIndex("by_subdomain", (q) => q.eq("subdomain", normalizedSubdomain))
    .unique();
}

export async function assertFacialAttendanceDomainAccess(
  ctx: QueryCtx,
  ctId: Id<"cts">,
  subdomain: string,
  isCustom?: boolean,
) {
  const ct = await resolveCtByDomain(ctx, subdomain, isCustom);
  if (!ct || ct._id !== ctId) {
    throw new Error("Acesso negado à presença deste CT.");
  }
  if (!ct.facialAttendanceEnabled) {
    throw new Error("Presença facial não habilitada para este CT.");
  }
  return ct;
}

export async function assertEventsEnabled(ctx: QueryCtx | MutationCtx, ctId: Id<"cts">) {
  const ct = await ctx.db.get(ctId);
  if (!ct) throw new Error("Centro de Treinamento não encontrado.");
  if (ct.eventsEnabled === false) {
    throw new Error("Módulo de eventos não habilitado para este CT.");
  }
  return ct;
}

export async function assertStoreEnabled(ctx: QueryCtx | MutationCtx, ctId: Id<"cts">) {
  const ct = await ctx.db.get(ctId);
  if (!ct) throw new Error("Centro de Treinamento não encontrado.");
  if (!ct.storeEnabled) {
    throw new Error("Módulo de loja não habilitado para este CT.");
  }
  return ct;
}

export async function assertSiteEnabled(ctx: QueryCtx | MutationCtx, ctId: Id<"cts">) {
  const ct = await ctx.db.get(ctId);
  if (!ct) throw new Error("Centro de Treinamento não encontrado.");
  if (!ct.siteEnabled) {
    throw new Error("Módulo de site não habilitado para este CT.");
  }
  return ct;
}

export function isEventsEnabledFromCt(ct: { eventsEnabled?: boolean } | null | undefined): boolean {
  return ct?.eventsEnabled !== false;
}

export async function isEventsEnabled(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
): Promise<boolean> {
  const ct = await ctx.db.get(ctId);
  return isEventsEnabledFromCt(ct);
}

export async function isStoreEnabled(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
): Promise<boolean> {
  const ct = await ctx.db.get(ctId);
  return !!ct?.storeEnabled;
}

export async function isSiteEnabled(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
): Promise<boolean> {
  const ct = await ctx.db.get(ctId);
  return !!ct?.siteEnabled;
}

export function isSiteEnabledFromCt(ct: { siteEnabled?: boolean } | null | undefined): boolean {
  return !!ct?.siteEnabled;
}

export function isSponsorsEnabledFromCt(
  ct: { sponsorsEnabled?: boolean } | null | undefined,
): boolean {
  return ct?.sponsorsEnabled !== false;
}

export function couponsEnabledFromCt(ct: { couponsEnabled?: boolean } | null | undefined): boolean {
  return ct?.couponsEnabled !== false;
}

export async function isCouponsEnabled(
  ctx: QueryCtx | MutationCtx,
  ctId: Id<"cts">,
): Promise<boolean> {
  const ct = await ctx.db.get(ctId);
  return couponsEnabledFromCt(ct);
}

export async function validateCTAccess(
  ctx: QueryCtx | MutationCtx,
  token: string | undefined,
  requestedCtId?: Id<"cts">,
): Promise<Id<"cts">> {
  const user = await getUserId(ctx, token);

  if (!user.ctId) {
    throw new Error("Não autorizado: Usuário não possui um CT associado");
  }

  if (requestedCtId && user.ctId !== requestedCtId) {
    throw new Error("Acesso negado: Você não tem permissão para acessar este CT");
  }

  return user.ctId;
}

/**
 * Version of validateCTAccess that works within Actions.
 * It uses ctx.runQuery to validate the user and their access to the CT.
 */
export async function validateCTAccessAction(
  ctx: any,
  token: string | undefined,
  requestedCtId?: Id<"cts">,
): Promise<Id<"cts">> {
  if (!token) {
    throw new Error("Não autenticado: Token ausente");
  }

  // Dynamic import to avoid circular dependency
  const { api } = await import("../../_generated/api");
  const user = await ctx.runQuery(api.auth.me, { token });

  if (!user || !user.ctId) {
    throw new Error("Não autorizado: Usuário não possui um CT associado");
  }

  if (requestedCtId && user.ctId !== requestedCtId) {
    throw new Error("Acesso negado: Você não tem permissão para acessar este CT");
  }

  return user.ctId;
}
