"use client";

// Central do PDV: computadores por versão, erros e restaurantes (`grill:adminPdvOverview`).
import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { Card, Empty, Page, Pill, QueryState } from "@/components/imobgrowth/app/ui";
import { query } from "@/lib/imob-app/api";
import { Kpi } from "../parts";

type Overview = {
  devices: { total: number; online24h: number; byVersion: { version: string; count: number }[] };
  errors: {
    errors24h: number; warns24h: number;
    top: { signature: string; message?: string; level: string; count: number; orgs: number; lastSeen?: string | null; lastVersion?: string | null }[];
  };
  perOrg: { orgSlug: string; devices: number; online: number; versions: string[]; lastSeen?: string | null; errors24h: number }[];
};

const when = (v?: string | null) => (v ? new Date(v).toLocaleString("pt-BR", { dateStyle: "short", timeStyle: "short" }) : "—");

export function PdvScreen() {
  const q = useQuery({ queryKey: ["grill:pdvOverview"], queryFn: () => query<Overview>("grill:adminPdvOverview"), refetchInterval: 60_000 });
  const data = q.data;
  return (
    <Page title="ChefGrowth PDV" subtitle="Computadores instalados, versões e erros dos últimos 14 dias.">
      <QueryState q={q} />
      {data && (
        <>
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            <Kpi label="Computadores" value={data.devices.total} />
            <Kpi label="Ligados em 24h" value={data.devices.online24h} />
            <Kpi label="Erros em 24h" value={data.errors.errors24h} color={data.errors.errors24h ? "#EF4444" : "#10B981"} />
            <Kpi label="Avisos em 24h" value={data.errors.warns24h} />
          </div>
          <div className="flex flex-wrap gap-2">
            {data.devices.byVersion.map((v) => <Pill key={v.version}>v{v.version}: {v.count}</Pill>)}
          </div>

          <h2 className="pt-3 text-lg font-bold">Restaurantes</h2>
          {data.perOrg.length === 0 && <Empty>Nenhum PDV reportou ainda.</Empty>}
          <div className="grid gap-3 lg:grid-cols-2">
            {data.perOrg.map((o) => (
              <Link key={o.orgSlug} href={`/gestao/clientes/${o.orgSlug}`} className="block">
                <Card className="text-sm">
                  <p className="font-bold">{o.orgSlug}</p>
                  <p className="text-xs text-muted-foreground">
                    {o.online} de {o.devices} ligados · v{o.versions.join(", ") || "?"} · visto em {when(o.lastSeen)}
                  </p>
                  {o.errors24h > 0 && <p className="text-xs font-semibold text-red-500">{o.errors24h} erros em 24h</p>}
                </Card>
              </Link>
            ))}
          </div>

          <h2 className="pt-3 text-lg font-bold">Erros mais repetidos</h2>
          {data.errors.top.length === 0 && <Empty>Nenhum erro registrado.</Empty>}
          {data.errors.top.map((e) => (
            <Card key={e.signature} className="text-sm">
              <p className="line-clamp-2 break-all">{e.message}</p>
              <p className="text-xs text-muted-foreground">
                {e.level} · {e.count}× em {e.orgs} restaurante(s) · v{e.lastVersion ?? "?"} · {when(e.lastSeen)}
              </p>
            </Card>
          ))}
        </>
      )}
    </Page>
  );
}
