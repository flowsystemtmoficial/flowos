// Avisa o servidor qual navegador está usando o painel (tela ImobGrowth Web da gestão).
// Espelha imob_app_heartbeat.dart do APK. Falha nunca atrapalha o painel.
import { mutate } from "./api";

const DEVICE_KEY = "imob_device_id";
const SIX_HOURS = 6 * 3_600_000;
const RETRY = 10 * 60_000;
const nextAt = new Map<string, number>();

function channel() {
  const standalone = window.matchMedia("(display-mode: standalone)").matches
    || (navigator as Navigator & { standalone?: boolean }).standalone === true;
  if (!standalone) return "web";
  return /iPad|iPhone|iPod/.test(navigator.userAgent) ? "pwa_ios" : "pwa_android";
}

/** Id aleatório deste navegador: não identifica o aparelho fora do painel. */
function deviceId() {
  const saved = window.localStorage.getItem(DEVICE_KEY);
  if (saved) return saved;
  const id = Array.from(crypto.getRandomValues(new Uint8Array(16)), (b) => b.toString(16).padStart(2, "0")).join("");
  window.localStorage.setItem(DEVICE_KEY, id);
  return id;
}

export async function sendHeartbeat(tenantSlug: string) {
  const now = Date.now();
  if (now < (nextAt.get(tenantSlug) ?? 0)) return;
  nextAt.set(tenantSlug, now + RETRY);
  try {
    await mutate("imob:appHeartbeat", { deviceId: deviceId(), channel: channel(), os: navigator.platform });
    nextAt.set(tenantSlug, now + SIX_HOURS);
  } catch {
    // tenta de novo depois
  }
}
