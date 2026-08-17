import type { ReactNode } from "react";
import { FightFlowLogo } from "@/components/FightFlowLogo";
import { AuthPremiumBackground } from "./AuthPremiumBackground";
import { cn } from "@/lib/utils";

type NativeLoginLayoutProps = {
  title: ReactNode;
  subtitle?: ReactNode;
  children: ReactNode;
  footer?: ReactNode;
  showLogo?: boolean;
  primaryColor?: string;
  className?: string;
};

export function NativeLoginLayout({
  title,
  subtitle,
  children,
  footer,
  showLogo = true,
  primaryColor,
  className,
}: NativeLoginLayoutProps) {
  return (
    <div
      className={cn(
        "relative flex h-dvh flex-col overflow-hidden bg-[#050505] px-6 py-safe",
        className,
      )}
      style={primaryColor ? ({ "--auth-primary": primaryColor } as React.CSSProperties) : undefined}
    >
      <AuthPremiumBackground primaryColor={primaryColor} />

      <div className="relative z-10 mx-auto flex min-h-0 w-full max-w-md flex-1 flex-col justify-center">
        <div className="max-h-full overflow-x-hidden overflow-y-auto overscroll-contain">
          <div className="mb-8 text-center">
            {showLogo && (
              <div className="mx-auto mb-6 flex justify-center">
                <FightFlowLogo className="auth-logo-glow h-20 w-auto" />
              </div>
            )}
            <h1 className="text-2xl font-black uppercase tracking-tight text-gradient-metallic">
              {title}
            </h1>
            {subtitle && <p className="mt-2 text-sm leading-relaxed text-white/60">{subtitle}</p>}
          </div>

          <div>{children}</div>

          {footer && <div className="mt-6 text-center">{footer}</div>}
        </div>
      </div>
    </div>
  );
}
