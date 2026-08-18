import { motion } from "motion/react";
import { barbers } from "./data";
import { SectionHeading } from "./section-heading";
import { Card3D } from "@/components/ui/aceternity/card-3d";

export function BarbersSection() {
  return (
    <section id="equipe" className="mx-auto max-w-6xl px-6 py-24">
      <SectionHeading
        eyebrow="Equipe"
        title="Escolha quem cuida do seu corte"
        description="Três cadeiras, três mãos com assinatura própria."
      />
      <div className="mt-14 grid gap-8 md:grid-cols-3">
        {barbers.map((barber, index) => (
          <motion.div
            key={barber.id}
            initial={{ opacity: 0, y: 30 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, margin: "-60px" }}
            transition={{ duration: 0.55, delay: index * 0.1 }}
          >
            <Card3D>
              <div className="overflow-hidden rounded-md border border-border/70 bg-card">
                <img
                  src={barber.image}
                  alt={`Retrato de ${barber.name}, ${barber.role}`}
                  width={768}
                  height={960}
                  loading="lazy"
                  className="aspect-[4/5] w-full object-cover"
                />
                <div className="p-6">
                  <p className="text-xs tracking-[0.3em] text-primary uppercase">{barber.role}</p>
                  <h3 className="mt-2 font-display text-xl">{barber.name}</h3>
                  <p className="mt-2 text-sm text-muted-foreground">{barber.specialty}</p>
                </div>
              </div>
            </Card3D>
          </motion.div>
        ))}
      </div>
    </section>
  );
}