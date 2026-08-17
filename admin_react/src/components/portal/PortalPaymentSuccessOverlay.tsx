import { useEffect } from "react";
import { motion } from "framer-motion";
import { PaymentConfirmedCelebration } from "@/components/PaymentConfirmedCelebration";
import { PortalLogo } from "@/components/portal/PortalChrome";

type PortalPaymentSuccessOverlayProps = {
  academyName: string;
  logoUrl?: string;
  primaryColor: string;
  subtitle?: string;
  redirectDelayMs?: number;
  onComplete: () => void;
};

export function PortalPaymentSuccessOverlay({
  academyName,
  logoUrl,
  primaryColor,
  subtitle = "Pagamento registrado. Você já pode ir para o modalidades ativas!",
  redirectDelayMs = 3200,
  onComplete,
}: PortalPaymentSuccessOverlayProps) {
  const successAccent = "#22c55e";

  useEffect(() => {
    const previousOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    return () => {
      document.body.style.overflow = previousOverflow;
    };
  }, []);

  return (
    <motion.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.35 }}
      className="fixed inset-0 z-[200] flex min-h-[100dvh] flex-col overflow-hidden"
      role="dialog"
      aria-modal="true"
      aria-labelledby="payment-success-title"
    >
      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background: `
            radial-gradient(ellipse 90% 60% at 50% 20%, ${successAccent}35, transparent 65%),
            radial-gradient(ellipse 70% 50% at 50% 100%, ${primaryColor}18, transparent),
            hsl(var(--background))
          `,
        }}
      />
      <div className="pointer-events-none absolute inset-0 bg-[linear-gradient(to_bottom,transparent_0%,hsl(var(--background))_90%)]" />

      <div className="relative z-10 flex flex-1 flex-col">
        <header className="shrink-0 px-6 pt-10 text-center sm:pt-14">
          <PortalLogo name={academyName} logoUrl={logoUrl} primaryColor={primaryColor} size="md" />
          <p className="mt-4 text-sm font-medium text-muted-foreground">{academyName}</p>
        </header>

        <div className="flex flex-1 flex-col items-center justify-center px-6 pb-12">
          <PaymentConfirmedCelebration
            primaryColor={successAccent}
            subtitle={subtitle}
            redirectLabel="Voltando ao menu"
            redirectDelayMs={redirectDelayMs}
            onComplete={onComplete}
            layout="fullscreen"
          />
        </div>
      </div>
    </motion.div>
  );
}
