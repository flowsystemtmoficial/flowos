import { lazy, Suspense } from "react";
import { Skeleton } from "@/components/ui/skeleton";

const HomeInboxLatePanel = lazy(() =>
  import("./HomeInboxLatePanel").then((m) => ({ default: m.HomeInboxLatePanel })),
);
const HomeInboxPendingPaymentsPanel = lazy(() =>
  import("./HomeInboxPendingPaymentsPanel").then((m) => ({
    default: m.HomeInboxPendingPaymentsPanel,
  })),
);

type HomeInboxPanelProps = {
  id: string;
};

function PanelFallback() {
  return (
    <div className="space-y-2 py-2">
      {Array.from({ length: 2 }).map((_, i) => (
        <Skeleton key={i} className="h-20 rounded-xl" />
      ))}
    </div>
  );
}

export function HomeInboxPanel({ id }: HomeInboxPanelProps) {
  return (
    <div className="mt-3 rounded-xl border border-card-border/80 bg-card/40 p-3 w-full min-w-0 overflow-hidden">
      <Suspense fallback={<PanelFallback />}>
        {id === "late" && <HomeInboxLatePanel />}
        {id === "pending" && <HomeInboxPendingPaymentsPanel />}
      </Suspense>
    </div>
  );
}
