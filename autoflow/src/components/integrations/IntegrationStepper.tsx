import { useEffect, useRef } from "react";
import { Check } from "lucide-react";
import { cn } from "@/lib/utils";
import { INFINITYPAY_SETUP_STEPS } from "@/lib/infinityPayConstants";

interface IntegrationStepperProps {
  stepIdx: number;
  completedThrough?: number;
  onStepClick?: (idx: number) => void;
  canJumpToStep?: (idx: number) => boolean;
}

export function IntegrationStepper({
  stepIdx,
  completedThrough = -1,
  onStepClick,
  canJumpToStep = (idx) => idx <= stepIdx,
}: IntegrationStepperProps) {
  const rootRef = useRef<HTMLDivElement>(null);
  const steps = INFINITYPAY_SETUP_STEPS;

  const isStepComplete = (idx: number) => idx < stepIdx || idx <= completedThrough;

  useEffect(() => {
    const root = rootRef.current;
    if (!root) return;

    const container = root.querySelector<HTMLElement>("[data-stepper-scroll]");
    const active = root.querySelector<HTMLElement>("[data-step-active]");
    if (!container || !active) return;

    const targetLeft =
      active.offsetLeft - container.clientWidth / 2 + active.clientWidth / 2;
    container.scrollTo({
      left: Math.max(0, targetLeft),
      behavior: "smooth",
    });
  }, [stepIdx]);

  return (
    <div ref={rootRef} className="w-full min-w-0">
      <div className="flex md:hidden flex-col items-center gap-2 py-1">
        <span className="text-xs font-black text-muted-foreground uppercase tracking-[0.2em]">
          Passo {stepIdx + 1} de {steps.length}
        </span>
        <span className="text-lg font-black text-foreground text-center tracking-tight">
          {steps[stepIdx]?.title}
        </span>
        <div
          data-stepper-scroll
          className="w-full flex justify-center overflow-x-auto overflow-y-hidden touch-pan-x [scrollbar-width:none] [-ms-overflow-style:none] [&::-webkit-scrollbar]:hidden mt-2"
        >
          <div className="flex items-center justify-center gap-1.5 min-w-max mx-auto px-4">
            {steps.map((step, idx) => {
              const isActive = idx === stepIdx;
              const isComplete = isStepComplete(idx);
              const canClick = canJumpToStep(idx) && onStepClick;

              return (
                <button
                  key={step.id}
                  type="button"
                  disabled={!canClick}
                  data-step-active={isActive ? true : undefined}
                  onClick={() => canClick && onStepClick(idx)}
                  title={step.title}
                  className={cn(
                    "shrink-0 rounded-full transition-all",
                    canClick ? "cursor-pointer" : "cursor-default",
                    isActive
                      ? "w-2.5 h-2.5 bg-primary shadow-[0_0_8px_rgba(249,115,22,0.5)]"
                      : "w-2 h-2",
                    !isActive && isComplete && "bg-primary/60",
                    !isActive && !isComplete && "bg-white/15",
                  )}
                  aria-label={step.title}
                  aria-current={isActive ? "step" : undefined}
                />
              );
            })}
          </div>
        </div>
      </div>

      <div
        data-stepper-scroll
        className="hidden md:block w-full min-w-0 overflow-x-auto overflow-y-visible touch-pan-x [scrollbar-width:none] [-ms-overflow-style:none] [&::-webkit-scrollbar]:hidden py-1"
      >
        <div className="flex items-start min-w-max px-1 mx-auto justify-center">
          {steps.map((step, idx) => {
            const isActive = idx === stepIdx;
            const isComplete = isStepComplete(idx);
            const canClick = canJumpToStep(idx) && onStepClick;

            return (
              <div
                key={step.id}
                data-step-active={isActive ? true : undefined}
                className="flex flex-col items-center relative shrink-0 w-[5.5rem] lg:w-[6.5rem]"
              >
                {idx < steps.length - 1 && (
                  <div
                    className={cn(
                      "absolute top-3.5 left-[calc(50%+0.75rem)] right-0 h-0.5 -translate-y-1/2 z-0",
                      isComplete ? "bg-primary" : "bg-border",
                    )}
                  />
                )}
                <button
                  type="button"
                  disabled={!canClick}
                  onClick={() => canClick && onStepClick(idx)}
                  className={cn(
                    "relative z-10 flex flex-col items-center gap-1 group w-full",
                    canClick ? "cursor-pointer" : "cursor-default",
                  )}
                >
                  <div
                    className={cn(
                      "w-7 h-7 rounded-full flex items-center justify-center text-[10px] font-bold border-2 transition-all shrink-0",
                      isActive &&
                        "bg-primary border-primary text-white shadow-lg shadow-primary-500/30",
                      !isActive &&
                        isComplete &&
                        "bg-primary/15 border-primary text-primary",
                      !isActive &&
                        !isComplete &&
                        "bg-muted border-border text-muted-foreground",
                    )}
                  >
                    {isComplete && !isActive ? (
                      <Check className="w-3.5 h-3.5" />
                    ) : (
                      idx + 1
                    )}
                  </div>
                  <span
                    className={cn(
                      "text-[9px] lg:text-[10px] font-semibold text-center leading-tight w-full px-0.5 line-clamp-2",
                      isActive ? "text-foreground" : "text-muted-foreground",
                    )}
                  >
                    {step.short}
                  </span>
                </button>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}
