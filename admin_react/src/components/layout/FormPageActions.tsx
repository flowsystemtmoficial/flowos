import type { ReactNode } from "react";
import { Link } from "wouter";
import { Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";

export type FormPageSecondaryAction = {
  label: string;
  onClick: () => void;
  disabled?: boolean;
};

type FormPageActionsProps = {
  cancelHref?: string;
  onCancel?: () => void;
  onSubmit: () => void;
  submitLabel: ReactNode;
  isSaving?: boolean;
  submitDisabled?: boolean;
  secondaryAction?: FormPageSecondaryAction;
  submitIcon?: ReactNode;
};

export function FormPageActions({
  cancelHref,
  onCancel,
  onSubmit,
  submitLabel,
  isSaving = false,
  submitDisabled = false,
  secondaryAction,
  submitIcon,
}: FormPageActionsProps) {
  const cancelButton = (
    <Button
      type="button"
      variant="ghost"
      onClick={onCancel}
      className="h-11 px-0 sm:px-4 font-semibold text-muted-foreground hover:text-foreground hover:bg-transparent"
    >
      Cancelar
    </Button>
  );

  return (
    <div className="flex items-center justify-between gap-4 pt-2">
      {onCancel ? cancelButton : cancelHref ? <Link href={cancelHref}>{cancelButton}</Link> : null}
      <div className="flex items-center gap-2 sm:gap-3 shrink-0">
        {secondaryAction && (
          <Button
            type="button"
            variant="outline"
            disabled={isSaving || secondaryAction.disabled}
            onClick={secondaryAction.onClick}
            className="h-11 border-orange-500/30 text-orange-500 hover:bg-orange-500/10"
          >
            {secondaryAction.label}
          </Button>
        )}
        <Button
          type="button"
          disabled={isSaving || submitDisabled}
          onClick={onSubmit}
          className="h-11 btn-primary-glow bg-primary hover:bg-primary/90 min-w-[140px] px-6"
        >
          {isSaving ? <Loader2 className="w-4 h-4 animate-spin" /> : submitIcon}
          {submitLabel}
        </Button>
      </div>
    </div>
  );
}
