import { AnimatePresence, motion } from "motion/react";
import { CalendarDays, Clock, MessageCircle, Users } from "lucide-react";
import { useMemo, useRef, useState, type FormEvent } from "react";
import { toast } from "sonner";

import { SectionTitle } from "@/components/aceternity/text-effects";
import { cn } from "@/lib/utils";
import { buildLeadMessage, leadSchema, openWhatsapp } from "@/lib/whatsapp";

type Turma = {
  id: string;
  modality: string;
  name: string;
  days: string;
  time: string;
  coach: string;
  spots: number;
  level: "Iniciante" | "Intermediário" | "Avançado" | "Todos os níveis";
};

const modalities = ["Todas", "Musculação", "Cross Training", "Boxe & Muay Thai", "Indoor Cycle"];

const turmas: Turma[] = [
  {
    id: "musc-manha",
    modality: "Musculação",
    name: "Força Matinal",
    days: "Seg · Qua · Sex",
    time: "06h00 — 07h30",
    coach: "Rafael Duarte",
    spots: 8,
    level: "Todos os níveis",
  },
  {
    id: "musc-noite",
    modality: "Musculação",
    name: "Hipertrofia Noturna",
    days: "Seg a Sex",
    time: "19h00 — 21h00",
    coach: "Camila Reis",
    spots: 5,
    level: "Intermediário",
  },
  {
    id: "cross-6",
    modality: "Cross Training",
    name: "WOD Sunrise",
    days: "Seg · Qua · Sex",
    time: "06h30 — 07h30",
    coach: "Léo Martins",
    spots: 4,
    level: "Todos os níveis",
  },
  {
    id: "cross-19",
    modality: "Cross Training",
    name: "Engine Class",
    days: "Ter · Qui",
    time: "19h30 — 20h30",
    coach: "Léo Martins",
    spots: 2,
    level: "Avançado",
  },
  {
    id: "boxe-18",
    modality: "Boxe & Muay Thai",
    name: "Fundamentos de Boxe",
    days: "Seg · Qua",
    time: "18h00 — 19h00",
    coach: "Iron Souza",
    spots: 10,
    level: "Iniciante",
  },
  {
    id: "boxe-20",
    modality: "Boxe & Muay Thai",
    name: "Sparring Controlado",
    days: "Ter · Qui",
    time: "20h00 — 21h30",
    coach: "Iron Souza",
    spots: 3,
    level: "Avançado",
  },
  {
    id: "cycle-7",
    modality: "Indoor Cycle",
    name: "Power Watts",
    days: "Ter · Qui",
    time: "07h00 — 07h45",
    coach: "Bia Nogueira",
    spots: 6,
    level: "Todos os níveis",
  },
  {
    id: "cycle-19",
    modality: "Indoor Cycle",
    name: "Ride Night",
    days: "Seg · Qua · Sex",
    time: "19h15 — 20h00",
    coach: "Bia Nogueira",
    spots: 9,
    level: "Todos os níveis",
  },
  {
    id: "sabado",
    modality: "Cross Training",
    name: "Team WOD de Sábado",
    days: "Sábado",
    time: "09h00 — 10h30",
    coach: "Time Forja",
    spots: 12,
    level: "Todos os níveis",
  },
];

