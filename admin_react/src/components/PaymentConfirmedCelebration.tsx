import { useEffect, useState } from "react";
import { motion } from "framer-motion";
import { Check } from "lucide-react";

type PaymentConfirmedCelebrationProps = {
  primaryColor?: string;
  title?: string;
  subtitle?: string;
  redirectLabel?: string;
  redirectDelayMs?: number;
  onComplete: () => void;
  layout?: "inline" | "fullscreen";
};

export function PaymentConfirmedCelebration({
  primaryColor = "#22c55e",
  title = "Pagamento confirmado!",
  subtitle = "Você já pode ir para o modalidades ativas. Nos vemos no treino!",
  redirectLabel = "Voltando ao menu",
  redirectDelayMs = 3200,
  onComplete,
  layout = "inline",
}: PaymentConfirmedCelebrationProps) {
  const isFullscreen = layout === "fullscreen";
  const [progress, setProgress] = useState(0);

  useEffect(() => {
    const start = performance.now();
    let frameId: number;

    const tick = (now: number) => {
      const elapsed = now - start;
      setProgress(Math.min(100, (elapsed / redirectDelayMs) * 100));
      if (elapsed < redirectDelayMs) {
        frameId = requestAnimationFrame(tick);
      }
    };

    frameId = requestAnimationFrame(tick);
    const timeoutId = window.setTimeout(onComplete, redirectDelayMs);

    return () => {
      cancelAnimationFrame(frameId);
      window.clearTimeout(timeoutId);
    };
  }, [onComplete, redirectDelayMs]);

  return (
    <motion.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      className={
        isFullscreen
          ? "flex w-full max-w-md flex-col items-center justify-center px-4 py-6 text-center"
          : "flex flex-col items-center justify-center px-4 py-8 text-center"
      }
      role="status"
      aria-live="polite"
    >
      <div
        className={
          isFullscreen
            ? "relative mb-10 flex h-36 w-36 items-center justify-center"
            : "relative mb-8 flex h-28 w-28 items-center justify-center"
        }
      >
        {[0, 1, 2].map((ring) => (
          <motion.span
            key={ring}
            className="absolute inset-0 rounded-full border-2"
            style={{ borderColor: `${primaryColor}55` }}
            initial={{ scale: 0.6, opacity: 0.8 }}
            animate={{ scale: 1.8 + ring * 0.35, opacity: 0 }}
            transition={{
              duration: 1.6,
              delay: ring * 0.25,
              repeat: Infinity,
              ease: "easeOut",
            }}
          />
        ))}

        <motion.div
          className={
            isFullscreen
              ? "relative flex h-32 w-32 items-center justify-center rounded-full shadow-2xl"
              : "relative flex h-24 w-24 items-center justify-center rounded-full shadow-lg"
          }
          style={{
            background: `linear-gradient(135deg, ${primaryColor}, ${primaryColor}cc)`,
            boxShadow: `0 12px 40px ${primaryColor}55`,
          }}
          initial={{ scale: 0, rotate: -20 }}
          animate={{ scale: 1, rotate: 0 }}
          transition={{ type: "spring", stiffness: 260, damping: 18, delay: 0.05 }}
        >
          <motion.div
            initial={{ scale: 0, opacity: 0 }}
            animate={{ scale: 1, opacity: 1 }}
            transition={{ type: "spring", stiffness: 400, damping: 14, delay: 0.2 }}
          >
            <Check
              className={
                isFullscreen ? "h-16 w-16 text-white stroke-[3]" : "h-12 w-12 text-white stroke-[3]"
              }
              aria-hidden
            />
          </motion.div>
        </motion.div>
      </div>

      <motion.h2
        id="payment-success-title"
        className={
          isFullscreen
            ? "text-3xl font-black tracking-tight text-foreground sm:text-4xl"
            : "text-2xl font-black tracking-tight text-foreground"
        }
        initial={{ opacity: 0, y: 12 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.25, duration: 0.4 }}
      >
        {title}
      </motion.h2>

      <motion.p
        className={
          isFullscreen
            ? "mt-3 max-w-[320px] text-base leading-relaxed text-muted-foreground"
            : "mt-2 max-w-[260px] text-sm leading-relaxed text-muted-foreground"
        }
        initial={{ opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.4, duration: 0.4 }}
      >
        {subtitle}
      </motion.p>

      <motion.div
        className={
          isFullscreen
            ? "mt-10 w-full max-w-[280px] space-y-2"
            : "mt-8 w-full max-w-[220px] space-y-2"
        }
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ delay: 0.55 }}
      >
        <div className="h-1.5 overflow-hidden rounded-full bg-white/10">
          <motion.div
            className="h-full rounded-full"
            style={{ backgroundColor: primaryColor, width: `${progress}%` }}
          />
        </div>
        <p className="text-[11px] font-bold uppercase tracking-widest text-muted-foreground/80">
          {redirectLabel}…
        </p>
      </motion.div>
    </motion.div>
  );
}
