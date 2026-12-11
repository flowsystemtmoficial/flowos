import { useRef } from "react";
import { motion, useScroll, useTransform } from "framer-motion";
import { Spotlight } from "@/components/ui/spotlight";

const line1 = ["Forjado", "no"];
const reveal = {
  hidden: { y: "110%" },
  show: (i: number) => ({
    y: "0%",
    transition: { duration: 1, delay: 0.25 + i * 0.12, ease: [0.16, 1, 0.3, 1] as const },
  }),
};

export function Hero() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start start", "end start"] });
  const y = useTransform(scrollYProgress, [0, 1], ["0%", "22%"]);
  const imageY = useTransform(scrollYProgress, [0, 1], ["0%", "12%"]);
  const opacity = useTransform(scrollYProgress, [0, 0.85], [1, 0]);

  return (
    <section
      id="topo"
      ref={ref}
      className="relative flex h-screen flex-col items-center justify-center overflow-hidden"
    >
      <motion.div style={{ y: imageY }} className="absolute inset-0 -top-[6%] h-[112%]">
        <video
          autoPlay
          muted
          loop
          playsInline
          poster="/images/vortex/hero.jpg"
          className="h-full w-full object-cover opacity-40 grayscale"
        >
          <source src="/assets/vortex/hero-video.mp4" type="video/mp4" />
          <img
            src="/images/vortex/hero.jpg"
            alt="Atleta preparando a barra em uma academia escura sob um facho de luz"
            width={1920}
            height={1088}
            className="h-full w-full object-cover"
          />
        </video>
      </motion.div>

      <div className="absolute inset-0 bg-[radial-gradient(circle_at_center,var(--coal)_0%,transparent_70%)] opacity-60" />
      <div className="absolute inset-0 bg-gradient-to-t from-onyx via-onyx/40 to-onyx/70" />
      <Spotlight fill="var(--ember)" />

      <motion.div style={{ y, opacity }} className="relative z-10 px-4 text-center">
        <h1 className="mb-4 font-display text-[16vw] uppercase leading-[0.8] tracking-tight md:text-[12vw]">
          <span className="block overflow-hidden">
            <motion.span
              className="inline-flex gap-[0.25em]"
              initial="hidden"
              animate="show"
            >
              {line1.map((word, i) => (
                <motion.span key={word} custom={i} variants={reveal} className="inline-block">
                  {word}
                </motion.span>
              ))}
            </motion.span>
          </span>
          <span className="block overflow-hidden">
            <motion.span
              custom={2}
              variants={reveal}
              initial="hidden"
              animate="show"
              className="inline-block text-outline"
            >
              Ferro
            </motion.span>
          </span>
        </h1>

        <motion.p
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.9, delay: 0.9, ease: [0.16, 1, 0.3, 1] }}
          className="mx-auto max-w-md text-sm font-medium text-muted-foreground md:text-base"
        >
          Santuário de treinamento híbrido que une biomecânica de elite à sabedoria ancestral do
          combate.
        </motion.p>
      </motion.div>

      <motion.div
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ duration: 1, delay: 1.3 }}
        style={{ opacity }}
        className="absolute bottom-10 left-1/2 z-10 flex -translate-x-1/2 flex-col items-center gap-4"
      >
        <motion.div
          animate={{ scaleY: [0.3, 1, 0.3], originY: 0 }}
          transition={{ duration: 2.4, repeat: Infinity, ease: "easeInOut" }}
          className="h-20 w-px bg-gradient-to-b from-ember to-transparent"
        />
        <span className="text-[10px] uppercase tracking-[0.3em] text-muted-foreground">
          Role para subir
        </span>
      </motion.div>
    </section>
  );
}
