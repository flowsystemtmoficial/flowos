import { MutationCtx, QueryCtx, type ActionCtx } from "./_generated/server";
import { Doc, Id } from "./_generated/dataModel";
import { generateSecureToken } from "./cryptoUtils";

function getSuperAdminPassword(): string {
  const password = process.env.SUPER_ADMIN_PASSWORD;
  if (!password) {
    throw new Error(
      "SUPER_ADMIN_PASSWORD não configurada. Defina a variável de ambiente no Convex.",
    );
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
  throw new Error(
    "Acesso negado. Permissões insuficientes ou sessão administrativa inválida.",
  );
}

export async function createAdminSessionRecord(
  ctx: MutationCtx,
): Promise<string> {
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

export async function getAuthCTId(ctx: QueryCtx | MutationCtx, token: string | undefined): Promise<Id<"cts">> {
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

export { hashPassword, generateSecureToken } from "./cryptoUtils";

/**
 * Validates if the authenticated user has access to a specific CT.
 * If requestedCtId is provided, it checks if it matches the user's ctId.
 * Returns the validated ctId.
 */
/** Resolve tenant by public slug (stored in `cts.subdomain`). */
export async function resolveCtBySlug(ctx: QueryCtx, slug: string) {
  const normalized = slug.toLowerCase().trim();
  return await ctx.db
    .query("cts")
    .withIndex("by_subdomain", (q) => q.eq("subdomain", normalized))
    .unique();
}

export async function validateCTAccess(
  ctx: QueryCtx | MutationCtx, 
  token: string | undefined, 
  requestedCtId?: Id<"cts">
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
  ctx: ActionCtx, 
  token: string | undefined, 
  requestedCtId?: Id<"cts">
): Promise<Id<"cts">> {
  if (!token) {
    throw new Error("Não autenticado: Token ausente");
  }

  // Dynamic import to avoid circular dependency
  const { api } = await import("./_generated/api");
  const user = await ctx.runQuery(api.auth.me, { token });
  
  if (!user || !user.ctId) {
    throw new Error("Não autorizado: Usuário não possui um CT associado");
  }

  if (requestedCtId && user.ctId !== requestedCtId) {
    throw new Error("Acesso negado: Você não tem permissão para acessar este CT");
  }

  return user.ctId;
}
