import { FadeIn } from "@/components/motion/FadeIn";
import { Skeleton } from "@/components/ui/skeleton";

export function PageLoader() {
  return (
    <FadeIn className="flex flex-col items-center justify-center min-h-[50vh] gap-6 px-4">
      <div className="w-full max-w-md space-y-3">
        <Skeleton className="h-10 w-48 rounded-xl" />
        <Skeleton className="h-4 w-full max-w-xs rounded-lg" />
        <div className="grid grid-cols-2 gap-3 pt-4">
          <Skeleton className="h-24 rounded-2xl card-accent-top" />
          <Skeleton className="h-24 rounded-2xl card-accent-top" />
          <Skeleton className="h-24 rounded-2xl card-accent-top" />
          <Skeleton className="h-24 rounded-2xl card-accent-top" />
        </div>
      </div>
      <p className="text-xs text-muted-foreground animate-pulse">Carregando…</p>
    </FadeIn>
  );
}
