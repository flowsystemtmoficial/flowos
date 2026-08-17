import { motion } from "framer-motion";
import { Link } from "wouter";
import { ArrowRight, Users } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  FeaturedMosaic,
  MarqueeRow,
  type StudentPhoto,
} from "@/components/tribo/shared/StudentPhotoWall";
import { TRIBO_PUBLIC_PATH } from "@/lib/triboRoutes";

interface ComunidadeProps {
  students: StudentPhoto[];
}

function pluralizeLutadores(count: number): string {
  return count === 1 ? "lutador na nossa família" : "lutadores na nossa família";
}

export function Comunidade({ students }: ComunidadeProps) {
  if (!students || students.length === 0) return null;

  const showMosaic = students.length <= 20;

  return (
    <section
      id="comunidade"
      className="relative py-24 lg:py-32 overflow-hidden bg-gradient-to-b from-background via-card/30 to-background"
    >
      <div
        className="pointer-events-none absolute inset-0 opacity-[0.03]"
        style={{
          backgroundImage:
            "radial-gradient(circle at 20% 50%, var(--primary) 0%, transparent 50%), radial-gradient(circle at 80% 50%, var(--primary) 0%, transparent 50%)",
        }}
      />

      <div className="container mx-auto px-6 relative">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.6 }}
          className="max-w-2xl mx-auto text-center mb-12 lg:mb-16"
        >
          <span className="text-xs uppercase tracking-[0.3em] text-primary">Quem faz parte</span>
          <h2 className="font-display text-5xl lg:text-7xl mt-3 uppercase leading-none">
            Nossa <span className="text-gradient-gold">Tribo</span>
          </h2>
          <div className="mt-6 inline-flex items-center gap-2 px-5 py-2.5 rounded-full border border-primary/30 bg-primary/5">
            <Users className="w-4 h-4 text-primary" />
            <span className="text-sm font-medium text-foreground/90">
              <span className="font-display text-lg text-primary">{students.length}</span>{" "}
              {pluralizeLutadores(students.length)}
            </span>
          </div>
        </motion.div>

        {showMosaic && (
          <div className="mb-12 lg:mb-16">
            <FeaturedMosaic students={students} className="max-w-3xl mx-auto" />
          </div>
        )}

        <div className="space-y-4 sm:space-y-6 -mx-6 sm:mx-0">
          <MarqueeRow students={students} size={showMosaic ? "sm" : "md"} />
          <MarqueeRow students={[...students].reverse()} reverse size={showMosaic ? "sm" : "md"} />
        </div>

        <div className="text-center mt-12">
          <Button
            asChild
            size="lg"
            variant="outline"
            className="gap-2 font-bold uppercase tracking-wider"
          >
            <Link href={TRIBO_PUBLIC_PATH}>
              Conheça a tribo completa
              <ArrowRight className="w-4 h-4" />
            </Link>
          </Button>
        </div>
      </div>
    </section>
  );
}
