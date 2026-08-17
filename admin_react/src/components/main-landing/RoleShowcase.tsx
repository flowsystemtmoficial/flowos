import { motion } from "framer-motion";
import { Crown, Dumbbell, GraduationCap, type LucideIcon } from "lucide-react";

type Role = {
  icon: LucideIcon;
  title: string;
  subtitle: string;
  features: string[];
  accent: string;
};

const roles: Role[] = [
  {
    icon: Crown,
    title: "Dono / Gestor",
    subtitle: "Controle total da operação",
    features: [
      "Dashboard com KPIs em tempo real",
      "Financeiro e inadimplentes",
      "Configurações do Unidade e domínio",
      "Onboarding guiado",
    ],
    accent: "text-primary",
  },
  {
    icon: Dumbbell,
    title: "Instrutor",
    subtitle: "Foco no modalidades ativas, não na planilha",
    features: [
      "Turmas atribuídas",
      "Horários e modalidades",
      "Gestão de presença",
      "Portal simplificado",
    ],
    accent: "text-[var(--info)]",
  },
  {
    icon: GraduationCap,
    title: "Aluno",
    subtitle: "Experiência profissional",
    features: ["Mensalidades e PIX", "Turmas e horários", "Inscrição em eventos", "PWA no celular"],
    accent: "text-[var(--success)]",
  },
];

export function RoleShowcase() {
  return (
    <section className="relative py-24 md:py-32">
      <div className="mx-auto max-w-7xl px-4 md:px-8">
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          whileInView={{ opacity: 1, y: 0 }}
          viewport={{ once: true }}
          transition={{ duration: 0.5 }}
          className="mx-auto max-w-2xl text-center"
        >
          <div className="mb-4 inline-block rounded-full bg-card/60 px-3 py-1 text-xs font-medium uppercase tracking-wider text-primary">
            Ecossistema
          </div>
          <h2 className="text-3xl font-bold md:text-5xl">
            Para cada <span className="text-gradient-primary">papel no modalidades ativas.</span>
          </h2>
          <p className="mt-4 text-muted-foreground md:text-lg">
            Um sistema, três portais — gestor, instrutor e aluno conectados.
          </p>
        </motion.div>

        <div className="mt-14 grid gap-6 md:grid-cols-3">
          {roles.map((role, i) => (
            <motion.div
              key={role.title}
              initial={{ opacity: 0, y: 24 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true, margin: "-60px" }}
              transition={{ duration: 0.5, delay: i * 0.08 }}
              className="group rounded-2xl card-surface p-8 transition-all hover:-translate-y-1"
            >
              <div
                className={`mb-5 inline-flex h-12 w-12 items-center justify-center rounded-full bg-primary-soft ${role.accent}`}
              >
                <role.icon className="h-6 w-6" />
              </div>
              <h3 className="text-xl font-bold">{role.title}</h3>
              <p className="mt-1 text-sm text-muted-foreground">{role.subtitle}</p>
              <ul className="mt-6 space-y-3">
                {role.features.map((f) => (
                  <li key={f} className="flex items-start gap-2 text-sm text-muted-foreground">
                    <span className="mt-1.5 h-1.5 w-1.5 flex-none rounded-full bg-primary" />
                    {f}
                  </li>
                ))}
              </ul>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
