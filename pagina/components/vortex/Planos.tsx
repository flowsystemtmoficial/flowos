import { motion } from "framer-motion";
import { Check } from "lucide-react";

type Plano = {
  nome: string;
  preco: string;
  periodo: string;
  resumo: string;
  itens: string[];
  destaque?: boolean;
  selo?: string;
};

const planos: Plano[] = [
  {
    nome: "Ferro",
    preco: "129",
    periodo: "/mês",
    resumo: "Musculação livre para quem treina no próprio ritmo.",
    itens: [
      "Acesso à sala de musculação",
      "Avaliação física trimestral",
      "Ficha de treino digital",
      "Horário comercial (06h–22h)",
    ],
  },
  {
    nome: "Fogo",
    preco: "199",
    periodo: "/mês",
    resumo: "Musculação + artes marciais, sem limites de horário.",
    itens: [
      "Tudo do plano Ferro",
      "Muay Thai e Jiu-Jitsu ilimitados",
      "Acesso 24/7 com biometria",
      "Periodização de força mensal",
      "Convite para 1 visitante/mês",
    ],
    destaque: true,
    selo: "Mais escolhido",
  },
  {
    nome: "Aço",
    preco: "349",
    periodo: "/mês",
    resumo: "Acompanhamento individual de alta performance.",
    itens: [
      "Tudo do plano Fogo",
      "8 sessões de personal por mês",
      "Sparring técnico com faixa-preta",
      "Protocolo nutricional e de recuperação",
      "Acesso à sauna e crioterapia",
    ],
  },
];

export function Planos() {
  return (
    <section id="planos" className="relative overflow-hidden bg-onyx py-28 md:py-36">
      <div className="pointer-events-none absolute inset-0 [background:radial-gradient(900px_circle_at_50%_0%,color-mix(in_oklab,var(--ember)_12%,transparent),transparent_65%)]" />

      <div className="relative mx-auto max-w-7xl px-6 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 40 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true, amount: 0.4 }}
          transition={{ duration: 0.9, ease: [0.16, 1, 0.3, 1] }}
          className="max-w-2xl"
        >
          <span className="text-[10px] font-bold uppercase tracking-[0.35em] text-ember">
            Planos
          </span>
          <h2 className="mt-4 font-display text-6xl uppercase leading-[0.9] md:text-8xl">
            Escolha seu <span className="text-ember">nível</span>
          </h2>
          <p className="mt-5 max-w-md text-muted-foreground">
            Sem taxa de matrícula. Sem fidelidade escondida. Cancele quando
            quiser — se conseguir parar.
          </p>
        </motion.div>

        <div className="mt-16 grid gap-6 md:grid-cols-3">
          {planos.map((plano, index) => (
            <motion.article
              key={plano.nome}
              initial={{ opacity: 0, y: 60 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, amount: 0.25 }}
              transition={{
                duration: 0.9,
                delay: index * 0.12,
                ease: [0.16, 1, 0.3, 1],
              }}
              whileHover={{ y: -8 }}
              className={`group relative flex flex-col overflow-hidden border p-8 transition-colors duration-500 ${
                plano.destaque
                  ? "border-ember bg-coal"
                  : "border-border bg-coal/40 hover:border-foreground/40"
              }`}
            >
              <div className="pointer-events-none absolute inset-0 opacity-0 transition-opacity duration-500 group-hover:opacity-100 [background:radial-gradient(500px_circle_at_50%_0%,color-mix(in_oklab,var(--ember)_18%,transparent),transparent_70%)]" />

              {plano.selo && (
                <span className="absolute right-0 top-0 bg-ember px-3 py-1 text-[10px] font-bold uppercase tracking-widest text-foreground">
                  {plano.selo}
                </span>
              )}

              <div className="relative">
                <h3 className="font-display text-4xl uppercase tracking-tight">
                  {plano.nome}
                </h3>
                <p className="mt-2 text-sm text-muted-foreground">{plano.resumo}</p>

                <div className="mt-8 flex items-end gap-1">
                  <span className="mb-2 text-sm text-muted-foreground">R$</span>
                  <span
                    className={`font-display text-7xl leading-none tabular-nums ${
                      plano.destaque ? "text-ember" : ""
                    }`}
                  >
                    {plano.preco}
                  </span>
                  <span className="mb-2 text-xs uppercase tracking-widest text-muted-foreground">
                    {plano.periodo}
                  </span>
                </div>

                <ul className="mt-8 space-y-3 border-t border-border pt-8">
                  {plano.itens.map((item) => (
                    <li key={item} className="flex items-start gap-3 text-sm">
                      <Check
                        className={`mt-0.5 h-4 w-4 shrink-0 ${
                          plano.destaque ? "text-ember" : "text-muted-foreground"
                        }`}
                        aria-hidden="true"
                      />
                      <span>{item}</span>
                    </li>
                  ))}
                </ul>
              </div>

              <a
                href="#matricula"
                className={`relative mt-10 block w-full py-3 text-center text-xs font-bold uppercase tracking-widest transition-colors ${
                  plano.destaque
                    ? "bg-ember text-foreground hover:bg-foreground hover:text-onyx"
                    : "bg-foreground text-onyx hover:bg-ember hover:text-foreground"
                }`}
              >
                Começar agora
              </a>
            </motion.article>
          ))}
        </div>
      </div>
    </section>
  );
}