export function Horarios() {
  const [filter, setFilter] = useState("Todas");
  const [selected, setSelected] = useState<Turma | null>(null);
  const formRef = useRef<HTMLDivElement>(null);

  const visible = useMemo(
    () => (filter === "Todas" ? turmas : turmas.filter((t) => t.modality === filter)),
    [filter],
  );

  const pick = (turma: Turma) => {
    setSelected(turma);
    formRef.current?.scrollIntoView({ behavior: "smooth", block: "center" });
  };

  return (
    <section id="horarios" className="relative py-24 lg:py-32">
      <div className="bg-grid absolute inset-0 opacity-20 [mask-image:radial-gradient(ellipse_at_top,black,transparent_75%)]" />

      <div className="relative mx-auto max-w-7xl px-5 lg:px-10">
        <div className="flex flex-col gap-8 lg:flex-row lg:items-end lg:justify-between">
          <SectionTitle kicker="Grade da semana" title={"Escolha o horário\ne garanta a vaga"} />
          <p className="max-w-sm text-sm text-muted-foreground">
            Turmas pequenas, coach fixo e vagas limitadas. Filtre pela modalidade, escolha o horário
            e a inscrição vai direto para o nosso WhatsApp.
          </p>
        </div>

        {/* Filtros */}
        <div className="mt-12 flex flex-wrap gap-2">
          {modalities.map((modality) => {
            const active = filter === modality;
            return (
              <button
                key={modality}
                type="button"
                onClick={() => setFilter(modality)}
                className={cn(
                  "relative overflow-hidden border px-5 py-2.5 text-xs font-bold tracking-[0.15em] uppercase transition-colors",
                  active
                    ? "border-primary text-primary-foreground"
                    : "border-border text-muted-foreground hover:border-primary hover:text-foreground",
                )}
              >
                {active ? (
                  <motion.span
                    layoutId="horarios-filter-pill"
                    className="absolute inset-0 bg-primary"
                    transition={{ type: "spring", stiffness: 420, damping: 34 }}
                  />
                ) : null}
                <span className="relative z-10">{modality}</span>
              </button>
            );
          })}
        </div>

        {/* Grade */}
        <motion.div layout className="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          <AnimatePresence mode="popLayout">
            {visible.map((turma, i) => {
              const active = selected?.id === turma.id;
              return (
                <motion.button
                  key={turma.id}
                  type="button"
                  layout
                  onClick={() => pick(turma)}
                  initial={{ opacity: 0, y: 40, scale: 0.96 }}
                  animate={{ opacity: 1, y: 0, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.94 }}
                  transition={{
                    duration: 0.5,
                    delay: i * 0.04,
                    ease: [0.16, 1, 0.3, 1],
                  }}
                  whileHover={{ y: -6 }}
                  className={cn(
                    "group relative overflow-hidden border p-6 text-left transition-colors",
                    active
                      ? "border-primary bg-surface-strong"
                      : "border-border bg-surface hover:border-primary/60",
                  )}
                  style={{ boxShadow: active ? "var(--glow-primary)" : "none" }}
                >
                  <span className="absolute inset-x-0 top-0 h-px w-full origin-left scale-x-0 bg-primary transition-transform duration-500 group-hover:scale-x-100" />

                  <span className="text-[0.6rem] font-bold tracking-[0.25em] text-primary uppercase">
                    {turma.modality}
                  </span>
                  <h3 className="mt-2 font-display text-2xl leading-tight">{turma.name}</h3>

                  <div className="mt-5 space-y-2 text-sm text-muted-foreground">
                    <p className="flex items-center gap-2">
                      <CalendarDays className="size-4 text-primary" /> {turma.days}
                    </p>
                    <p className="flex items-center gap-2">
                      <Clock className="size-4 text-primary" /> {turma.time}
                    </p>
                    <p className="flex items-center gap-2">
                      <Users className="size-4 text-primary" /> {turma.spots} vagas · {turma.level}
                    </p>
                  </div>

                  <span className="mt-6 inline-flex items-center gap-2 text-xs font-bold tracking-[0.2em] uppercase">
                    {active ? "Turma selecionada" : "Inscrever-se"}
                    <span aria-hidden className="text-primary">
                      →
                    </span>
                  </span>
                  <span className="mt-2 block text-xs text-muted-foreground">
                    Coach {turma.coach}
                  </span>
                </motion.button>
              );
            })}
          </AnimatePresence>
        </motion.div>

        <div ref={formRef} className="mt-14">
          <InscricaoForm selected={selected} />
        </div>
      </div>
    </section>
  );
}

