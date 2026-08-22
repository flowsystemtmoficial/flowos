import { useState } from "react";
import { motion, AnimatePresence } from "framer-motion";
import { Plus, Minus } from "lucide-react";

type FaqItem = {
  pergunta: string;
  resposta: string;
};

const faqs: FaqItem[] = [
  {
    pergunta: "Preciso pagar taxa de matrícula?",
    resposta:
      "Não cobramos taxa de matrícula. Você paga apenas a mensalidade do plano escolhido e um kit básico opcional de uniforme para as artes marciais.",
  },
  {
    pergunta: "Posso treinar musculação e artes marciais no mesmo dia?",
    resposta:
      "Sim. Os planos Fogo e Aço permitem acesso ilimitado à musculação e às aulas de Muay Thai e Jiu-Jitsu. Recomendamos conversar com o professor para organizar a periodização.",
  },
  {
    pergunta: "Tem fidelidade ou multa por cancelamento?",
    resposta:
      "Não há fidelidade. O cancelamento pode ser solicitado a qualquer momento, sem multa, respeitando o aviso prévio de 30 dias previsto no contrato.",
  },
  {
    pergunta: "Quais são os horários de funcionamento?",
    resposta:
      "A unidade funciona de segunda a sexta das 06h às 22h e aos sábados das 08h às 14h. Alunos dos planos Fogo e Aço têm acesso 24/7 com biometria.",
  },
  {
    pergunta: "As aulas de artes marciais são divididas por nível?",
    resposta:
      "Sim. Oferecemos turmas de iniciação, intermediário e avançado tanto para Muay Thai quanto para Jiu-Jitsu, além de aulas femininas e sparring técnico.",
  },
  {
    pergunta: "Tem estacionamento?",
    resposta:
      "Sim. O estacionamento é gratuito para alunos durante o período de treino, com vagas rotativas e acompanhamento de segurança.",
  },
];

export function Faq() {
  const [aberto, setAberto] = useState<number | null>(0);

  const toggle = (index: number) => {
    setAberto(aberto === index ? null : index);
  };

  return (
    <section id="faq" className="relative overflow-hidden bg-onyx py-28 md:py-36">
      <div className="pointer-events-none absolute inset-0 [background:radial-gradient(900px_circle_at_50%_100%,color-mix(in_oklab,var(--ember)_10%,transparent),transparent_65%)]" />

      <div className="relative mx-auto max-w-4xl px-6 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 40 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, amount: 0.4 }}
          transition={{ duration: 0.9, ease: [0.16, 1, 0.3, 1] }}
          className="text-center"
        >
          <span className="text-[10px] font-bold uppercase tracking-[0.35em] text-ember">
            Dúvidas
          </span>
          <h2 className="mt-4 font-display text-6xl uppercase leading-[0.9] md:text-8xl">
            Perguntas <span className="text-ember">frequentes</span>
          </h2>
          <p className="mx-auto mt-5 max-w-lg text-muted-foreground">
            Tudo o que você precisa saber antes de começar. Se restar alguma
            dúvida, fale com a gente no WhatsApp.
          </p>
        </motion.div>

        <div className="mt-16 space-y-4">
          {faqs.map((faq, index) => {
            const isOpen = aberto === index;

            return (
              <motion.div
                key={faq.pergunta}
                initial={{ opacity: 0, y: 40 }}
                whileInView={{ opacity: 1, y: 0 }}
                viewport={{ once: true, amount: 0.35 }}
                transition={{
                  duration: 0.8,
                  delay: index * 0.08,
                  ease: [0.16, 1, 0.3, 1],
                }}
                className="border border-border bg-coal/40 transition-colors hover:border-foreground/30"
              >
                <button
                  type="button"
                  onClick={() => toggle(index)}
                  className="flex w-full items-center justify-between gap-4 p-6 text-left md:p-8"
                  aria-expanded={isOpen}
                >
                  <span className="font-display text-xl uppercase leading-tight md:text-2xl">
                    {faq.pergunta}
                  </span>
                  <span
                    className={`shrink-0 rounded-full border p-2 transition-colors duration-300 ${
                      isOpen
                        ? "border-ember bg-ember text-foreground"
                        : "border-border bg-transparent text-muted-foreground"
                    }`}
                  >
                    {isOpen ? (
                      <Minus className="h-4 w-4" aria-hidden="true" />
                    ) : (
                      <Plus className="h-4 w-4" aria-hidden="true" />
                    )}
                  </span>
                </button>

                <AnimatePresence initial={false}>
                  {isOpen && (
                    <motion.div
                      initial={{ height: 0, opacity: 0 }}
                      animate={{ height: "auto", opacity: 1 }}
                      exit={{ height: 0, opacity: 0 }}
                      transition={{
                        height: { duration: 0.4, ease: [0.16, 1, 0.3, 1] },
                        opacity: { duration: 0.3 },
                      }}
                      className="overflow-hidden"
                    >
                      <div className="px-6 pb-6 text-muted-foreground md:px-8 md:pb-8">
                        {faq.resposta}
                      </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              </motion.div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
