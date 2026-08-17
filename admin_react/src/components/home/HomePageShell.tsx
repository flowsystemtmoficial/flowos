import type { ReactNode } from "react";
import { FadeIn } from "@/components/motion/FadeIn";
import { useIsMobile } from "@/hooks/use-mobile";
import { cn } from "@/lib/utils";

type HomePageShellProps = {
  children: ReactNode;
  className?: string;
};

const innerClassName =
  "w-full max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-5 sm:py-6 space-y-6 sm:space-y-8";

export function HomePageShell({ children, className }: HomePageShellProps) {
  const isMobile = useIsMobile();

  if (isMobile) {
    return (
      <div className={cn("ambient-glow w-full touch-scroll-y", className)}>
        <div className={innerClassName}>{children}</div>
      </div>
    );
  }

  return (
    <FadeIn ambientGlow className={className}>
      <div className={innerClassName}>{children}</div>
    </FadeIn>
  );
}
