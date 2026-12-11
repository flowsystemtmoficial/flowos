import { Eye, EyeOff } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Tooltip,
  TooltipContent,
  TooltipTrigger,
} from "@/components/ui/tooltip";
import { useHideValues } from "@/hooks/use-hide-values";

type HideValuesToggleProps = {
  showTooltip?: boolean;
  className?: string;
};

export function HideValuesToggle({
  showTooltip = true,
  className,
}: HideValuesToggleProps) {
  const { hideValues, toggleHideValues } = useHideValues();
  const label = hideValues ? "Mostrar valores" : "Ocultar valores";

  const button = (
    <Button
      type="button"
      variant="ghost"
      size="icon"
      className={
        className ??
        "h-9 w-9 shrink-0 text-sidebar-foreground/70 hover:text-sidebar-foreground"
      }
      onClick={toggleHideValues}
      aria-label={label}
      aria-pressed={hideValues}
    >
      {hideValues ? (
        <EyeOff className="h-4 w-4" />
      ) : (
        <Eye className="h-4 w-4" />
      )}
    </Button>
  );

  if (!showTooltip) return button;

  return (
    <Tooltip delayDuration={0}>
      <TooltipTrigger asChild>{button}</TooltipTrigger>
      <TooltipContent side="right" className="font-semibold">
        {label}
      </TooltipContent>
    </Tooltip>
  );
}
