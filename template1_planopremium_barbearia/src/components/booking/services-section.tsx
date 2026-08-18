import { motion } from "motion/react";
import { services } from "./data";
import { SectionHeading } from "./section-heading";
import { MovingBorderCard } from "@/components/ui/aceternity/moving-border";

export function ServicesSection() {
  return (
    <section id="servicos" className="mx-auto max-w-6xl px-6 py-24">
      <SectionHeading
        eyebrow="Serviços"
        title="Preços claros, tempo respeitado"
        description="Cada serviço tem duração real reservada na agenda — sem espera e sem fila."
      />
      <div className="mt-14 grid gap-5 md:grid-cols-2 lg:grid-cols-3">
        {services.map((service, index) => (
          <motion.div
            key={service.id}
            initial={{ opacity: 0, y: 28 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, margin: "-60px" }}
            transition={{ duration: 0.5, delay: index * 0.06 }}
          >
            <MovingBorderCard className="h-full">
              <div className="flex h-full flex-col">
                <div className="flex items-baseline justify-between gap-4">
                  <h3 className="font-display text-xl">{service.name}</h3>
                  <span className="font-display text-lg text-primary">{service.price}</span>
                </div>
                <p className="mt-3 flex-1 text-sm leading-relaxed text-muted-foreground">
                  {service.description}
                </p>
                <p className="mt-6 text-xs tracking-[0.25em] text-muted-foreground uppercase">
                  {service.duration}
                </p>
              </div>
            </MovingBorderCard>
          </motion.div>
        ))}
      </div>
    </section>
  );
}