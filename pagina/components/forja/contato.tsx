import { motion, useScroll, useTransform } from "motion/react";
import { Dumbbell, Instagram, MapPin, Phone, Youtube } from "lucide-react";
import { useRef, useState, type FormEvent } from "react";
import { toast } from "sonner";

export function Contato() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({
    target: ref,
    offset: ["start end", "center center"],
  });
  const scale = useTransform(scrollYProgress, [0, 1], [0.75, 1]);
  const opacity = useTransform(scrollYProgress, [0, 0.6], [0.2, 1]);
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");

  const onSubmit = (event: FormEvent) => {
    event.preventDefault();
    toast.success("Recebemos seu contato!", {
      description: `${name || "Atleta"}, nosso time chama você no WhatsApp em minutos.`,
    });
    setName("");
    setPhone("");
  };

  return (
    <section
      id="contato"
      ref={ref}
      className="relative overflow-hidden border-t border-border py-24 lg:py-32"
    >
      <div className="bg-grid absolute inset-0 opacity-30 [mask-image:radial-gradient(ellipse_at_center,black,transparent_70%)]" />

      <div className="relative mx-auto max-w-7xl px-5 lg:px-10">
        <motion.h2
          style={{ scale, opacity }}
          className="font-display text-center text-[clamp(2.6rem,10vw,9rem)] leading-[0.85]"
        >
          Primeiro treino
          <span className="block text-primary text-glow">é por nossa conta</span>
        </motion.h2>

        <div className="mt-16 grid gap-10 lg:grid-cols-2">
          <form onSubmit={onSubmit} className="border border-border bg-surface p-8">
            <p className="text-xs font-semibold tracking-[0.3em] text-primary uppercase">
              Agende sua aula experimental
            </p>
            <div className="mt-6 space-y-4">
              <input
                value={name}
                onChange={(e) => setName(e.target.value)}
                required
                placeholder="Seu nome"
                className="w-full border border-input bg-background px-4 py-3 text-sm outline-none transition-colors focus:border-primary"
              />
              <input
                value={phone}
                onChange={(e) => setPhone(e.target.value)}
                required
                placeholder="WhatsApp"
                className="w-full border border-input bg-background px-4 py-3 text-sm outline-none transition-colors focus:border-primary"
              />
              <button
                type="submit"
                className="w-full bg-primary py-4 text-xs font-bold tracking-[0.2em] text-primary-foreground uppercase transition-transform hover:scale-[1.02]"
              >
                Quero treinar
              </button>
            </div>
          </form>

          <div className="flex flex-col justify-between gap-8">
            <div className="space-y-5">
              <InfoRow icon={<MapPin className="size-5 text-primary" />} title="Onde estamos">
                Rua das Oficinas, 480 — Vila Industrial, São Paulo/SP
              </InfoRow>
              <InfoRow icon={<Phone className="size-5 text-primary" />} title="Fale com a gente">
                (11) 4002-8922 · atendimento das 6h às 23h
              </InfoRow>
              <InfoRow icon={<Dumbbell className="size-5 text-primary" />} title="Funcionamento">
                Seg a sex 5h–24h · Sáb e dom 7h–18h
              </InfoRow>
            </div>

            <div className="flex gap-3">
              {[Instagram, Youtube].map((Icon, i) => (
                <a
                  key={i}
                  href="#contato"
                  aria-label="Rede social da academia"
                  className="border border-border p-3 transition-colors hover:border-primary hover:text-primary"
                >
                  <Icon className="size-5" />
                </a>
              ))}
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}

function InfoRow({
  icon,
  title,
  children,
}: {
  icon: React.ReactNode;
  title: string;
  children: React.ReactNode;
}) {
  return (
    <motion.div
      initial={{ opacity: 0, x: 30 }}
      whileInView={{ opacity: 1, x: 0 }}
      viewport={{ once: true }}
      transition={{ duration: 0.6 }}
      className="flex gap-4 border-b border-border pb-5"
    >
      <div className="mt-1">{icon}</div>
      <div>
        <p className="text-xs tracking-[0.2em] text-muted-foreground uppercase">{title}</p>
        <p className="mt-1 text-sm">{children}</p>
      </div>
    </motion.div>
  );
}

export function Footer() {
  return (
    <footer className="border-t border-border py-10">
      <div className="mx-auto flex max-w-7xl flex-col items-center justify-between gap-4 px-5 text-xs text-muted-foreground sm:flex-row lg:px-10">
        <span className="font-display text-lg text-foreground">
          Forja<span className="text-primary">.</span>
        </span>
        <p>© {new Date().getFullYear()} Academia Forja. Todos os direitos reservados.</p>
      </div>
    </footer>
  );
}
