import { useEffect, useState } from "react";
import { motion } from "framer-motion";
import { ChevronDown, Shield, Users, Heart } from "lucide-react";
import { LandingImage } from "@/components/landing/LandingImage";
import { PublicHeroEnter } from "@/components/public/PublicHeroEnter";
import { cn } from "@/lib/utils";
import type { StudentPhoto } from "./shared/StudentPhotoWall";

export type TriboStats = {
  activeStudentCount: number;
  visibleInstructorCount: number;
  visibleSponsorCount: number;
};

type InstructorPreview = {
  name: string;
  image?: string;
};

interface TriboHeroProps {
  ctName: string;
  primaryColor?: string;
  stats: TriboStats;
  instructors?: InstructorPreview[];
  students?: StudentPhoto[];
}

function useCountUp(target: number, duration = 1200) {
  const [value, setValue] = useState(0);

  useEffect(() => {
    if (target <= 0) {
      setValue(0);
      return;
    }
    const start = performance.now();
    let frame: number;

    const tick = (now: number) => {
      const progress = Math.min((now - start) / duration, 1);
      const eased = 1 - Math.pow(1 - progress, 3);
      setValue(Math.round(target * eased));
      if (progress < 1) frame = requestAnimationFrame(tick);
    };

    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, [target, duration]);

  return value;
}

function buildCollagePhotos(
  instructors: InstructorPreview[] = [],
  students: StudentPhoto[] = [],
): string[] {
  const instructorPhotos = instructors
    .map((i) => i.image)
    .filter((url): url is string => Boolean(url));
  const studentPhotos = students.map((s) => s.avatarUrl);
  const mixed = [...instructorPhotos, ...studentPhotos];
  if (mixed.length === 0) return [];
  const result: string[] = [];
  while (result.length < 24) {
    result.push(...mixed);
  }
  return result.slice(0, 24);
}

export function TriboHero({
  ctName,
  primaryColor,
  stats,
  instructors = [],
  students = [],
}: TriboHeroProps) {
  const collage = buildCollagePhotos(instructors, students);
  const studentCount = useCountUp(stats.activeStudentCount);
  const instructorCount = useCountUp(stats.visibleInstructorCount);
  const sponsorCount = useCountUp(stats.visibleSponsorCount);
  const glowColor = primaryColor ?? "hsl(var(--primary))";

  return (
    <section className="relative min-h-[100svh] sm:min-h-[90vh] flex flex-col justify-end overflow-hidden">
      {collage.length > 0 && (
        <div className="absolute inset-0 grid grid-cols-3 sm:grid-cols-4 md:grid-cols-6 opacity-30">
          {collage.map((src, i) => (
            <div key={`${src}-${i}`} className="relative aspect-square overflow-hidden">
              <LandingImage
                src={src}
                alt=""
                className="absolute inset-0 w-full h-full object-cover scale-110 blur-sm"
              />
            </div>
          ))}
        </div>
      )}

      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background: `radial-gradient(ellipse 80% 60% at 50% 100%, ${glowColor}22 0%, transparent 70%)`,
        }}
      />
      <div className="absolute inset-0 bg-gradient-to-t from-background via-background/95 to-background/50 sm:via-background/90 sm:to-background/40" />

      <div className="container mx-auto px-4 sm:px-6 pb-24 sm:pb-16 pt-24 sm:pt-32 relative z-10">
        <PublicHeroEnter>
          <span className="text-[10px] sm:text-xs uppercase tracking-[0.2em] sm:tracking-[0.35em] text-primary">
            Comunidade
          </span>
          <h1 className="font-display text-[2.35rem] leading-[0.95] sm:text-5xl md:text-6xl lg:text-8xl mt-3 sm:mt-4 uppercase">
            A Tribo <span className="text-gradient-gold block sm:inline break-words">{ctName}</span>
          </h1>
          <p className="mt-4 sm:mt-6 max-w-2xl text-sm sm:text-lg text-muted-foreground leading-relaxed">
            Instrutores, lutadores e quem acredita no nosso projeto — unidos pelo modalidades
            ativas.
          </p>
        </PublicHeroEnter>

        <motion.div
          initial={{ opacity: 0, y: 24 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.4, duration: 0.6 }}
          className="mt-8 sm:mt-10 grid grid-cols-3 gap-2 sm:flex sm:flex-wrap sm:gap-4"
        >
          <StatPill
            icon={Users}
            value={studentCount}
            suffix="+"
            label={studentCount === 1 ? "lutador" : "lutadores"}
          />
          <StatPill
            icon={Shield}
            value={instructorCount}
            label={instructorCount === 1 ? "gestor" : "mestres"}
          />
          <StatPill
            icon={Heart}
            value={sponsorCount}
            label={sponsorCount === 1 ? "apoiador" : "apoiadores"}
          />
        </motion.div>
      </div>

      <motion.a
        href="#mestres"
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ delay: 0.8 }}
        className="absolute bottom-5 sm:bottom-8 left-1/2 -translate-x-1/2 flex flex-col items-center gap-1.5 sm:gap-2 text-muted-foreground hover:text-primary transition-colors"
        aria-label="Rolar para conhecer a tribo"
      >
        <span className="text-[10px] uppercase tracking-[0.3em]">Explorar</span>
        <ChevronDown className="w-5 h-5 animate-bounce" />
      </motion.a>
    </section>
  );
}

function StatPill({
  icon: Icon,
  value,
  suffix = "",
  label,
}: {
  icon: typeof Users;
  value: number;
  suffix?: string;
  label: string;
}) {
  return (
    <div
      className={cn(
        "flex flex-col items-center justify-center gap-0.5 sm:gap-1 rounded-2xl sm:rounded-full",
        "border border-primary/25 bg-card/50 sm:bg-card/40 backdrop-blur-sm",
        "px-2 py-2.5 sm:flex-row sm:gap-3 sm:px-5 sm:py-3 min-w-0 text-center sm:text-left",
      )}
    >
      <Icon className="w-3.5 h-3.5 sm:w-4 sm:h-4 text-primary shrink-0" />
      <span className="font-display text-lg sm:text-2xl text-primary tabular-nums leading-none">
        {value}
        {suffix}
      </span>
      <span className="text-[10px] sm:text-sm text-muted-foreground leading-tight">{label}</span>
    </div>
  );
}
