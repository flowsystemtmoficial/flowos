"use client";

// Andamento do restaurante no Plano de onboarding (Posicionamento › Manuais).
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { useTenants } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Modal, QueryState } from "@/components/imobgrowth/app/ui";
import { onboardingSteps } from "../OnboardingModal";
import { Progress } from "../parts";

export function RestaurantOnboarding({ slug, onClose }: { slug: string; onClose: () => void }) {
  const tenants = useTenants();
  const steps = useQuery({ queryKey: ["onboardingSteps"], queryFn: onboardingSteps });
  const done = useQuery({
    queryKey: ["grill:adminGetOnboarding", slug],
    queryFn: () => query<string[]>("grill:adminGetOnboarding", { slug }),
  });
  const name = tenants.data?.find((t) => t.slug.toLowerCase() === slug)?.name ?? slug;
  return (
    <Modal open onClose={onClose} title={`Onboarding · ${name}`}>
      <QueryState q={steps.data ? done : steps} />
      {steps.data && done.data && <Steps slug={slug} steps={steps.data} saved={done.data} />}
    </Modal>
  );
}

function Steps({ slug, steps, saved }: { slug: string; steps: string[]; saved: string[] }) {
  const { busy, run } = useAction();
  const [checked, setChecked] = useState(() => new Set(saved));
  const count = steps.filter((s) => checked.has(s)).length;

  const toggle = (step: string, value: boolean) =>
    void run(async () => {
      setChecked(new Set(await mutate<string[]>("grill:adminSetOnboardingStep", { slug, step, done: value })));
    });

  if (!steps.length) return <p className="text-sm text-muted-foreground">O Plano de onboarding ainda não foi preenchido em Posicionamento › Manuais.</p>;
  return (
    <div className="space-y-2">
      <div className="text-sm font-bold">{count} de {steps.length} etapas</div>
      <Progress done={count} total={steps.length} />
      {steps.map((s) => (
        <label key={s} className="flex cursor-pointer gap-2 py-1 text-sm">
          <input type="checkbox" className="mt-0.5 size-4 shrink-0" disabled={busy} checked={checked.has(s)} onChange={(e) => toggle(s, e.target.checked)} />
          <span className={cn(checked.has(s) && "text-muted-foreground")}>{s}</span>
        </label>
      ))}
    </div>
  );
}
