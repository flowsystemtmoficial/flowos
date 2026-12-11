import { useRef } from "react";
import {
  motion,
  useMotionValue,
  useSpring,
  useTransform,
} from "framer-motion";
import { ArrowUpRight } from "lucide-react";
import { SectionHeading } from "@/components/honra/section-heading";
const modBjj = "/images/honra/mod-bjj.jpg";
const modMuaythai = "/images/honra/mod-muaythai.jpg";
const modBoxe = "/images/honra/mod-boxe.jpg";
const modMma = "/images/honra/mod-mma.jpg";

type Modality = {
  overline: string;
  title: string;
  kanji: string;
  image: string;
  description: string;
  tags: string[];
};

const MODALITIES: Modality[] = [
  {
    overline: "Arte suave",
    title: "Jiu-Jitsu",
    kanji: "柔",
    image: modBjj,
    description:
      "A arte de controlar e finalizar adversários maiores com técnica, alavanca e estratégia.",
    tags: ["Kimono", "No-Gi", "Competição"],
  },
  {
    overline: "A arte dos 8 membros",
    title: "Muay Thai",
    kanji: "拳",
    image: modMuaythai,
    description:
      "Striking tailandês com punhos, cotovelos, joelhos e canelas. Condicionamento brutal.",
    tags: ["Striking", "Clinch", "Sparring"],
  },
  {
    overline: "Nobre arte",
    title: "Boxe",
    kanji: "闘",
    image: modBoxe,
    description:
      "Fundamentos, footwork e potência. A base de mão de todo lutador completo.",
    tags: ["Fundamentos", "Footwork", "Sparring"],
  },
  {
    overline: "O jogo completo",
    title: "MMA",
    kanji: "総",
    image: modMma,
    description:
      "A síntese de todas as artes. Em pé, no clinch ou no chão — pronto para tudo.",
    tags: ["Em pé", "Grade", "Ground & Pound"],
  },
];

function TiltCard({ mod, index }: { mod: Modality; index: number }) {
  const ref = useRef<HTMLDivElement>(null);
  const mx = useMotionValue(0);
  const my = useMotionValue(0);
  const rotateX = useSpring(useTransform(my, [-0.5, 0.5], [7, -7]), {
    stiffness: 180,
    damping: 22,
  });
  const rotateY = useSpring(useTransform(mx, [-0.5, 0.5], [-7, 7]), {
    stiffness: 180,
    damping: 22,
  });

  const handleMove = (e: React.MouseEvent) => {
    const rect = ref.current?.getBoundingClientRect();
    if (!rect) return;
    mx.set((e.clientX - rect.left) / rect.width - 0.5);
    my.set((e.clientY - rect.top) / rect.height - 0.5);
  };

  const reset = () => {
    mx.set(0);
    my.set(0);
  };

  return (
    <motion.div
      initial={{ opacity: 0, y: 56 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, margin: "-60px" }}
      transition={{
        duration: 0.75,
        delay: index * 0.12,
        ease: [0.22, 1, 0.36, 1],
      }}
      style={{ perspective: 1200 }}
    >
      <motion.div
        ref={ref}
        onMouseMove={handleMove}
        onMouseLeave={reset}
        style={{ rotateX, rotateY, transformStyle: "preserve-3d" }}
        className="group relative h-[440px] overflow-hidden rounded-2xl border border-border bg-card transition-colors duration-500 hover:border-primary/40"
      >
        <img
          src={mod.image}
          alt={`Treino de ${mod.title} no HONRA CT`}
          loading="lazy"
          width={768}
          height={1024}
          className="absolute inset-0 h-full w-full object-cover transition-transform duration-700 ease-out group-hover:scale-110"
        />
        <div className="absolute inset-0 bg-gradient-to-t from-background via-background/35 to-transparent" />
        <div className="absolute inset-0 bg-primary/0 transition-colors duration-500 group-hover:bg-primary/10" />

        <span
          aria-hidden
          className="text-outline-primary absolute top-5 left-6 text-6xl font-bold opacity-70 select-none"
        >
          {mod.kanji}
        </span>

        <div className="absolute top-5 right-5 flex h-10 w-10 translate-y-2 items-center justify-center rounded-full border border-border bg-background/60 opacity-0 backdrop-blur transition-all duration-500 group-hover:translate-y-0 group-hover:opacity-100">
          <ArrowUpRight className="h-4 w-4 text-primary" />
        </div>

        <div
          className="absolute inset-x-0 bottom-0 p-6"
          style={{ transform: "translateZ(46px)" }}
        >
          <p className="text-[10px] font-semibold tracking-[0.3em] text-primary uppercase">
            {mod.overline}
          </p>
          <h3 className="mt-1.5 font-display text-3xl tracking-wide text-foreground uppercase">
            {mod.title}
          </h3>
          <p className="mt-2 max-w-[92%] translate-y-3 text-sm leading-relaxed text-muted-foreground opacity-0 transition-all duration-500 group-hover:translate-y-0 group-hover:opacity-100">
            {mod.description}
          </p>
          <div className="mt-4 flex flex-wrap gap-2">
            {mod.tags.map((tag) => (
              <span
                key={tag}
                className="rounded-full border border-border bg-background/60 px-3 py-1 text-[10px] font-medium tracking-[0.15em] text-foreground/75 uppercase backdrop-blur"
              >
                {tag}
              </span>
            ))}
          </div>
        </div>
      </motion.div>
    </motion.div>
  );
}

export function Modalities() {
  return (
    <section id="modalidades" className="relative py-24 md:py-36">
      <div className="mx-auto max-w-7xl px-5 md:px-8">
        <div className="flex flex-wrap items-end justify-between gap-6">
          <SectionHeading
            overline="Escolha sua luta"
            title="Quatro artes."
            highlight="Um propósito."
            description="Do iniciante ao competidor, cada modalidade tem metodologia própria, turmas por nível e professores especialistas."
          />
        </div>

        <div className="mt-14 grid gap-6 sm:grid-cols-2 xl:grid-cols-4">
          {MODALITIES.map((mod, i) => (
            <TiltCard key={mod.title} mod={mod} index={i} />
          ))}
        </div>
      </div>
    </section>
  );
}
