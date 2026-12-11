import { motion } from "motion/react";

import { cn } from "@/lib/utils";

/**
 * Reveals a headline character by character with a blur-in effect.
 */
export function TextReveal({
  text,
  className,
  delay = 0,
  stagger = 0.03,
}: {
  text: string;
  className?: string;
  delay?: number;
  stagger?: number;
}) {
  const words = text.split(" ");
  let index = 0;

  return (
    <span className={cn("inline-block", className)}>
      {words.map((word, wordIndex) => (
        <span key={`${word}-${wordIndex}`} className="inline-block whitespace-nowrap">
          {word.split("").map((char) => {
            const i = index++;
            return (
              <motion.span
                key={`${char}-${i}`}
                className="inline-block will-change-transform"
                initial={{ opacity: 0, y: "0.6em", filter: "blur(12px)", rotateX: -60 }}
                animate={{ opacity: 1, y: 0, filter: "blur(0px)", rotateX: 0 }}
                transition={{
                  duration: 0.7,
                  delay: delay + i * stagger,
                  ease: [0.16, 1, 0.3, 1],
                }}
              >
                {char}
              </motion.span>
            );
          })}
          {wordIndex < words.length - 1 ? <span>&nbsp;</span> : null}
        </span>
      ))}
    </span>
  );
}

/**
 * Word-by-word fade used for paragraphs when scrolled into view.
 */
export function TextGenerate({
  text,
  className,
}: {
  text: string;
  className?: string;
}) {
  const words = text.split(" ");
  return (
    <span className={cn("inline-block", className)}>
      {words.map((word, i) => (
        <motion.span
          key={`${word}-${i}`}
          className="inline-block"
          initial={{ opacity: 0, filter: "blur(6px)" }}
          whileInView={{ opacity: 1, filter: "blur(0px)" }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.5, delay: i * 0.035 }}
        >
          {word}&nbsp;
        </motion.span>
      ))}
    </span>
  );
}

export function SectionTitle({
  kicker,
  title,
  className,
}: {
  kicker: string;
  title: string;
  className?: string;
}) {
  return (
    <div className={cn("max-w-3xl", className)}>
      <motion.p
        initial={{ opacity: 0, x: -16 }}
        whileInView={{ opacity: 1, x: 0 }}
        viewport={{ once: true }}
        transition={{ duration: 0.5 }}
        className="mb-4 flex items-center gap-3 text-xs font-semibold tracking-[0.35em] text-primary uppercase"
      >
        <span className="h-px w-10 bg-primary" />
        {kicker}
      </motion.p>
      <motion.h2
        initial={{ opacity: 0, y: 28 }}
        whileInView={{ opacity: 1, y: 0 }}
        viewport={{ once: true, margin: "-60px" }}
        transition={{ duration: 0.7, ease: [0.16, 1, 0.3, 1] }}
        className="font-display text-5xl leading-[0.95] whitespace-pre-line text-foreground sm:text-6xl lg:text-7xl"
      >
        {title}
      </motion.h2>
    </div>
  );
}
