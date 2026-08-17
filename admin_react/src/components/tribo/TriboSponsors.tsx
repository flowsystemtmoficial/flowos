import { motion } from "framer-motion";
import { Link } from "wouter";
import { Award, Heart } from "lucide-react";
import { Button } from "@/components/ui/button";
import { LandingImage } from "@/components/landing/LandingImage";
import { getPublicSponsorSignupPath } from "@/lib/ct-domain";

export type TriboSponsor = {
  _id: string;
  name: string;
  logoUrl?: string | null;
  website?: string;
  planName?: string;
};

interface TriboSponsorsProps {
  sponsors: TriboSponsor[];
}

function groupByPlan(sponsors: TriboSponsor[]): Map<string, TriboSponsor[]> {
  const groups = new Map<string, TriboSponsor[]>();
  for (const sponsor of sponsors) {
    const key = sponsor.planName?.trim() || "Parceiros";
    const list = groups.get(key) ?? [];
    list.push(sponsor);
    groups.set(key, list);
  }
  return groups;
}

function SponsorLogo({ sponsor, index }: { sponsor: TriboSponsor; index: number }) {
  const inner = (
    <motion.div
      initial={{ opacity: 0, scale: 0.95 }}
      whileInView={{ opacity: 1, scale: 1 }}
      viewport={{ once: true }}
      transition={{ delay: index * 0.05 }}
      className="aspect-[4/3] rounded-lg border border-border/60 bg-card/40 p-3 sm:p-4 flex items-center justify-center hover:border-primary/50 hover:shadow-[0_0_30px_rgba(249,115,22,0.15)] transition-all duration-300"
    >
      {sponsor.logoUrl ? (
        <LandingImage
          src={sponsor.logoUrl}
          alt={sponsor.name}
          className="max-h-full max-w-full object-contain"
        />
      ) : (
        <span className="text-sm font-bold text-muted-foreground text-center">{sponsor.name}</span>
      )}
    </motion.div>
  );

  if (sponsor.website) {
    return (
      <a href={sponsor.website} target="_blank" rel="noopener noreferrer" title={sponsor.name}>
        {inner}
      </a>
    );
  }
  return <div title={sponsor.name}>{inner}</div>;
}

export function TriboSponsors({ sponsors }: TriboSponsorsProps) {
  const groups = groupByPlan(sponsors);

  return (
    <section
      id="apoiadores"
      className="relative py-16 sm:py-24 lg:py-32 scroll-mt-36 md:scroll-mt-28"
    >
      <div className="container mx-auto px-4 sm:px-6">
        <div className="max-w-2xl mb-8 sm:mb-12">
          <span className="text-xs uppercase tracking-[0.3em] text-primary flex items-center gap-2">
            <Award className="w-4 h-4" />
            Patrocinadores
          </span>
          <h2 className="font-display text-4xl sm:text-5xl lg:text-7xl mt-3 uppercase leading-none">
            Quem <span className="text-gradient-gold">Apoia</span>
          </h2>
          <p className="text-muted-foreground mt-3 sm:mt-4 text-base sm:text-lg">
            Empresas e parceiros que acreditam no nosso projeto.
          </p>
        </div>

        {sponsors.length === 0 ? (
          <div className="text-center py-16 rounded-2xl border border-dashed border-border/60 bg-card/20">
            <p className="text-muted-foreground">Nenhum patrocinador cadastrado no momento.</p>
          </div>
        ) : (
          <>
            {[...groups.entries()].map(([planName, planSponsors]) => (
              <div key={planName} className="mb-12 last:mb-0">
                <h3 className="text-xs font-bold uppercase tracking-[0.25em] text-muted-foreground mb-6 flex items-center gap-2">
                  <span className="h-px flex-1 bg-border/60" />
                  {planName}
                  <span className="h-px flex-1 bg-border/60" />
                </h3>
                <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-5 gap-3 sm:gap-6">
                  {planSponsors.map((s, i) => (
                    <SponsorLogo key={s._id} sponsor={s} index={i} />
                  ))}
                </div>
              </div>
            ))}
          </>
        )}
      </div>
    </section>
  );
}
