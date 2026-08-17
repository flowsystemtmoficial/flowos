import type { PortalChatSession } from "./portalTypes";
import { createDefaultPortalDraft } from "./defaultPortalDraft";

const SESSION_VERSION = 10;

export function getPortalSessionKey(domain: string): string {
  return `fitflow-portal-chat:${domain}`;
}

export function loadPortalChatSession(domain: string): PortalChatSession | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = sessionStorage.getItem(getPortalSessionKey(domain));
    if (!raw) return null;
    const parsed = JSON.parse(raw) as PortalChatSession;
    if (parsed.version !== SESSION_VERSION) return null;
    return parsed;
  } catch {
    return null;
  }
}

export function savePortalChatSession(
  domain: string,
  session: Omit<PortalChatSession, "version" | "savedAt">,
): void {
  if (typeof window === "undefined") return;
  try {
    const payload: PortalChatSession = {
      ...session,
      version: SESSION_VERSION,
      savedAt: Date.now(),
    };
    sessionStorage.setItem(getPortalSessionKey(domain), JSON.stringify(payload));
  } catch {
    /* quota exceeded */
  }
}

export function clearPortalChatSession(domain: string): void {
  if (typeof window === "undefined") return;
  try {
    sessionStorage.removeItem(getPortalSessionKey(domain));
  } catch {
    /* ignore */
  }
}

export function createFreshPortalSession(): Omit<PortalChatSession, "version" | "savedAt"> {
  return {
    stepIdx: 0,
    subStepId: "welcome_intro",
    messages: [],
    sessionTurns: [],
    draft: createDefaultPortalDraft(),
  };
}
