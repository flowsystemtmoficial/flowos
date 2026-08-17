import { motion } from "framer-motion";
import { Instagram, ArrowRight } from "lucide-react";
import { Link } from "wouter";
import { Button } from "@/components/ui/button";
import { LandingImage } from "./LandingImage";
import { TRIBO_SECTIONS } from "@/lib/triboRoutes";

interface ProfessoresProps {
  data?: Array<{
    name: string;
    specialty: string;
    bio: string;
    image?: string;
    instagram?: string;
  }>;
}

export function Professores({ data }: ProfessoresProps) {
  const items = data && Array.isArray(data) && data.length > 0 ? data : null;

  if (!items) {
    return null;
  }

  return (
    <section id="professores" className="relative py-24 lg:py-32">
      <div className="container mx-auto px-6">
        <div className="max-w-2xl mb-16">
          <span className="text-xs uppercase tracking-[0.3em] text-primary">Equipe</span>
          <h2 className="font-display text-5xl lg:text-7xl mt-3 uppercase leading-none">
            Quem treina <span className="text-gradient-gold">você</span>
          </h2>
          <p className="mt-6 text-muted-foreground text-lg">
            Mestres com currículo internacional, lutando ombro a ombro com você.
          </p>
          <Button
            asChild
            variant="outline"
            size="sm"
            className="mt-6 gap-2 font-bold uppercase tracking-wider text-xs"
          >
            <Link href={TRIBO_SECTIONS.mestres}>
              Ver todos os mestres
              <ArrowRight className="w-3.5 h-3.5" />
            </Link>
          </Button>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
          {items.map((c, i) => (
            <motion.div
              key={c.name}
              initial={{ opacity: 0, y: 30 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ duration: 0.6, delay: i * 0.1 }}
              className="group relative overflow-hidden rounded-lg border border-border/60"
            >
              <div className="relative aspect-[4/5] overflow-hidden">
                <LandingImage
                  src={c.image}
                  alt={c.name}
                  loading="lazy"
                  className="absolute inset-0 w-full h-full object-cover grayscale group-hover:grayscale-0 group-hover:scale-105 transition-all duration-700"
                />
                <div className="absolute inset-0 bg-gradient-to-t from-background via-background/30 to-transparent" />
              </div>
              <div className="absolute inset-x-0 bottom-0 p-6">
                <div className="text-xs uppercase tracking-widest text-primary mb-2">
                  {c.specialty}
                </div>
                <h3 className="font-display text-2xl uppercase tracking-wider">{c.name}</h3>
                <p className="mt-2 text-sm text-muted-foreground leading-relaxed">{c.bio}</p>
                {c.instagram ? (
                  <a
                    href={c.instagram}
                    aria-label={`Instagram de ${c.name}`}
                    className="inline-flex items-center gap-2 mt-4 text-sm text-foreground hover:text-primary transition"
                    target="_blank"
                    rel="noopener noreferrer"
                  >
                    <Instagram className="w-4 h-4" /> Seguir
                  </a>
                ) : null}
              </div>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
