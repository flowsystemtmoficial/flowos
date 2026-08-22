import { SectionHeading } from "./section-heading";

const hours = [
  { day: "Terça a quinta", time: "09:00 — 20:00" },
  { day: "Sexta e sábado", time: "09:00 — 21:00" },
  { day: "Domingo e segunda", time: "Fechado" },
];

export function LocationSection() {
  return (
    <section id="local" className="border-t border-border/60">
      <div className="mx-auto grid max-w-6xl gap-12 px-6 py-24 md:grid-cols-2">
        <div>
          <SectionHeading
            eyebrow="Onde estamos"
            title="Rua Dragão do Mar, 412 — Praia de Iracema, Fortaleza"
            description="Entrada pela porta preta ao lado da cafeteria. Estacionamento conveniado na esquina."
          />
          <div className="mt-8 space-y-1 text-sm text-muted-foreground">
            <p>WhatsApp: (85) 99123-4567</p>
            <p>contato@navalha.studio</p>
          </div>
        </div>
        <dl className="space-y-4">
          {hours.map((item) => (
            <div
              key={item.day}
              className="flex items-baseline justify-between border-b border-border/60 pb-4"
            >
              <dt className="text-sm tracking-[0.15em] text-muted-foreground uppercase">
                {item.day}
              </dt>
              <dd className="font-display text-lg text-primary">{item.time}</dd>
            </div>
          ))}
        </dl>
      </div>
      <div className="border-t border-border/60 py-8 text-center text-xs tracking-[0.3em] text-muted-foreground uppercase">
        Navalha Barber Studio · Fortaleza
      </div>
    </section>
  );
}