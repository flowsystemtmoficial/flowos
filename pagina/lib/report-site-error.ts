// Reporta erros do Next para os Logs de Erros: sites ("imobgrowth_site"), painel do corretor ("imobgrowth_web")
// e painel do dono de restaurante ("grillflow").
// Usa o mesmo endpoint dos apps Flutter: POST /api/mutation { path: 'app_errors:report' }.

const API_BASE = "https://api.fgaos.com.br";
const APP_NAMES = { imobgrowth_site: "ImobGrowth Site", imobgrowth_web: "ImobGrowth Web", grillflow: "ChefGrowth Web" };
export type ErrorSource = keyof typeof APP_NAMES;
const THROTTLE_MS = 60_000;
const MAX_PER_MINUTE = 10;

const lastSent = new Map<string, number>();
let windowStart = 0;
let windowCount = 0;

function hash(input: string): string {
  // FNV-1a 32 bits: basta para agrupar erros iguais.
  let h = 0x811c9dc5;
  for (let i = 0; i < input.length; i++) {
    h ^= input.charCodeAt(i);
    h = Math.imul(h, 0x01000193);
  }
  return (h >>> 0).toString(16).padStart(8, "0");
}

export function reportSiteError(
  error: unknown,
  extra: Record<string, unknown> = {},
  errorType: "js" | "react" | "api" = "js",
  source: ErrorSource = "imobgrowth_site",
): void {
  if (typeof window === "undefined") return;
  try {
    const err = error instanceof Error ? error : new Error(String(error));
    const message = (err.message || String(error)).slice(0, 2000);
    const stack = (err.stack || "").slice(0, 8000);
    const fingerprint = hash(`${errorType}|${message}|${stack.split("\n").slice(0, 3).join("|")}`);

    const now = Date.now();
    if (now - (lastSent.get(fingerprint) ?? 0) < THROTTLE_MS) return;
    if (now - windowStart > 60_000) {
      windowStart = now;
      windowCount = 0;
    }
    if (windowCount >= MAX_PER_MINUTE) return;
    windowCount++;
    lastSent.set(fingerprint, now);

    void fetch(`${API_BASE}/api/mutation`, {
      method: "POST",
      keepalive: true,
      headers: { "Content-Type": "application/json", "X-App-Flavor": source },
      body: JSON.stringify({
        path: "app_errors:report",
        format: "json",
        args: {
          fingerprint,
          errorType,
          message,
          stack,
          sourceApp: source,
          currentRoute: window.location.pathname,
          platform: "web",
          appName: APP_NAMES[source],
          screenSize: `${window.innerWidth}x${window.innerHeight}`,
          extra: {
            url: window.location.href,
            webHost: window.location.host,
            userAgent: navigator.userAgent,
            ...extra,
          },
        },
      }),
    }).catch(() => {});
  } catch {
    // nunca derruba o site por causa do reporter
  }
}
