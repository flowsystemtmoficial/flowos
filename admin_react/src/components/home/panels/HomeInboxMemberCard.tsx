import type { ReactNode } from "react";
import { cn, formatCurrency } from "@/lib/utils";
import { getAvatarColor, getInitials } from "@/lib/personAvatar";

type HomeInboxMemberCardProps = {
  memberId: string;
  name: string;
  subtitle?: string;
  amount: number;
  amountClassName?: string;
  badge?: ReactNode;
  meta?: ReactNode;
  avatarUrl?: string | null;
  children: ReactNode;
};

export function HomeInboxMemberCard({
  memberId,
  name,
  subtitle,
  amount,
  amountClassName = "text-amber-500",
  badge,
  meta,
  avatarUrl,
  children,
}: HomeInboxMemberCardProps) {
  return (
    <div className="flex flex-col rounded-2xl border border-card-border bg-card shadow-card card-accent-top overflow-hidden w-full min-w-0">
      <div className="flex flex-col gap-4 p-3">
        <div className="flex flex-col gap-3">
          <div className="flex items-center gap-3 min-w-0">
            <div
              className={cn(
                "w-12 h-12 rounded-xl flex items-center justify-center text-white text-sm font-black shrink-0 overflow-hidden ring-2 ring-white/5",
                avatarUrl ? "" : getAvatarColor(memberId),
              )}
            >
              {avatarUrl ? (
                <img src={avatarUrl} alt={name} className="w-full h-full object-cover" />
              ) : (
                getInitials(name)
              )}
            </div>
            <div className="min-w-0 flex-1">
              <h3 className="font-bold text-foreground text-base leading-snug truncate">{name}</h3>
              {subtitle ? (
                <p className="text-[11px] text-muted-foreground font-medium mt-0.5 truncate">
                  {subtitle}
                </p>
              ) : null}
            </div>
          </div>

          <div className="text-left shrink-0">
            <p className={cn("text-xl font-black tabular-nums", amountClassName)}>
              {formatCurrency(amount)}
            </p>
            {meta}
            {badge}
          </div>
        </div>

        {children}
      </div>
    </div>
  );
}

export function HomeInboxActionGrid({ children }: { children: ReactNode }) {
  return <div className="grid grid-cols-2 gap-2 w-full min-w-0">{children}</div>;
}
