import { Fragment } from "react";
import { motion } from "framer-motion";
import { ChevronRight, Loader2 } from "lucide-react";
import { cn } from "@/lib/utils";
import type { ChatQuickReply } from "@/components/chat/types";
import { getPortalChatOptionMeta } from "./portalChatOptionMeta";

export type PortalChatOptionsMessageProps = {
  options: ChatQuickReply[];
  onSelect: (value: string, label: string) => void;
  disabled?: boolean;
  primaryColor?: string;
  variant?: "all" | "primary" | "secondary";
};

function PrimaryOptionButton({
  opt,
  index,
  disabled,
  primaryColor,
  onSelect,
}: {
  opt: ChatQuickReply;
  index: number;
  disabled?: boolean;
  primaryColor: string;
  onSelect: (value: string, label: string) => void;
}) {
  const { icon: Icon } = getPortalChatOptionMeta(opt.value);

  return (
    <motion.div
      key={opt.value}
      initial={{ opacity: 0, y: 6 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ delay: index * 0.04, duration: 0.22 }}
    >
      <motion.button
        type="button"
        disabled={disabled}
        whileTap={disabled ? undefined : { scale: 0.98 }}
        onClick={() => onSelect(opt.value, opt.label)}
        className={cn(
          "group relative flex w-full items-center gap-4 overflow-hidden rounded-2xl border p-3.5 text-left transition-all duration-200",
          "border-white/15 bg-card/60",
          "disabled:pointer-events-none disabled:opacity-50",
        )}
        style={{
          backgroundImage: `linear-gradient(120deg, ${primaryColor}18, transparent 55%)`,
          boxShadow: `0 12px 32px ${primaryColor}20`,
        }}
        onMouseEnter={(e) => {
          if (disabled) return;
          e.currentTarget.style.boxShadow = `0 0 24px ${primaryColor}28`;
        }}
        onMouseLeave={(e) => {
          e.currentTarget.style.boxShadow = `0 12px 32px ${primaryColor}20`;
        }}
      >
        <div
          className="pointer-events-none absolute inset-0 opacity-40"
          style={{
            background: `linear-gradient(120deg, ${primaryColor}15, transparent 55%)`,
          }}
        />
        {disabled ? (
          <Loader2 className="mx-auto h-4 w-4 animate-spin text-muted-foreground" />
        ) : (
          <>
            <div
              className="relative flex h-12 w-12 shrink-0 items-center justify-center rounded-xl"
              style={{
                background: `linear-gradient(145deg, ${primaryColor}35, ${primaryColor}10)`,
                color: primaryColor,
              }}
            >
              <Icon className="h-5 w-5" strokeWidth={2} />
            </div>
            <div className="relative min-w-0 flex-1">
              <p className="text-sm font-bold tracking-tight text-foreground">{opt.label}</p>
              {opt.description ? (
                <p className="mt-0.5 text-xs leading-snug text-muted-foreground">
                  {opt.description}
                </p>
              ) : null}
            </div>
            <ChevronRight className="relative h-4 w-4 shrink-0 text-muted-foreground transition-transform group-hover:translate-x-0.5" />
          </>
        )}
      </motion.button>
    </motion.div>
  );
}

function SecondaryOptionButton({
  opt,
  index,
  disabled,
  primaryColor,
  onSelect,
}: {
  opt: ChatQuickReply;
  index: number;
  disabled?: boolean;
  primaryColor: string;
  onSelect: (value: string, label: string) => void;
}) {
  const { icon: Icon, featured } = getPortalChatOptionMeta(opt.value);

  return (
    <motion.div
      key={opt.value}
      initial={{ opacity: 0, y: 6 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ delay: index * 0.04, duration: 0.22 }}
    >
      <motion.button
        type="button"
        disabled={disabled}
        whileTap={disabled ? undefined : { scale: 0.98 }}
        onClick={() => onSelect(opt.value, opt.label)}
        className={cn(
          "group relative flex w-full items-center overflow-hidden rounded-xl border px-3",
          "min-h-[48px] text-left transition-all duration-200",
          "disabled:pointer-events-none disabled:opacity-50",
          disabled ? "justify-center" : "gap-3",
          featured
            ? "border-white/18 bg-card/60"
            : "border-white/10 bg-card/50 hover:border-white/18 hover:bg-white/6",
        )}
        style={{
          backgroundImage: `linear-gradient(120deg, ${primaryColor}12, transparent 60%)`,
          boxShadow: featured ? `0 8px 24px ${primaryColor}18` : undefined,
        }}
        onMouseEnter={(e) => {
          if (disabled) return;
          e.currentTarget.style.boxShadow = `0 0 20px ${primaryColor}20`;
        }}
        onMouseLeave={(e) => {
          e.currentTarget.style.boxShadow = featured ? `0 8px 24px ${primaryColor}18` : "";
        }}
      >
        {disabled ? (
          <Loader2 className="h-4 w-4 animate-spin text-muted-foreground" />
        ) : (
          <>
            <div
              className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg"
              style={{
                background: `linear-gradient(145deg, ${primaryColor}35, ${primaryColor}10)`,
                color: primaryColor,
              }}
            >
              <Icon className="h-4 w-4" strokeWidth={2} />
            </div>
            <span className="min-w-0 flex-1 text-sm font-semibold leading-snug text-foreground">
              {opt.label}
            </span>
            <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground transition-transform group-hover:translate-x-0.5" />
          </>
        )}
      </motion.button>
    </motion.div>
  );
}

export function PortalChatOptionsMessage({
  options,
  onSelect,
  disabled,
  primaryColor = "#f97316",
  variant = "all",
}: PortalChatOptionsMessageProps) {
  if (options.length === 0) return null;

  return (
    <div className="flex flex-col gap-2.5 pt-1">
      {options.map((opt, index) => {
        const usePrimaryStyle = variant === "primary" || (variant === "all" && opt.primary);
        const showDividerAbove = usePrimaryStyle && index > 0 && !options[index - 1]?.primary;

        return (
          <Fragment key={opt.value}>
            {showDividerAbove ? (
              <div className="border-t border-white/10 pt-1" role="separator" />
            ) : null}
            {usePrimaryStyle ? (
              <PrimaryOptionButton
                opt={opt}
                index={index}
                disabled={disabled}
                primaryColor={primaryColor}
                onSelect={onSelect}
              />
            ) : (
              <SecondaryOptionButton
                opt={opt}
                index={index}
                disabled={disabled}
                primaryColor={primaryColor}
                onSelect={onSelect}
              />
            )}
          </Fragment>
        );
      })}
    </div>
  );
}
