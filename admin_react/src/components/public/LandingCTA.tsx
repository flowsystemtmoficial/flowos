import type { ComponentProps } from "react";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

type LandingCTAProps = ComponentProps<typeof Button> & {
  glow?: boolean;
};

export function LandingCTA({ className, glow = true, children, ...props }: LandingCTAProps) {
  return (
    <Button className={cn(glow && "btn-primary-glow", className)} {...props}>
      {children}
    </Button>
  );
}
