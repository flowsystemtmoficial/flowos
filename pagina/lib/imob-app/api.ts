"use client";

// Sessão do ImobGrowth sobre o cliente comum dos painéis (lib/flowos-client.ts).

import { P } from "@/lib/gestao/product";
import { API_URL, ApiError, createFlowClient, readJson as json } from "@/lib/flowos-client";

export { API_URL, ApiError, type Session } from "@/lib/flowos-client";

// O painel do ChefGrowth (/gestao) usa este mesmo cliente; nos outros domínios `P` é o ImobGrowth.
const client = createFlowClient({ storageKey: "imob_session", lockName: "imob-refresh", flavor: () => P.flavor });
export const {
  subscribeSession, rawSession, getSession, setSession,
  query, mutate, action, rest, login, logout, forgotPassword, resetPassword, changePassword, uploadImage,
} = client;
const { headers, refresh } = client;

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
