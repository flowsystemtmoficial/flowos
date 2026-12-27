"use client";

// Andamento do corretor no Plano de onboarding (Posicionamento › Manuais).
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { lastSeenLabel, onboarding, signals, useTenants, type AdminTenant } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Empty, Modal, QueryState } from "@/components/imobgrowth/app/ui";
import { Progress } from "./parts";
import { P } from "@/lib/gestao/product";

type Business = { manuals?: { infrastructure_id?: string; onboarding_plan?: string | null }[] };

export async function onboardingSteps() {
  const ws = await mutate<{ infrastructure_id?: string }>("alinhamento:ensureInfraWorkspace", { key: P.key });
  const data = await query<Business>("alinhamento:listBusiness");
  const manual = data.manuals?.find((m) => m.infrastructure_id === ws.infrastructure_id);
  return (manual?.onboarding_plan ?? "").split("\n").map((s) => s.trim()).filter(Boolean);
}

export function OnboardingModal({ slug, onClose }: { slug: string; onClose: () => void }) {
  const tenants = useTenants();
  const steps = useQuery({ queryKey: ["onboardingSteps"], queryFn: onboardingSteps });
  const tenant = tenants.data?.find((t) => t.slug.toLowerCase() === slug);
  return (
    <Modal open onClose={onClose} title={`Onboarding · ${tenant?.name ?? slug}`} wide>
      <QueryState q={tenants.isLoading || tenants.error ? tenants : steps} />
      {tenants.data && !tenant && <Empty>Cliente não encontrado.</Empty>}
      {tenant && steps.data && <Content tenant={tenant} steps={steps.data} />}
    </Modal>
  );
}

function Content({ tenant, steps }: { tenant: AdminTenant; steps: string[] }) {
  const { busy, run } = useAction();
  /** Marcações feitas nesta janela, por cima do que veio do servidor. */
  const [changed, setChanged] = useState<Record<string, boolean>>({});
  const isDone = (s: string) => changed[s] ?? (tenant.onboardingDone ?? []).includes(s);
  const done = steps.filter(isDone).length;

  const toggle = (step: string, value: boolean) =>
    void run(async () => {
      await mutate("imob:adminSetOnboardingStep", { id: tenant.id, step, done: value });
      setChanged((c) => ({ ...c, [step]: value }));
    });

  const facts: [string, boolean][] = [["Creci informado", !!tenant.creci], ...onboarding(tenant), ...signals(tenant)];

  return (
    <div className="grid gap-5 sm:grid-cols-[1fr_16rem]">
      <div className="space-y-2">
        {!steps.length ? (
          <p className="text-sm text-muted-foreground">O Plano de onboarding ainda não foi preenchido em Posicionamento › Manuais.</p>
        ) : (
          <>
            <div className="text-sm font-bold">{done} de {steps.length} etapas</div>
            <Progress done={done} total={steps.length} />
            {steps.map((s) => (
              <label key={s} className="flex cursor-pointer gap-2 py-1 text-sm">
                <input type="checkbox" className="mt-0.5 size-4 shrink-0" disabled={busy} checked={isDone(s)} onChange={(e) => toggle(s, e.target.checked)} />
                <span className={cn(isDone(s) && "text-muted-foreground")}>{s}</span>
              </label>
            ))}
          </>
        )}
      </div>
      <div className="space-y-1">
        <div className="text-xs font-bold uppercase text-muted-foreground">No sistema</div>
        <p className="text-xs text-muted-foreground">
          {tenant.publishedCount ?? 0} imóveis publicados · {tenant.leadsTotal ?? 0} leads · {lastSeenLabel(tenant)}
        </p>
        {facts.map(([label, ok]) => (
          <div key={label} className={cn("text-sm", !ok && "text-muted-foreground")}>{ok ? "✅" : "○"} {label}</div>
        ))}
      </div>
    </div>
  );
}
