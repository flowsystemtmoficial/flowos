// Banco de dados (`imob:`, `grill:` e `fit:adminDb*`). Colunas e permissões vêm de servidor/src/{imobgrowth,grill,fitflow}/database.js.
import { P } from "./product";

/** Segmento da URL e nome, na ordem do menu. */
const TABLES: Record<typeof P.ns, [string, string][]> = {
  imob: [
    ["clientes", "Clientes"], ["imoveis", "Imóveis"], ["leads", "Leads dos sites"], ["chamados", "Chamados"], ["faturas", "Faturas"],
    ["funil", "Funil de vendas"], ["suporte", "Suporte"], ["planos", "Planos do site"], ["logins", "Logins"],
  ],
  grill: [
    ["clientes", "Restaurantes"], ["chamados", "Chamados"], ["faturas", "Faturas"],
    ["funil", "Funil de vendas"], ["planos", "Planos do site"], ["logins", "Logins"],
  ],
  fit: [
    ["clientes", "Academias"], ["chamados", "Chamados"], ["faturas", "Faturas"],
    ["funil", "Funil de vendas"], ["planos", "Planos do site"], ["logins", "Logins"],
  ],
};
export const DB_TABLES = TABLES[P.ns];

export type DbOption = { value: string; label?: string; group?: string | null };
export type DbColumn = { key: string; label: string; type: string; editable?: boolean; creatable?: boolean; required?: boolean; options?: DbOption[] };
export type DbRow = { id: string; title: string; locked?: boolean; cells: unknown[] };
export type DbPage = {
  label: string; note?: string | null; createMode?: "row" | "tenant" | null; canDelete?: boolean;
  total: number; page: number; pageSize: number; columns: DbColumn[]; rows: DbRow[];
};
export type DbDeletePreview = {
  title?: string; blocked?: string | null; warning?: string | null; requireText?: string | null; cascade?: { label: string; count: number }[];
};

export function display(c: DbColumn, v: unknown): string {
  if (v === null || v === undefined || v === "") return "";
  switch (c.type) {
    case "money": return Number(v).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
    case "select":
    case "relation": return c.options?.find((o) => o.value === String(v))?.label ?? String(v);
    case "bool": return v === true ? "Sim" : "Não";
    case "date": return String(v).split("-").reverse().join("/");
    case "datetime": {
      const d = new Date(String(v));
      return Number.isNaN(d.getTime()) ? String(v) : d.toLocaleString("pt-BR", { dateStyle: "short", timeStyle: "short" });
    }
    default: return String(v);
  }
}

export const slugify = (text: string) =>
  text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 60);
