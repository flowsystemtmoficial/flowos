import { lazy, Suspense } from "react";
import { Skeleton } from "@/components/ui/skeleton";

const Inadimplentes = lazy(() => import("@/pages/Inadimplentes"));

export function HomeInboxLatePanel() {
  return (
    <div className="max-h-[60vh] overflow-y-auto overflow-x-hidden w-full min-w-0">
      <Suspense
        fallback={
          <div className="space-y-3 py-2">
            {Array.from({ length: 2 }).map((_, i) => (
              <Skeleton key={i} className="h-32 rounded-xl" />
            ))}
          </div>
        }
      >
        <Inadimplentes embedded />
      </Suspense>
    </div>
  );
}
