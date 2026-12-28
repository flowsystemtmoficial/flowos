"use client";

// Torre de Controle do PDV: saúde dos caixas, próximas jogadas e diagnóstico (`grill:adminPdvOverview`).
import { useQuery } from "@tanstack/react-query";
import { Empty, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { query } from "@/lib/imob-app/api";
import { useRestaurants } from "./data";
import { PdvDiagnosis, PdvFleet } from "./PdvFleet";
import { PdvHero, PdvPlays, PdvPulse } from "./PdvHero";
import { incidents, pdvPlays, type Overview } from "./pdv";

export function PdvScreen() {
  const q = useQuery({
    queryKey: ["grill:pdvOverview"],
    // O limite alto traz ocorrências suficientes para o diagnóstico mostrar o stack de cada problema.
    queryFn: () => query<Overview>("grill:adminPdvOverview", { limit: 300 }),
    refetchInterval: 60_000,
  });
  // Só para trocar o slug pelo nome e oferecer o WhatsApp; a tela funciona sem.
  const restaurants = new Map((useRestaurants().data ?? []).map((r) => [r.slug, r]));
  const data = q.data;
  const problems = data ? incidents(data) : [];
  return (
    <Page title="Torre de Controle" subtitle="ChefGrowth PDV: os caixas estão de pé, o que fazer agora e o que está quebrando.">
      {/* Falha numa atualização não apaga a tela: o hero avisa que parou de atualizar. */}
      {!data && <QueryState q={q} />}
      {data && (
        <>
          <PdvHero data={data} live={!q.isError} />
          {data.devices.total === 0 && (
            <Empty>Instale o ChefGrowth PDV num restaurante e faça o login: o caixa aparece aqui no primeiro sinal.</Empty>
          )}
          <div className="grid gap-3 lg:grid-cols-2">
            <PdvPlays plays={pdvPlays(data, problems, restaurants)} />
            <PdvPulse days={data.errors.byDay} />
          </div>
          {data.devices.total > 0 && <PdvFleet devices={data.devices.list} restaurants={restaurants} />}
          <PdvDiagnosis list={problems} restaurants={restaurants} />
        </>
      )}
    </Page>
  );
}
