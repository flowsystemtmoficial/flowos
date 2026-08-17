import { motion } from "framer-motion";
import { ArrowRight, Wand2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useLocation } from "wouter";

export function LPCreator() {
  const [, setLocation] = useLocation();
  return (
    <section className="relative py-24 md:py-32 overflow-hidden bg-background">
      {/* Background Glow */}
      <div
        className="absolute inset-0 -z-10 opacity-30 blur-3xl pointer-events-none"
        style={{
          background: "radial-gradient(circle at 70% 50%, var(--primary) 0%, transparent 70%)",
        }}
        aria-hidden
      />

      {/* Tablet Image - Positioned on the RIGHT side */}
      <div className="absolute -right-[15%] top-[10%] w-[130%] max-w-[1200px] rotate-[-10deg] opacity-60 pointer-events-none lg:w-[85%]">
        <img src="/tablet.svg" alt="" className="w-full h-auto rounded-[3rem] shadow-2xl" />
        {/* Subtle overlay to help text readability */}
        <div className="absolute inset-0 bg-gradient-to-r from-background via-background/20 to-transparent" />
      </div>

      <div className="relative z-10 mx-auto max-w-7xl px-4 md:px-8">
        <div className="flex flex-col items-start">
          <motion.div
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, margin: "-80px" }}
            transition={{ duration: 0.6 }}
            className="max-w-2xl text-left"
          >
            <div className="mb-4 inline-flex items-center gap-2 rounded-full border border-primary/10 bg-primary-soft px-3 py-1 text-xs font-bold uppercase tracking-wider text-primary">
              <Wand2 className="h-3.5 w-3.5" />
              LP Creator
            </div>
            <h2 className="text-3xl font-bold leading-tight md:text-5xl uppercase">
              Seu Unidade online e <span className="text-gradient-primary">vendendo</span> em 5
              minutos.
            </h2>
            <p className="mt-5 text-muted-foreground md:text-lg">
              Cansado de ter um Instagram como site? O FitFlow cria, hospeda e publica uma site
              premium do seu Unidade — com horários, modalidades, fotos e botão de matrícula
              integrado.
            </p>

            <div className="mt-8 grid gap-4 sm:grid-cols-2 justify-items-start">
              {[
                "Domínio próprio",
                "Botão de matrícula",
                "Galeria e professores",
                "Horários e modalidades",
                "Eventos e patrocinadores",
                "SEO otimizado",
              ].map((b) => (
                <div
                  key={b}
                  className="flex items-center gap-3 rounded-xl px-4 py-3 text-sm font-medium w-full"
                >
                  <span className="h-2 w-2 rounded-full bg-primary shadow-glow" />
                  {b}
                </div>
              ))}
            </div>

            <Button
              size="lg"
              className="mt-8 bg-primary text-black hover:bg-primary-hover btn-glow group h-12 border-0 px-7 font-bold rounded-xl"
              onClick={() => setLocation("/login")}
            >
              Criar minha página agora
              <ArrowRight className="ml-2 h-4 w-4 transition-transform group-hover:translate-x-1" />
            </Button>
          </motion.div>
        </div>
      </div>
    </section>
  );
}