function InscricaoForm({ selected }: { selected: Turma | null }) {
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [note, setNote] = useState("");
  const [errors, setErrors] = useState<Record<string, string>>({});

  const onSubmit = (event: FormEvent) => {
    event.preventDefault();
    const parsed = leadSchema.safeParse({
      name,
      phone,
      interest: selected
        ? `${selected.modality} — ${selected.name} (${selected.days}, ${selected.time}) com ${selected.coach}`
        : "Ainda escolhendo a turma",
      message: note,
    });

    if (!parsed.success) {
      const fieldErrors: Record<string, string> = {};
      for (const issue of parsed.error.issues) {
        const key = String(issue.path[0]);
        if (!fieldErrors[key]) fieldErrors[key] = issue.message;
      }
      setErrors(fieldErrors);
      toast.error("Confira os dados antes de enviar.");
      return;
    }

    setErrors({});
    openWhatsapp(buildLeadMessage(parsed.data));
    toast.success("Abrindo o WhatsApp...", {
      description: "É só apertar enviar que já respondemos com a confirmação da vaga.",
    });
  };

  return (
    <motion.form
      onSubmit={onSubmit}
      initial={{ opacity: 0, y: 50 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, margin: "-80px" }}
      transition={{ duration: 0.7, ease: [0.16, 1, 0.3, 1] }}
      className="border border-border bg-surface p-8 lg:p-10"
    >
      <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
        <p className="text-xs font-semibold tracking-[0.3em] text-primary uppercase">
          Inscrição na turma
        </p>
        <AnimatePresence mode="wait">
          <motion.p
            key={selected?.id ?? "none"}
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={{ duration: 0.25 }}
            className="text-sm text-muted-foreground"
          >
            {selected ? (
              <>
                <span className="text-foreground">{selected.name}</span> · {selected.days} ·{" "}
                {selected.time}
              </>
            ) : (
              "Selecione uma turma acima (ou envie assim mesmo)"
            )}
          </motion.p>
        </AnimatePresence>
      </div>

      <div className="mt-6 grid gap-4 md:grid-cols-3">
        <Field label="Nome" error={errors["name"]}>
          <input
            value={name}
            onChange={(e) => setName(e.target.value)}
            maxLength={80}
            placeholder="Seu nome"
            className="w-full border border-input bg-background px-4 py-3 text-sm outline-none transition-colors focus:border-primary"
          />
        </Field>
        <Field label="WhatsApp" error={errors["phone"]}>
          <input
            value={phone}
            onChange={(e) => setPhone(e.target.value)}
            maxLength={20}
            inputMode="tel"
            placeholder="(11) 99999-0000"
            className="w-full border border-input bg-background px-4 py-3 text-sm outline-none transition-colors focus:border-primary"
          />
        </Field>
        <Field label="Observação (opcional)" error={errors["message"]}>
          <input
            value={note}
            onChange={(e) => setNote(e.target.value)}
            maxLength={500}
            placeholder="Ex: sou iniciante"
            className="w-full border border-input bg-background px-4 py-3 text-sm outline-none transition-colors focus:border-primary"
          />
        </Field>
      </div>

      <motion.button
        type="submit"
        whileHover={{ scale: 1.02 }}
        whileTap={{ scale: 0.98 }}
        className="mt-6 inline-flex w-full items-center justify-center gap-2 bg-primary py-4 text-xs font-bold tracking-[0.2em] text-primary-foreground uppercase sm:w-auto sm:px-10"
        style={{ boxShadow: "var(--glow-primary)" }}
      >
        <MessageCircle className="size-4" />
        Enviar inscrição no WhatsApp
      </motion.button>
      <p className="mt-3 text-xs text-muted-foreground">
        Resposta automática na hora com a confirmação da vaga e o que levar no primeiro treino.
      </p>
    </motion.form>
  );
}

function Field({
  label,
  error,
  children,
}: {
  label: string;
  error?: string;
  children: React.ReactNode;
}) {
  return (
    <label className="block">
      <span className="text-[0.6rem] font-bold tracking-[0.25em] text-muted-foreground uppercase">
        {label}
      </span>
      <div className="mt-2">{children}</div>
      {error ? <span className="mt-1 block text-xs text-destructive">{error}</span> : null}
    </label>
  );
}
