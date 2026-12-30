"use client";

// Checklist de implantação da academia (o mesmo do FitFlow, `organizations:*OnboardingChecklist*`).
import { useQuery } from "@tanstack/react-query";
import { Modal, QueryState } from "@/components/imobgrowth/app/ui";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { cn } from "@/lib/utils";
import { Progress } from "../parts";
import { useAcademies } from "./data";

type Checklist = { checklist: { id: string; label: string }[]; checklistState: Record<string, boolean> };

export function AcademyChecklist({ organizationId }: { organizationId: string }) {
  const q = useQuery({
    queryKey: ["fit:onboarding", organizationId],
    queryFn: () => query<Checklist>("organizations:getOnboardingChecklist", { organizationId }),
  });
  const { busy, run } = useAction();
  if (!q.data) return <QueryState q={q} />;
  const { checklist, checklistState } = q.data;
  const count = checklist.filter((s) => checklistState[s.id]).length;

  const toggle = (itemId: string, done: boolean) =>
    void run(async () => {
      await mutate("organizations:updateOnboardingChecklist", { organizationId, itemId, done });
      await q.refetch();
    });

  return (
    <div className="space-y-2">
      <div className="text-sm font-bold">{count} de {checklist.length} etapas</div>
      <Progress done={count} total={checklist.length} />
      {checklist.map((s) => (
        <label key={s.id} className="flex cursor-pointer gap-2 py-1 text-sm">
          <input type="checkbox" className="mt-0.5 size-4 shrink-0" disabled={busy} checked={!!checklistState[s.id]} onChange={(e) => toggle(s.id, e.target.checked)} />
          <span className={cn(checklistState[s.id] && "text-muted-foreground")}>{s.label}</span>
        </label>
      ))}
    </div>
  );
}

export function AcademyOnboarding({ slug, onClose }: { slug: string; onClose: () => void }) {
  const q = useAcademies();
  const academy = q.data?.find((a) => a.slug === slug);
  return (
    <Modal open onClose={onClose} title={`Onboarding · ${academy?.name ?? slug}`}>
      <QueryState q={q} />
      {academy && <AcademyChecklist organizationId={academy.id} />}
    </Modal>
  );
}
