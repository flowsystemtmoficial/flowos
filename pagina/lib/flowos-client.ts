"use client";

// Sessão e chamadas à API FlowOS para os painéis web. Cada painel tem a própria sessão e flavor.
// Mesmo contrato do app Flutter (core/network/convex_client.dart): POST /api/query|mutation|action com Bearer.

export const API_URL = process.env.NEXT_PUBLIC_FLOWOS_API_URL || "https://api.fgaos.com.br";

export type Session = { token: string; refreshToken: string; email: string; needsPasswordChange: boolean };

export class ApiError extends Error {
  constructor(message: string, public status: number) {
    super(message);
  }
}

export async function readJson(res: Response): Promise<Record<string, unknown>> {
  try {
    return (await res.json()) as Record<string, unknown>;
  } catch {
    return {};
  }
}

export function createFlowClient({ storageKey, lockName, flavor }: { storageKey: string; lockName: string; flavor: () => string }) {
  const listeners = new Set<() => void>();
  function subscribeSession(fn: () => void) {
    listeners.add(fn);
    window.addEventListener("storage", fn);
    return () => {
      listeners.delete(fn);
      window.removeEventListener("storage", fn);
    };
  }

  const rawSession = () => (typeof window === "undefined" ? null : window.localStorage.getItem(storageKey));

  function getSession(): Session | null {
    try {
      return JSON.parse(rawSession() || "null") as Session | null;
    } catch {
      return null;
    }
  }

  function setSession(s: Session | null) {
    if (s) window.localStorage.setItem(storageKey, JSON.stringify(s));
    else window.localStorage.removeItem(storageKey);
    listeners.forEach((fn) => fn());
  }

  const headers = (token?: string): Record<string, string> => ({
    "Content-Type": "application/json",
    "X-App-Flavor": flavor(),
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
  });

  async function doRefresh(used: string): Promise<boolean> {
    const s = getSession();
    if (!s) return false;
    // Outra aba já renovou enquanto esta esperava.
    if (s.token !== used) return true;
    const res = await fetch(`${API_URL}/auth/refresh`, {
      method: "POST",
      headers: headers(),
      body: JSON.stringify({ refreshToken: s.refreshToken }),
    });
    if (!res.ok) {
      if (res.status === 401) setSession(null);
      return false;
    }
    const data = await readJson(res);
    setSession({ ...s, token: String(data.token), refreshToken: String(data.refreshToken) });
    return true;
  }

  let refreshing: Promise<boolean> | null = null;
  function refresh(used: string) {
    refreshing ||= Promise.resolve(
      navigator.locks ? navigator.locks.request(lockName, () => doRefresh(used)) : doRefresh(used),
    ).finally(() => {
      refreshing = null;
    });
    return refreshing;
  }

  async function call<T>(kind: "query" | "mutation" | "action", path: string, args: object, retry = true): Promise<T> {
    const token = getSession()?.token;
    const res = await fetch(`${API_URL}/api/${kind}`, {
      method: "POST",
      headers: headers(token),
      body: JSON.stringify({ path, args, format: "json" }),
    });
    if (res.status === 401 && retry && token && (await refresh(token))) return call<T>(kind, path, args, false);
    const data = await readJson(res);
    if (!res.ok || data.status !== "success") {
      throw new ApiError(String(data.errorMessage || data.error || "Servidor indisponível. Tente de novo."), res.status);
    }
    return data.value as T;
  }

  const query = <T>(path: string, args: object = {}) => call<T>("query", path, args);
  const mutate = <T = unknown>(path: string, args: object = {}) => call<T>("mutation", path, args);
  const action = <T = unknown>(path: string, args: object = {}) => call<T>("action", path, args);

  /** Rotas REST (fora do /api/query): mesmo token e mesma renovação. */
  async function rest<T>(method: string, path: string, body?: object, asFlavor?: string, retry = true): Promise<T> {
    const token = getSession()?.token;
    const res = await fetch(`${API_URL}${path}`, {
      method,
      headers: { ...headers(token), ...(asFlavor ? { "X-App-Flavor": asFlavor } : {}) },
      body: body ? JSON.stringify(body) : undefined,
    });
    if (res.status === 401 && retry && token && (await refresh(token))) return rest<T>(method, path, body, asFlavor, false);
    const data = await readJson(res);
    if (!res.ok) throw new ApiError(String(data.error || `HTTP ${res.status}`), res.status);
    return data as T;
  }

  async function login(loginName: string, password: string): Promise<Session> {
    const res = await fetch(`${API_URL}/auth/login`, {
      method: "POST",
      headers: headers(),
      body: JSON.stringify({ login: loginName, password }),
    });
    const data = await readJson(res);
    if (!res.ok) throw new ApiError(String(data.error || "Não foi possível entrar."), res.status);
    const user = (data.user || {}) as Record<string, unknown>;
    const session: Session = {
      token: String(data.token),
      refreshToken: String(data.refreshToken),
      email: String(user.email || loginName),
      needsPasswordChange: user.needsPasswordChange === true,
    };
    setSession(session);
    return session;
  }

  async function logout() {
    const token = getSession()?.token;
    setSession(null);
    if (token) await fetch(`${API_URL}/auth/logout`, { method: "POST", headers: headers(token) }).catch(() => {});
  }

  async function authPost(path: string, body: object, fallback: string) {
    const res = await fetch(`${API_URL}/auth/${path}`, { method: "POST", headers: headers(), body: JSON.stringify(body) });
    const data = await readJson(res);
    if (!res.ok) throw new ApiError(String(data.error || fallback), res.status);
  }

  const forgotPassword = (email: string) =>
    authPost("forgot-password", { email }, "Erro ao solicitar código de recuperação.");

  const resetPassword = (email: string, code: string, newPassword: string) =>
    authPost("reset-password", { email, code, newPassword }, "Erro ao redefinir senha.");

  async function changePassword(currentPassword: string, newPassword: string) {
    const res = await fetch(`${API_URL}/auth/change-password`, {
      method: "POST",
      headers: headers(getSession()?.token),
      body: JSON.stringify({ currentPassword, newPassword }),
    });
    const data = await readJson(res);
    if (!res.ok) throw new ApiError(String(data.error || "Não foi possível alterar a senha."), res.status);
    const s = getSession();
    if (s) setSession({ ...s, needsPasswordChange: false });
  }

  async function uploadImage(file: File): Promise<string> {
    const postUrl = String(await mutate("auth:generateUploadUrl"));
    const res = await fetch(postUrl, { method: "POST", headers: { "Content-Type": file.type || "image/jpeg" }, body: file });
    if (!res.ok) throw new ApiError("Erro ao enviar a imagem.", res.status);
    const { storageId } = (await res.json()) as { storageId: string };
    return `${postUrl.replace(/\/api\/convex_upload\/?$/, "")}/uploads/${storageId}`;
  }

  return {
    subscribeSession, rawSession, getSession, setSession, headers, refresh,
    query, mutate, action, rest, login, logout, forgotPassword, resetPassword, changePassword, uploadImage,
  };
}
