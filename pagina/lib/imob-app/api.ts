"use client";

// Mesmo contrato do app Flutter (core/network/convex_client.dart): POST /api/query|mutation com Bearer.

import { P } from "@/lib/gestao/product";

export const API_URL = process.env.NEXT_PUBLIC_FLOWOS_API_URL || "https://api.fgaos.com.br";
const KEY = "imob_session";

export type Session = { token: string; refreshToken: string; email: string; needsPasswordChange: boolean };

const listeners = new Set<() => void>();
export function subscribeSession(fn: () => void) {
  listeners.add(fn);
  window.addEventListener("storage", fn);
  return () => {
    listeners.delete(fn);
    window.removeEventListener("storage", fn);
  };
}

export const rawSession = () => (typeof window === "undefined" ? null : window.localStorage.getItem(KEY));

export function getSession(): Session | null {
  try {
    return JSON.parse(rawSession() || "null") as Session | null;
  } catch {
    return null;
  }
}

export function setSession(s: Session | null) {
  if (s) window.localStorage.setItem(KEY, JSON.stringify(s));
  else window.localStorage.removeItem(KEY);
  listeners.forEach((fn) => fn());
}

export class ApiError extends Error {
  constructor(message: string, public status: number) {
    super(message);
  }
}

const headers = (token?: string): Record<string, string> => ({
  "Content-Type": "application/json",
  // O painel do ChefGrowth usa este mesmo cliente; nos outros domínios `P` é o ImobGrowth.
  "X-App-Flavor": P.flavor,
  ...(token ? { Authorization: `Bearer ${token}` } : {}),
});

async function json(res: Response): Promise<Record<string, unknown>> {
  try {
    return (await res.json()) as Record<string, unknown>;
  } catch {
    return {};
  }
}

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
  const data = await json(res);
  setSession({ ...s, token: String(data.token), refreshToken: String(data.refreshToken) });
  return true;
}

let refreshing: Promise<boolean> | null = null;
function refresh(used: string) {
  refreshing ||= Promise.resolve(
    navigator.locks ? navigator.locks.request("imob-refresh", () => doRefresh(used)) : doRefresh(used),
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
  const data = await json(res);
  if (!res.ok || data.status !== "success") {
    throw new ApiError(String(data.errorMessage || data.error || "Servidor indisponível. Tente de novo."), res.status);
  }
  return data.value as T;
}

export const query = <T>(path: string, args: object = {}) => call<T>("query", path, args);
export const mutate = <T = unknown>(path: string, args: object = {}) => call<T>("mutation", path, args);
export const action = <T = unknown>(path: string, args: object = {}) => call<T>("action", path, args);

/** Rotas REST (fora do /api/query): mesmo token e mesma renovação. `flavor` só quando não for o do ImobGrowth. */
export async function rest<T>(method: string, path: string, body?: object, flavor?: string, retry = true): Promise<T> {
  const token = getSession()?.token;
  const res = await fetch(`${API_URL}${path}`, {
    method,
    headers: { ...headers(token), ...(flavor ? { "X-App-Flavor": flavor } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (res.status === 401 && retry && token && (await refresh(token))) return rest<T>(method, path, body, flavor, false);
  const data = await json(res);
  if (!res.ok) throw new ApiError(String(data.error || `HTTP ${res.status}`), res.status);
  return data as T;
}

/** Resposta da Imob IA em tempo real (SSE). `onText` recebe o texto inteiro escrito até agora. */
export async function mentorStream(args: object, onText: (text: string) => void, retry = true): Promise<void> {
  const token = getSession()?.token;
  const res = await fetch(`${API_URL}/api/mentor/stream`, { method: "POST", headers: headers(token), body: JSON.stringify(args) });
  if (res.status === 401 && retry && token && (await refresh(token))) return mentorStream(args, onText, false);
  if (!res.ok || !res.body) {
    const data = await json(res);
    throw new ApiError(String(data.error || "Servidor indisponível. Tente de novo."), res.status);
  }
  const reader = res.body.getReader();
  const decoder = new TextDecoder();
  let buffer = "";
  for (;;) {
    const { value, done } = await reader.read();
    if (done) break;
    buffer += decoder.decode(value, { stream: true });
    const events = buffer.split("\n\n");
    buffer = events.pop() ?? "";
    for (const event of events) {
      if (!event.startsWith("data: ")) continue;
      const data = JSON.parse(event.slice(6)) as { type?: string; text?: string; error?: string };
      if (data.type === "delta") onText(data.text ?? "");
      else if (data.type === "error") throw new ApiError(data.error || "Não foi possível responder.", 503);
      else if (data.type === "done") return;
    }
  }
  throw new ApiError("A conexão caiu. Confira a conversa antes de enviar de novo.", 503);
}

/** O corretor abriu o WhatsApp do cliente: conta como primeira resposta. Falha não atrapalha a conversa. */
export const registerContact = (id: string) => void mutate("imob:registerContact", { id }).catch(() => {});

export async function login(loginName: string, password: string): Promise<Session> {
  const res = await fetch(`${API_URL}/auth/login`, {
    method: "POST",
    headers: headers(),
    body: JSON.stringify({ login: loginName, password }),
  });
  const data = await json(res);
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

export async function logout() {
  const token = getSession()?.token;
  setSession(null);
  if (token) await fetch(`${API_URL}/auth/logout`, { method: "POST", headers: headers(token) }).catch(() => {});
}

/** null = não deu para verificar. */
export async function checkEmail(email: string): Promise<boolean | null> {
  try {
    const res = await fetch(`${API_URL}/auth/check-email`, {
      method: "POST",
      headers: headers(),
      body: JSON.stringify({ email, app: P.flavor }),
    });
    return res.ok ? (await json(res)).exists === true : null;
  } catch {
    return null;
  }
}

async function authPost(path: string, body: object, fallback: string) {
  const res = await fetch(`${API_URL}/auth/${path}`, { method: "POST", headers: headers(), body: JSON.stringify(body) });
  const data = await json(res);
  if (!res.ok) throw new ApiError(String(data.error || fallback), res.status);
}

export const forgotPassword = (email: string) =>
  authPost("forgot-password", { email }, "Erro ao solicitar código de recuperação.");

export const resetPassword = (email: string, code: string, newPassword: string) =>
  authPost("reset-password", { email, code, newPassword }, "Erro ao redefinir senha.");

export async function changePassword(currentPassword: string, newPassword: string) {
  const res = await fetch(`${API_URL}/auth/change-password`, {
    method: "POST",
    headers: headers(getSession()?.token),
    body: JSON.stringify({ currentPassword, newPassword }),
  });
  const data = await json(res);
  if (!res.ok) throw new ApiError(String(data.error || "Não foi possível alterar a senha."), res.status);
  const s = getSession();
  if (s) setSession({ ...s, needsPasswordChange: false });
}

export async function uploadImage(file: File): Promise<string> {
  const postUrl = String(await mutate("auth:generateUploadUrl"));
  const res = await fetch(postUrl, { method: "POST", headers: { "Content-Type": file.type || "image/jpeg" }, body: file });
  if (!res.ok) throw new ApiError("Erro ao enviar a imagem.", res.status);
  const { storageId } = (await res.json()) as { storageId: string };
  return `${postUrl.replace(/\/api\/convex_upload\/?$/, "")}/uploads/${storageId}`;
}
