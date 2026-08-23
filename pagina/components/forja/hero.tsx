import { motion, useScroll, useTransform } from "motion/react";
import { ArrowDown } from "lucide-react";
import { useRef } from "react";

const heroImg = "/images/forja/hero-gym.jpg";
import { Spotlight } from "@/components/aceternity/spotlight";
import { TextReveal } from "@/components/aceternity/text-effects";

export function Hero() {
  const ref = useRef<HTMLElement>(null);
  const { scrollYProgress } = useScroll({
    target: ref,
    offset: ["start start", "end start"],
  });

  const imageY = useTransform(scrollYProgress, [0, 1], ["0%", "22%"]);
  const imageScale = useTransform(scrollYProgress, [0, 1], [1.05, 1.22]);
  const contentY = useTransform(scrollYProgress, [0, 1], [0, -120]);
  const contentOpacity = useTransform(scrollYProgress, [0, 0.7], [1, 0]);

  return (
    <section id="topo" ref={ref} className="relative h-[100svh] overflow-hidden">
      <motion.div style={{ y: imageY, scale: imageScale }} className="absolute inset-0">
        <video
          autoPlay
          muted
          loop
          playsInline
          poster={heroImg}
          className="size-full object-cover"
        >
          <source src="/assets/forja/hero-video.mp4" type="video/mp4" />
          <img
            src={heroImg}
            alt="Atleta treinando agachamento em academia com iluminação dramática"
            width={1920}
            height={1088}
            className="size-full object-cover"
          />
        </video>
        <div className="absolute inset-0 bg-background/55" />
        <div className="absolute inset-0 bg-gradient-to-t from-background via-background/20 to-background/70" />
      </motion.div>

      <Spotlight className="absolute inset-0" size={700} strength={0.14}>
        <div className="bg-grid absolute inset-0 opacity-40 [mask-image:radial-gradient(ellipse_at_center,black,transparent_75%)]" />
      </Spotlight>

      <motion.div
        style={{ y: contentY, opacity: contentOpacity }}
        className="relative z-20 mx-auto flex h-full max-w-7xl flex-col justify-center px-5 lg:px-10"
      >
        <motion.p
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.1, duration: 0.7 }}
          className="mb-6 flex items-center gap-3 text-[0.7rem] font-semibold tracking-[0.4em] text-primary uppercase"
        >
          <span className="h-px w-12 bg-primary" />
          Academia Forja · desde 2009
        </motion.p>

        <h1 className="font-display text-[clamp(3.2rem,12vw,11rem)] leading-[0.82]">
          <span className="block">
            <TextReveal text="Ferro" />
          </span>
          <span className="block text-primary text-glow">
            <TextReveal text="não mente" delay={0.25} />
          </span>
        </h1>

        <motion.p
          initial={{ opacity: 0, y: 24 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.9, duration: 0.8 }}
          className="mt-8 max-w-xl text-base text-muted-foreground sm:text-lg"
        >
          Treino sério, método individual e uma estrutura feita para quem quer
          resultado de verdade. Sem atalho, sem enrolação.
        </motion.p>

        <motion.div
          initial={{ opacity: 0, y: 24 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 1.05, duration: 0.8 }}
          className="mt-10 flex flex-wrap items-center gap-4"
        >
          <MagneticButton href="#planos">Comece agora</MagneticButton>
          <a
            href="#modalidades"
            className="border border-border px-7 py-4 text-xs font-bold tracking-[0.2em] uppercase transition-colors hover:border-primary hover:text-primary"
          >
            Ver modalidades
          </a>
        </motion.div>
      </motion.div>

      <motion.div
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ delay: 1.4 }}
        className="absolute bottom-8 left-1/2 z-20 -translate-x-1/2"
      >
        <motion.div
          animate={{ y: [0, 10, 0] }}
          transition={{ duration: 1.8, repeat: Infinity, ease: "easeInOut" }}
          className="flex flex-col items-center gap-2 text-muted-foreground"
        >
          <span className="text-[0.6rem] tracking-[0.3em] uppercase">Role</span>
          <ArrowDown className="size-4" />
        </motion.div>
      </motion.div>
    </section>
  );
}

function MagneticButton({ href, children }: { href: string; children: string }) {
  return (
    <motion.a
      href={href}
      whileHover={{ scale: 1.06 }}
      whileTap={{ scale: 0.97 }}
      transition={{ type: "spring", stiffness: 400, damping: 18 }}
      className="relative overflow-hidden bg-primary px-8 py-4 text-xs font-bold tracking-[0.2em] text-primary-foreground uppercase"
      style={{ boxShadow: "var(--glow-primary)" }}
    >
      <span className="relative z-10">{children}</span>
      <motion.span
        aria-hidden
        className="absolute inset-0 z-0 bg-foreground/20"
        initial={{ x: "-100%" }}
        whileHover={{ x: "100%" }}
        transition={{ duration: 0.7 }}
      />
    </motion.a>
  );
}
