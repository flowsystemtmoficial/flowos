import { motion } from "framer-motion";
import { Instagram, UserPlus } from "lucide-react";
import { Link } from "wouter";
import { Button } from "@/components/ui/button";
import { LandingImage } from "@/components/landing/LandingImage";
import { getPublicInstructorRegistrationPath } from "@/lib/ct-domain";

export type TriboInstructor = {
  name: string;
  specialty: string;
  bio: string;
  image?: string;
  instagram?: string;
};

interface TriboInstructorsProps {
  instructors: TriboInstructor[];
}

function InstructorCard({
  instructor,
  featured = false,
  index,
}: {
  instructor: TriboInstructor;
  featured?: boolean;
  index: number;
}) {
  return (
    <motion.div
      initial={{ opacity: 0, y: 30 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true }}
      transition={{ duration: 0.6, delay: index * 0.08 }}
      className={`group relative overflow-hidden rounded-xl border border-border/60 ${
        featured ? "md:col-span-2 md:row-span-2" : ""
      }`}
    >
      <div
        className={`relative overflow-hidden ${
          featured ? "aspect-[4/5] md:aspect-auto md:absolute md:inset-0" : "aspect-[4/5]"
        }`}
      >
        <LandingImage
          src={instructor.image}
          alt={instructor.name}
          loading="lazy"
          className="absolute inset-0 w-full h-full object-cover grayscale group-hover:grayscale-0 group-hover:scale-105 transition-all duration-700"
        />
        <div className="absolute inset-0 bg-gradient-to-t from-background via-background/40 to-transparent" />
      </div>
      <div className={`absolute inset-x-0 bottom-0 p-4 sm:p-6 ${featured ? "md:p-8" : ""}`}>
        <div className="text-[10px] sm:text-xs uppercase tracking-widest text-primary mb-1.5 sm:mb-2">
          {instructor.specialty}
        </div>
        <h3
          className={`font-display uppercase tracking-wider ${
            featured ? "text-2xl sm:text-3xl md:text-4xl" : "text-xl sm:text-2xl"
          }`}
        >
          {instructor.name}
        </h3>
        {instructor.bio ? (
          <p
            className={`mt-2 text-muted-foreground leading-relaxed ${
              featured ? "text-base max-w-lg" : "text-sm line-clamp-3"
            }`}
          >
            {instructor.bio}
          </p>
        ) : null}
        {instructor.instagram ? (
          <a
            href={instructor.instagram}
            aria-label={`Instagram de ${instructor.name}`}
            className="inline-flex items-center gap-2 mt-4 text-sm text-foreground hover:text-primary transition"
            target="_blank"
            rel="noopener noreferrer"
          >
            <Instagram className="w-4 h-4" /> Seguir
          </a>
        ) : null}
      </div>
    </motion.div>
  );
}

export function TriboInstructors({ instructors }: TriboInstructorsProps) {
  const [featured, ...rest] = instructors;

  return (
    <section id="mestres" className="relative py-16 sm:py-24 lg:py-32 scroll-mt-36 md:scroll-mt-28">
      <div className="container mx-auto px-4 sm:px-6">
        <div className="max-w-2xl mb-10 sm:mb-16">
          <span className="text-xs uppercase tracking-[0.3em] text-primary">Equipe</span>
          <h2 className="font-display text-4xl sm:text-5xl lg:text-7xl mt-3 uppercase leading-none">
            Os <span className="text-gradient-gold">Mestres</span>
          </h2>
          <p className="mt-4 sm:mt-6 text-muted-foreground text-base sm:text-lg">
            Quem guia a tribo no modalidades ativas — experiência, técnica e presença.
          </p>
        </div>

        {instructors.length === 0 ? (
          <div className="text-center py-16 rounded-2xl border border-dashed border-border/60 bg-card/20">
            <p className="text-muted-foreground mb-6">
              Em breve você conhecerá os mestres por aqui.
            </p>
            <Button asChild size="lg" className="gap-2 font-bold uppercase tracking-wider">
              <Link href={getPublicInstructorRegistrationPath()}>
                <UserPlus className="w-4 h-4" />
                Quero ser instrutor
              </Link>
            </Button>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 gap-4 sm:gap-6 auto-rows-fr">
            {featured ? <InstructorCard instructor={featured} featured index={0} /> : null}
            {rest.map((instructor, i) => (
              <InstructorCard
                key={instructor.name}
                instructor={instructor}
                index={featured ? i + 1 : i}
              />
            ))}
          </div>
        )}
      </div>
    </section>
  );
}
