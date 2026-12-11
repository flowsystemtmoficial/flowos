import { cn } from "@/lib/utils";

/** Aceternity-style animated spotlight blob. */
export function Spotlight({ className }: { className?: string }) {
  return (
    <div
      aria-hidden
      className={cn(
        "pointer-events-none absolute -top-56 left-1/3 h-[32rem] w-[32rem] -translate-x-1/2 rounded-full opacity-[0.14] blur-[140px]",
        "animate-[pulse_8s_cubic-bezier(0.4,0,0.6,1)_infinite] bg-gradient-gold",
        className,
      )}
    />
  );
}