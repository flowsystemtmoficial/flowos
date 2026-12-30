const brl = new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" });

export const money = (v: unknown) => brl.format(Number(v) || 0);
/** O FitFlow guarda a maior parte dos valores em centavos. */
export const cents = (v: unknown) => money((Number(v) || 0) / 100);

/** `YYYY-MM-DD` → `DD/MM/YYYY`, sem passar por fuso. */
export const day = (v?: string | null) => (v ? v.slice(0, 10).split("-").reverse().join("/") : "—");

export const date = (v?: number | null) => (v ? new Date(v).toLocaleDateString("pt-BR", { timeZone: "America/Fortaleza" }) : "—");

/** Mês atual no horário de Brasília, em `YYYY-MM`. */
export const thisMonth = () => new Intl.DateTimeFormat("en-CA", { timeZone: "America/Fortaleza" }).format(new Date()).slice(0, 7);
