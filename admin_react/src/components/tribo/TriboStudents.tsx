import { motion } from "framer-motion";
import { Link } from "wouter";
import { Users, UserPlus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { getPublicRegistrationPath } from "@/lib/ct-domain";
import { FeaturedMosaic, MarqueeRow, type StudentPhoto } from "./shared/StudentPhotoWall";

interface TriboStudentsProps {
  students: StudentPhoto[];
  activeStudentCount: number;
}

function pluralizeLutadores(count: number): string {
  return count === 1 ? "lutador na tribo" : "lutadores na tribo";
}

export function TriboStudents({ students, activeStudentCount }: TriboStudentsProps) {
  const displayCount = activeStudentCount > 0 ? activeStudentCount : students.length;

  return (
    <section
      id="lutadores"
      className="relative py-16 sm:py-24 lg:py-32 overflow-hidden bg-gradient-to-b from-background via-card/30 to-background scroll-mt-36 md:scroll-mt-28"
    >
      <div
        className="pointer-events-none absolute inset-0 opacity-[0.04]"
        style={{
          backgroundImage:
            "radial-gradient(circle at 20% 50%, var(--primary) 0%, transparent 50%), radial-gradient(circle at 80% 50%, var(--primary) 0%, transparent 50%)",
        }}
      />

      <div className="container mx-auto px-4 sm:px-6 relative">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6 }}
          className="max-w-2xl mx-auto text-center mb-8 sm:mb-12 lg:mb-16"
        >
          <span className="text-xs uppercase tracking-[0.3em] text-primary">Quem treina</span>
          <h2 className="font-display text-4xl sm:text-5xl lg:text-7xl mt-3 uppercase leading-none">
            Os <span className="text-gradient-gold">Lutadores</span>
          </h2>
          {displayCount > 0 && (
            <div className="mt-4 sm:mt-6 inline-flex flex-wrap items-center justify-center gap-2 px-4 sm:px-5 py-2 sm:py-2.5 rounded-full border border-primary/30 bg-primary/5 max-w-full">
              <Users className="w-4 h-4 text-primary shrink-0" />
              <span className="text-xs sm:text-sm font-medium text-foreground/90 text-center">
                <span className="font-display text-base sm:text-lg text-primary">
                  {displayCount}
                </span>{" "}
                {pluralizeLutadores(displayCount)}
              </span>
            </div>
          )}
        </motion.div>

        {students.length === 0 ? (
          <div className="text-center py-16 rounded-2xl border border-dashed border-border/60 bg-card/20 max-w-xl mx-auto">
            <p className="text-muted-foreground mb-6">
              A tribo está crescendo. Seja um dos primeiros lutadores.
            </p>
            <Button asChild size="lg" className="gap-2 font-bold uppercase tracking-wider">
              <Link href={getPublicRegistrationPath()}>
                <UserPlus className="w-4 h-4" />
                Faça parte
              </Link>
            </Button>
          </div>
        ) : (
          <>
            <FeaturedMosaic
              students={students}
              className="max-w-4xl mx-auto mb-8 sm:mb-12 lg:mb-16"
            />
            <div className="space-y-3 sm:space-y-6 -mx-4 sm:-mx-6 sm:mx-0">
              <MarqueeRow students={students} size="md" />
              <MarqueeRow students={[...students].reverse()} reverse size="md" />
            </div>
            <div className="text-center mt-8 sm:mt-12">
              <Button
                asChild
                variant="outline"
                size="lg"
                className="w-full sm:w-auto gap-2 font-bold uppercase tracking-wider text-xs sm:text-sm"
              >
                <Link href={getPublicRegistrationPath()}>
                  <UserPlus className="w-4 h-4" />
                  Faça parte da tribo
                </Link>
              </Button>
            </div>
          </>
        )}
      </div>
    </section>
  );
}
