// Avisa o servidor qual navegador está usando um painel (telas Web da gestão). Falha nunca atrapalha o painel.
const SIX_HOURS = 6 * 3_600_000;
const RETRY = 10 * 60_000;

function channel() {
  const standalone = window.matchMedia("(display-mode: standalone)").matches
    || (navigator as Navigator & { standalone?: boolean }).standalone === true;
  if (!standalone) return "web";
  return /iPad|iPhone|iPod/.test(navigator.userAgent) ? "pwa_ios" : "pwa_android";
}

/** Id aleatório deste navegador: não identifica o aparelho fora do painel. */
function deviceId(key: string) {
  const saved = window.localStorage.getItem(key);
  if (saved) return saved;
  const id = Array.from(crypto.getRandomValues(new Uint8Array(16)), (b) => b.toString(16).padStart(2, "0")).join("");
  window.localStorage.setItem(key, id);
  return id;
}

export function createHeartbeat(deviceKey: string, send: (args: Record<string, unknown>) => Promise<unknown>) {
  const nextAt = new Map<string, number>();
  return async (tenantSlug: string) => {
    const now = Date.now();
    if (now < (nextAt.get(tenantSlug) ?? 0)) return;
    nextAt.set(tenantSlug, now + RETRY);
    try {
      await send({ deviceId: deviceId(deviceKey), channel: channel(), os: navigator.platform });
      nextAt.set(tenantSlug, now + SIX_HOURS);
    } catch {
      // tenta de novo depois
    }
  };
}
