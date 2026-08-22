import { motion } from "framer-motion";
import { cn } from "@/lib/utils";

const BEAMS = [
  { left: "8%", duration: 5.2, delay: 0 },
  { left: "26%", duration: 6.4, delay: 1.4 },
  { left: "47%", duration: 4.6, delay: 0.8 },
  { left: "68%", duration: 6.0, delay: 2.2 },
  { left: "86%", duration: 5.0, delay: 0.4 },
];

/** Grid pattern with beams of light falling through it — used behind the final CTA. */
export function GridBeams({ className }: { className?: string }) {
  return (
    <div
      aria-hidden
      className={cn(
        "pointer-events-none absolute inset-0 overflow-hidden",
        className,
      )}
    >
      <div className="absolute inset-0 bg-grid-fight [mask-image:radial-gradient(ellipse_60%_60%_at_50%_45%,black_25%,transparent_78%)]" />
      {BEAMS.map((beam) => (
        <motion.div
          key={beam.left}
          className="absolute h-[38%] w-px bg-gradient-to-b from-transparent via-primary to-transparent"
          style={{ left: beam.left, top: 0 }}
          animate={{
            y: ["-110%", "300%"],
            opacity: [0, 1, 1, 0],
          }}
          transition={{
            duration: beam.duration,
            delay: beam.delay,
            repeat: Infinity,
            ease: "linear",
          }}
        />
      ))}
    </div>
  );
}
