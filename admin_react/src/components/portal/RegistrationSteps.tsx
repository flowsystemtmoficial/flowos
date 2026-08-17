import { CheckCircle2 } from "lucide-react";
import { cn } from "@/lib/utils";

type RegistrationStep = {
  key: string;
  title: string;
};

type RegistrationStepsProps = {
  steps: RegistrationStep[];
  currentStep: number;
  primaryColor: string;
  variant?: "default" | "chat";
};

export function RegistrationSteps({
  steps,
  currentStep,
  primaryColor,
  variant = "default",
}: RegistrationStepsProps) {
  return (
    <div
      className={cn(
        "flex items-stretch justify-between gap-1",
        variant === "chat"
          ? "px-0 py-1"
          : "rounded-2xl border border-white/8 bg-background/25 px-2 py-3",
      )}
    >
      {steps.map((step, index) => {
        const stepNumber = index + 1;
        const active = currentStep >= stepNumber;
        const current = currentStep === stepNumber;
        return (
          <div key={step.key} className="flex min-w-0 flex-1 flex-col items-center gap-1.5 px-0.5">
            <span
              className={cn(
                "flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-xs font-black transition-colors",
                active ? "text-white" : "bg-white/5 text-muted-foreground",
              )}
              style={active ? { backgroundColor: primaryColor } : undefined}
            >
              {currentStep > stepNumber ? <CheckCircle2 className="h-4 w-4" /> : stepNumber}
            </span>
            <span
              className={cn(
                "line-clamp-2 text-center text-[9px] font-bold leading-tight",
                current ? "text-foreground" : "text-muted-foreground",
              )}
            >
              {step.title}
            </span>
          </div>
        );
      })}
    </div>
  );
}
