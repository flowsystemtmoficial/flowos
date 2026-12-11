import { motion } from "motion/react";
import { testimonials } from "./data";
import { SectionHeading } from "./section-heading";

export function TestimonialsSection() {
  return (
    <section className="mx-auto max-w-6xl px-6 py-24">
      <SectionHeading eyebrow="Depoimentos" title="Quem senta na cadeira, volta" />
      <div className="mt-14 grid gap-5 md:grid-cols-3">
        {testimonials.map((item, index) => (
          <motion.figure
            key={item.name}
            initial={{ opacity: 0, y: 30 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, margin: "-60px" }}
            transition={{ duration: 0.55, delay: index * 0.12 }}
            className="rounded-md border border-border/70 bg-card/60 p-6"
          >
            <p className="font-display text-3xl text-primary/60">&ldquo;</p>
            <blockquote className="text-sm leading-relaxed text-muted-foreground">
              {item.text}
            </blockquote>
            <figcaption className="mt-6">
              <p className="font-display text-base">{item.name}</p>
              <p className="text-xs tracking-[0.2em] text-muted-foreground uppercase">
                {item.since}
              </p>
            </figcaption>
          </motion.figure>
        ))}
      </div>
    </section>
  );
}