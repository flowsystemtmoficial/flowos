import { motion } from "framer-motion";
import { CalendarDays, ScanFace, ShoppingBag } from "lucide-react";
import { Badge } from "@/components/ui/badge";

const betaFeatures = [
  {
    icon: CalendarDays,
    title: "Eventos",
    description:
      "Graduações, torneios e seminários. Inscrições online, check-in por QR, chaveamento eliminatório e fight cards.",
    highlights: ["Inscrições com PIX", "Check-in QR", "Chaveamento", "Pôsteres de luta"],
  },
  {
    icon: ShoppingBag,
    title: "Loja",
    description:
      "Venda kimonos, luvas e produtos do Unidade. Catálogo público, estoque, pedidos e checkout para visitantes.",
    highlights: ["Catálogo online", "Controle de estoque", "Checkout guest", "Retirada ou entrega"],
  },
  {
    icon: ScanFace,
    title: "Presença Facial",
    description:
      "Kiosk fullscreen na recepção. Reconhecimento facial para registrar presença sem fila nem caderninho.",
    highlights: ["Kiosk dedicado", "Face ID", "Gestão de presença", "Histórico por aluno"],
  },
];

export function BetaHighlights() {
  return (
    <section id="beta" className="relative py-24 md:py-32 overflow-hidden">
      <div
        className="absolute inset-0 -z-10 opacity-20 blur-3xl pointer-events-none"
        style={{
          background: "radial-gradient(circle at 50% 50%, var(--purple) 0%, transparent 70%)",
        }}
        aria-hidden
      />

      <div className="mx-auto max-w-7xl px-4 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5 }}
          className="mx-auto max-w-2xl text-center"
        >
          <Badge className="mb-4 border-0 bg-[var(--purple-soft)] text-[var(--purple)] text-xs uppercase tracking-wider">
            Beta — incluso no plano
          </Badge>
          <h2 className="text-3xl font-bold md:text-5xl">
            Funcionalidades <span className="text-[var(--purple)]">avançadas.</span>
          </h2>
          <p className="mt-4 text-muted-foreground md:text-lg">
            Já disponíveis para assinantes. Melhorias contínuas enquanto evoluímos.
          </p>
        </motion.div>

        <div className="mt-14 grid gap-6 md:grid-cols-3">
          {betaFeatures.map((f, i) => (
            <motion.div
              key={f.title}
              initial={{ opacity: 0, y: 24 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.5, delay: i * 0.08 }}
              className="relative overflow-hidden rounded-2xl border border-[var(--purple)]/20 card-surface p-8 transition-all hover:-translate-y-1 hover:border-[var(--purple)]/40"
            >
              <Badge className="absolute right-4 top-4 border-0 bg-[var(--purple-soft)] text-[var(--purple)] text-[10px] uppercase">
                Beta
              </Badge>
              <div className="mb-5 inline-flex h-12 w-12 items-center justify-center rounded-xl bg-[var(--purple-soft)] text-[var(--purple)]">
                <f.icon className="h-6 w-6" />
              </div>
              <h3 className="text-xl font-bold">{f.title}</h3>
              <p className="mt-3 text-sm leading-relaxed text-muted-foreground">{f.description}</p>
              <ul className="mt-5 flex flex-wrap gap-2">
                {f.highlights.map((h) => (
                  <li
                    key={h}
                    className="rounded-full border border-[var(--purple)]/20 bg-[var(--purple-soft)] px-3 py-1 text-[11px] font-medium text-[var(--purple)]"
                  >
                    {h}
                  </li>
                ))}
              </ul>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
