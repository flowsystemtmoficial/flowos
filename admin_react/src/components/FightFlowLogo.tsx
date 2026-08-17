import { FIGHTFLOW_LOGO_SRC } from "@/lib/brand";
import { cn } from "@/lib/utils";

type FightFlowLogoProps = {
  className?: string;
  alt?: string;
};

export function FightFlowLogo({ className, alt = "FitFlow" }: FightFlowLogoProps) {
  return (
    <img src={FIGHTFLOW_LOGO_SRC} alt={alt} className={cn("w-auto object-contain", className)} />
  );
}
