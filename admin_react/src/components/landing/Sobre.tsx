import { motion } from "framer-motion";
import { Trophy, Dumbbell, Users, ShieldCheck, Star, Target, Zap, Heart } from "lucide-react";
import { LandingImage } from "./LandingImage";
import galleryImg from "@/assets/landing/gallery1.jpg";

const iconMap: Record<string, any> = {
  Trophy,
  Dumbbell,
  Users,
  ShieldCheck,
  Star,
  Target,
  Zap,
  Heart,
};

const defaultFeatures = [
  {
    icon: Trophy,
    title: "Metodologia campeã",
    desc: "Programa estruturado com base em equipes que formam campeões mundiais.",
  },
  {
    icon: Dumbbell,
    title: "Estrutura completa",
    desc: "Modalidades Ativas profissional, ringue, octógono, sala de força e vestiários.",
  },
  {
    icon: Users,
    title: "Turmas reduzidas",
    desc: "Acompanhamento individual com correção técnica em cada treino.",
  },
  {
    icon: ShieldCheck,
    title: "Ambiente seguro",
    desc: "Zero tolerância à toxicidade. Respeito é a primeira lição.",
  },
];

interface SobreProps {
  data?: {
    title: string;
    subtitle?: string;
    description: string;
    image?: string;
    badgeYear?: string;
    badgeLabel?: string;
    features?: Array<{
      title: string;
      description: string;
      icon?: string;
    }>;
  };
}

export function Sobre({ data }: SobreProps) {
  const title = data?.title || "Mais que uma academia.\nUma irmandade.";
  const subtitle = data?.subtitle || "Sobre o Unidade";
  const description =
    data?.description ||
    "Desde 2013, o Unidade Vanguarda transforma vidas pelo combate. Aqui não existe atalho — só treino duro, técnica refinada e a disciplina que atravessa o modalidades ativas e entra na sua vida.";
  const badgeYear = data?.badgeYear || "2013";
  const badgeLabel = data?.badgeLabel || "Forjando atletas";

  const displayFeatures =
    data?.features && Array.isArray(data.features) && data.features.length > 0
      ? data.features.map((f) => ({
          icon: iconMap[f.icon || "Trophy"] || Trophy,
          title: f.title,
          desc: f.description,
        }))
      : defaultFeatures;

  return (
    <section id="sobre" className="relative py-24 lg:py-32 bg-card/40">
      <div className="container mx-auto px-6 grid lg:grid-cols-2 gap-16 items-center">
        <motion.div
          initial={{ opacity: 0, x: -30 }}
          whileInView={{ opacity: 1, x: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.7 }}
          className="relative"
        >
          <div className="relative aspect-[4/5] overflow-hidden rounded-lg shadow-elegant">
            <LandingImage
              src={data?.image}
              fallback={galleryImg}
              alt="Sobre o Unidade"
              loading="lazy"
              className="absolute inset-0 w-full h-full object-cover"
            />
          </div>
          <div className="absolute -bottom-8 -right-4 lg:-right-12 bg-background border border-primary/40 px-8 py-6 rounded-lg shadow-glow">
            <div className="font-display text-5xl text-gradient-gold leading-none">{badgeYear}</div>
            <div className="mt-2 text-xs uppercase tracking-widest text-muted-foreground">
              {badgeLabel}
            </div>
          </div>
        </motion.div>

        <div>
          <span className="text-xs uppercase tracking-[0.3em] text-primary">{subtitle}</span>
          <h2 className="font-display text-5xl lg:text-6xl mt-3 uppercase leading-none whitespace-pre-line">
            {title}
          </h2>
          <p className="mt-6 text-muted-foreground text-lg leading-relaxed">{description}</p>

          <div className="mt-10 grid sm:grid-cols-2 gap-5">
            {displayFeatures.map((f, i) => (
              <motion.div
                key={i}
                initial={{ opacity: 0, y: 20 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true }}
                transition={{ duration: 0.5, delay: i * 0.08 }}
                className="p-5 rounded-lg border border-border/60 bg-background/40 hover:border-primary/40 transition"
              >
                <f.icon className="w-6 h-6 text-primary" />
                <h3 className="mt-3 font-display text-xl uppercase tracking-wider">{f.title}</h3>
                <p className="mt-2 text-sm text-muted-foreground leading-relaxed">{f.desc}</p>
              </motion.div>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
