import type { ReactNode } from "react";
import { FadeIn } from "@/components/motion/FadeIn";
import { cn } from "@/lib/utils";

type PublicSectionProps = {
  id?: string;
  children: ReactNode;
  className?: string;
  containerClassName?: string;
  ambientGlow?: boolean;
};

export function PublicSection({
  id,
  children,
  className,
  containerClassName,
  ambientGlow = false,
}: PublicSectionProps) {
  return (
    <FadeIn id={id} ambientGlow={ambientGlow} className={cn("relative py-16 md:py-24", className)}>
      <div className={cn("mx-auto max-w-7xl px-4 md:px-8", containerClassName)}>{children}</div>
    </FadeIn>
  );
}
