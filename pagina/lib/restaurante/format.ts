const brl = new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" });
const num = new Intl.NumberFormat("pt-BR", { maximumFractionDigits: 3 });

export const money = (v: unknown) => brl.format(Number(v) || 0);
export const qty = (v: unknown) => num.format(Number(v) || 0);
export const pct = (v: unknown) => (v === null || v === undefined ? "—" : `${num.format(Math.round(Number(v) * 10) / 10)}%`);

/** `YYYY-MM-DD` → `DD/MM/YYYY`, sem passar por fuso. */
export const day = (v?: string | null) => (v ? v.slice(0, 10).split("-").reverse().join("/") : "—");

export const dateTime = (v?: number | string | null) =>
  v ? new Date(v).toLocaleString("pt-BR", { timeZone: "America/Fortaleza", dateStyle: "short", timeStyle: "short" }) : "—";

/** Hoje no horário de Brasília, em `YYYY-MM-DD`. */
export const today = () => new Intl.DateTimeFormat("en-CA", { timeZone: "America/Fortaleza" }).format(new Date());
export const monthStart = () => `${today().slice(0, 7)}-01`;
