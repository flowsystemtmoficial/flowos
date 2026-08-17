import { motion } from "framer-motion";
import { Link } from "wouter";
import { Award, Heart, ArrowRight } from "lucide-react";
import { Button } from "@/components/ui/button";
import { TRIBO_SECTIONS } from "@/lib/triboRoutes";
import { LandingImage } from "./LandingImage";

interface PatrocinadoresLandingProps {
  data?: {
    title?: string;
    subtitle?: string;
  };
  sponsors?: Array<{
    _id: string;
    name: string;
    logoUrl?: string | null;
    website?: string;
  }>;
}

export function PatrocinadoresLanding({ data, sponsors = [] }: PatrocinadoresLandingProps) {
  if (sponsors.length === 0) return null;

  const title = data?.title ?? "Quem apoia";
  const subtitle = data?.subtitle ?? "Empresas e parceiros que acreditam no nosso projeto.";

  return (
    <section id="patrocinadores" className="relative py-24 lg:py-32 bg-background">
      <div className="container mx-auto px-6">
        <div className="max-w-2xl mb-12">
          <span className="text-xs uppercase tracking-[0.3em] text-primary flex items-center gap-2">
            <Award className="w-4 h-4" />
            Patrocinadores
          </span>
          <h2 className="font-display text-5xl lg:text-7xl mt-3 uppercase leading-none">
            {title.split(" ").slice(0, -1).join(" ")}{" "}
            <span className="text-gradient-gold">{title.split(" ").slice(-1)[0] ?? "nós"}.</span>
          </h2>
          {subtitle && <p className="text-muted-foreground mt-4 text-lg">{subtitle}</p>}
          <Button
            asChild
            variant="outline"
            size="sm"
            className="mt-6 gap-2 font-bold uppercase tracking-wider text-xs"
          >
            <Link href={TRIBO_SECTIONS.apoiadores}>
              Ver apoiadores
              <ArrowRight className="w-3.5 h-3.5" />
            </Link>
          </Button>
        </div>

        <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5 gap-6 mb-12">
          {sponsors.map((s, i) => {
            const inner = (
              <motion.div
                initial={{ opacity: 0, scale: 0.95 }}
                whileInView={{ opacity: 1, scale: 1 }}
                viewport={{ once: true }}
                transition={{ delay: i * 0.05 }}
                className="aspect-[4/3] rounded-lg border border-border/60 bg-card/40 p-4 flex items-center justify-center hover:border-primary/40 transition"
              >
                {s.logoUrl ? (
                  <LandingImage
                    src={s.logoUrl}
                    alt={s.name}
                    className="max-h-full max-w-full object-contain"
                  />
                ) : (
                  <span className="text-sm font-bold text-muted-foreground text-center">
                    {s.name}
                  </span>
                )}
              </motion.div>
            );

            if (s.website) {
              return (
                <a
                  key={s._id}
                  href={s.website}
                  target="_blank"
                  rel="noopener noreferrer"
                  title={s.name}
                >
                  {inner}
                </a>
              );
            }
            return (
              <div key={s._id} title={s.name}>
                {inner}
              </div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
