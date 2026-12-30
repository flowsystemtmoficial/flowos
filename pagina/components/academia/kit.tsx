"use client";

// Peças do painel da academia: consultas, gravação, tabela e números.
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useState, type ReactNode } from "react";
import { toast } from "sonner";
import { Card, Empty } from "@/components/imobgrowth/app/ui";
import { query } from "@/lib/academia/api";
import { cn } from "@/lib/utils";

/** Consulta ao FitFlow com cache por caminho + argumentos. */
export function useFit<T>(path: string, args: object = {}, enabled = true) {
  return useQuery({ queryKey: [path, args], queryFn: () => query<T>(path, args), enabled });
}

/** Executa uma gravação: avisa o resultado e recarrega as consultas. Devolve `true` se deu certo. */
export function useAction() {
  const client = useQueryClient();
  const [busy, setBusy] = useState(false);
  async function run(fn: () => Promise<unknown>, done = "Salvo") {
    setBusy(true);
    try {
      await fn();
      toast.success(done);
      await client.invalidateQueries();
      return true;
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Não foi possível concluir.");
      return false;
    } finally {
      setBusy(false);
    }
  }
  return { busy, run };
}

export type Column<T> = { label: string; render: (row: T) => ReactNode; right?: boolean };

export function Table<T>({ rows, columns, actions, empty = "Nada por aqui ainda." }: {
  rows: T[]; columns: Column<T>[]; actions?: (row: T) => ReactNode; empty?: string;
}) {
  if (!rows.length) return <Empty>{empty}</Empty>;
  return (
    <div className="overflow-x-auto rounded-2xl border border-border bg-card">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-border text-left text-xs text-muted-foreground">
            {columns.map((c) => <th key={c.label} className={cn("px-3 py-2.5 font-medium", c.right && "text-right")}>{c.label}</th>)}
            {actions && <th />}
          </tr>
        </thead>
        <tbody>
          {rows.map((row, i) => (
            <tr key={i} className="border-b border-border last:border-0">
              {columns.map((c) => <td key={c.label} className={cn("px-3 py-2.5", c.right && "text-right tabular-nums")}>{c.render(row)}</td>)}
              {actions && <td className="px-3 py-1.5"><div className="flex justify-end gap-1.5">{actions(row)}</div></td>}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export function Stats({ items }: { items: [label: string, value: ReactNode][] }) {
  return (
    <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
      {items.map(([label, value]) => (
        <Card key={label}>
          <p className="text-xs text-muted-foreground">{label}</p>
          <p className="mt-1 text-xl font-bold tabular-nums">{value}</p>
        </Card>
      ))}
    </div>
  );
}
