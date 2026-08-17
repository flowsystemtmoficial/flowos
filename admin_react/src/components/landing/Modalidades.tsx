import { motion } from "framer-motion";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { buildModalitySectionTitle, MODALITY_SECTION_SUBTITLE } from "@/lib/landingModalities";
import { resolveModalityDisplay } from "@/lib/modalityPresets";
import { LandingImage } from "./LandingImage";
import mmaImg from "@/assets/landing/mma.jpg";
import bjjImg from "@/assets/landing/bjj.jpg";
import muayImg from "@/assets/landing/muaythai.jpg";
import boxeImg from "@/assets/landing/boxe.jpg";

interface ModalityItem {
  name: string;
  description: string;
  image?: string;
  icon?: string;
}

interface ModalidadesProps {
  data?:
    | ModalityItem[]
    | {
        title: string;
        subtitle?: string;
        items: ModalityItem[];
      };
}

export function Modalidades({ data }: ModalidadesProps) {
  const { token } = useAuth();

  const isObjectFormat = data && !Array.isArray(data) && "items" in data;
  const items = isObjectFormat
    ? (data as any).items
    : Array.isArray(data) && data.length > 0
      ? data
      : [
          {
            name: "MMA",
            description:
              "Mistura completa de striking e grappling. Treinos profissionais para amadores e atletas.",
            image: mmaImg,
          },
          {
            name: "Jiu-Jitsu",
            description:
              "Arte suave brasileira. Faixa branca à preta, com mestres certificados pela CBJJ.",
            image: bjjImg,
          },
          {
            name: "Muay Thai",
            description:
              "Arte das oito armas. Técnica tailandesa autêntica, condicionamento e clinch.",
            image: muayImg,
          },
          {
            name: "Boxe",
            description:
              "A nobre arte. Footwork, defesa e potência sob orientação de ex-competidores.",
            image: boxeImg,
          },
        ];

  const subtitle = MODALITY_SECTION_SUBTITLE;
  const title = buildModalitySectionTitle(items.length);

  return (
    <section id="modalidades" className="relative py-24 lg:py-32">
      <div className="container mx-auto px-6">
        <div className="max-w-2xl mb-16">
          <span className="text-xs uppercase tracking-[0.3em] text-primary">{subtitle}</span>
          <h2 className="font-display text-5xl lg:text-7xl mt-3 uppercase leading-none whitespace-pre-line">
            {title.includes("\n") ? (
              <>
                {title.split("\n")[0]}
                <br />
                <span className="text-gradient-gold">{title.split("\n")[1]}</span>
              </>
            ) : (
              title
            )}
          </h2>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-5">
          {items.map((m, i) => {
            const resolved = resolveModalityDisplay(m.name, m.description, m.image);
            return (
              <motion.article
                key={`${m.name}-${i}`}
                initial={{ opacity: 0, y: 40 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, margin: "-80px" }}
                transition={{ duration: 0.6, delay: i * 0.08 }}
                className="group relative aspect-[3/4] overflow-hidden rounded-lg border border-border/60 bg-card cursor-pointer"
              >
                <LandingImage
                  src={resolved.image}
                  alt={`Treino de ${m.name}`}
                  className="absolute inset-0 w-full h-full object-cover transition-transform duration-700 group-hover:scale-110"
                />
                <div className="absolute inset-0 bg-gradient-to-t from-background via-background/40 to-transparent" />
                <div className="absolute inset-0 ring-0 ring-primary/0 group-hover:ring-2 group-hover:ring-primary/50 transition-all duration-300" />

                <div className="absolute inset-x-0 bottom-0 p-6">
                  <h3 className="font-display text-3xl uppercase tracking-wider">{m.name}</h3>
                  <p className="mt-2 text-sm text-muted-foreground leading-relaxed line-clamp-2 group-hover:line-clamp-none transition-all">
                    {resolved.description}
                  </p>
                  <div className="mt-3 h-px w-10 bg-primary group-hover:w-24 transition-all duration-500" />
                </div>
              </motion.article>
            );
          })}
        </div>
      </div>
    </section>
  );
}
