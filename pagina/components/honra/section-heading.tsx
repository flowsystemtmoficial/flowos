import { motion } from "framer-motion";
import { cn } from "@/lib/utils";

export function SectionHeading({
  overline,
  title,
  highlight,
  description,
  align = "left",
}: {
  overline: string;
  title: string;
  highlight?: string;
  description?: string;
  align?: "left" | "center";
}) {
  const centered = align === "center";
  return (
    <div className={cn("max-w-3xl", centered && "mx-auto text-center")}>
      <motion.p
        initial={{ opacity: 0, y: 16 }}
        whileInView={{ opacity: 1, y: 0 }}
        viewport={{ once: true, margin: "-80px" }}
        transition={{ duration: 0.5 }}
        className={cn(
          "flex items-center gap-3 text-xs font-semibold tracking-[0.35em] text-primary uppercase",
          centered && "justify-center",
        )}
      >
        <span className="h-px w-8 bg-primary" />
        {overline}
        {centered && <span className="h-px w-8 bg-primary" />}
      </motion.p>
      <motion.h2
        initial={{ opacity: 0, y: 32 }}
        whileInView={{ opacity: 1, y: 0 }}
        viewport={{ once: true, margin: "-80px" }}
        transition={{ duration: 0.7, delay: 0.1, ease: [0.22, 1, 0.36, 1] }}
        className="mt-5 font-display text-4xl leading-[0.95] tracking-wide text-foreground uppercase md:text-6xl"
      >
        {title}{" "}
        {highlight && <span className="text-primary">{highlight}</span>}
      </motion.h2>
      {description && (
        <motion.p
          initial={{ opacity: 0, y: 24 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, margin: "-80px" }}
          transition={{ duration: 0.6, delay: 0.2 }}
          className={cn(
            "mt-5 text-base leading-relaxed text-muted-foreground md:text-lg",
            centered && "mx-auto",
          )}
        >
          {description}
        </motion.p>
      )}
    </div>
  );
}
