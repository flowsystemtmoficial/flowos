import { useState } from "react";
import { AnimatePresence, motion } from "motion/react";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { toast } from "sonner";
import { Calendar } from "@/components/ui/calendar";
import { Input } from "@/components/ui/input";
import { Textarea } from "@/components/ui/textarea";
import { Label } from "@/components/ui/label";
import { Reveal } from "@/components/ui/reveal";
import { cn } from "@/lib/utils";
import { artists, styles, timeSlots } from "./studio-data";

const steps = ["Estilo", "Tatuador", "Data e hora", "Seus dados"];

type Booking = {
  style: string;
  artist: string;
  date: Date | undefined;
  time: string;
  name: string;
  email: string;
  phone: string;
  notes: string;
};

const initial: Booking = {
  style: "",
  artist: "",
  date: undefined,
  time: "",
  name: "",
  email: "",
  phone: "",
  notes: "",
};

export function BookingForm() {
  const [step, setStep] = useState(0);
  const [data, setData] = useState<Booking>(initial);
  const [error, setError] = useState("");

  const set = <K extends keyof Booking>(key: K, value: Booking[K]) => {
    setData((d) => ({ ...d, [key]: value }));
    setError("");
  };

  const validate = () => {
    if (step === 0 && !data.style) return "Escolha um estilo para continuar.";
    if (step === 1 && !data.artist) return "Escolha um tatuador.";
    if (step === 2 && (!data.date || !data.time)) return "Escolha data e horário.";
    if (step === 3) {
      if (data.name.trim().length < 3) return "Informe seu nome completo.";
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(data.email)) return "Informe um e-mail válido.";
      if (data.phone.replace(/\D/g, "").length < 10) return "Informe um telefone válido.";
    }
    return "";
  };

  const next = () => {
    const msg = validate();
    if (msg) {
      setError(msg);
      return;
    }
    if (step === steps.length - 1) {
      toast.success("Pedido de agendamento enviado", {
        description: `${data.name}, confirmamos por WhatsApp em até 24h.`,
      });
      setData(initial);
      setStep(0);
      return;
    }
    setStep((s) => s + 1);
  };

  const artistName = artists.find((a) => a.id === data.artist)?.name ?? "";
  const styleLabel = styles.find((s) => s.id === data.style)?.label ?? "";

  return (
    <section id="agendar" className="border-t border-border py-28">
      <div className="mx-auto max-w-3xl px-6">
        <Reveal>
          <p className="font-mono text-xs uppercase tracking-[0.4em] text-primary">
            03 — Agendamento
          </p>
          <h2 className="mt-4 text-4xl font-bold sm:text-5xl">Reserve sua sessão</h2>
        </Reveal>

        <div className="mt-10 border border-border bg-card">
          {/* progresso */}
          <div className="border-b border-border p-6">
            <div className="flex items-center justify-between gap-2">
              {steps.map((label, i) => (
                <div key={label} className="flex-1">
                  <p
                    className={cn(
                      "mb-2 font-mono text-[10px] uppercase tracking-[0.2em]",
                      i <= step ? "text-primary" : "text-muted-foreground",
                    )}
                  >
                    {String(i + 1).padStart(2, "0")}
                    <span className="hidden sm:inline"> {label}</span>
                  </p>
                  <div className="h-px w-full bg-border">
                    <motion.div
                      className="h-px bg-primary"
                      initial={false}
                      animate={{ scaleX: i <= step ? 1 : 0 }}
                      style={{ originX: 0 }}
                      transition={{ duration: 0.4 }}
                    />
                  </div>
                </div>
              ))}
            </div>
          </div>

          <div className="p-6 sm:p-8">
            <AnimatePresence mode="wait">
              <motion.div
                key={step}
                initial={{ opacity: 0, x: 24 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -24 }}
                transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
              >
                {step === 0 && (
                  <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
                    {styles.map((s) => (
                      <button
                        key={s.id}
                        type="button"
                        onClick={() => set("style", s.id)}
                        className={cn(
                          "border px-4 py-5 text-sm uppercase tracking-wide transition-colors",
                          data.style === s.id
                            ? "border-primary bg-primary/10 text-foreground"
                            : "border-border text-muted-foreground hover:border-primary/50 hover:text-foreground",
                        )}
                      >
                        {s.label}
                      </button>
                    ))}
                  </div>
                )}

                {step === 1 && (
                  <div className="grid gap-3 sm:grid-cols-3">
                    {artists.map((a) => (
                      <button
                        key={a.id}
                        type="button"
                        onClick={() => set("artist", a.id)}
                        className={cn(
                          "border p-4 text-left transition-colors",
                          data.artist === a.id
                            ? "border-primary bg-primary/10"
                            : "border-border hover:border-primary/50",
                        )}
                      >
                        <img
                          src={a.image}
                          alt={`Retrato de ${a.name}`}
                          width={800}
                          height={1000}
                          loading="lazy"
                          className="mb-3 h-32 w-full object-cover grayscale"
                        />
                        <span className="block text-sm font-semibold">{a.name}</span>
                        <span className="mt-1 block font-mono text-[10px] uppercase tracking-[0.15em] text-muted-foreground">
                          {a.style}
                        </span>
                      </button>
                    ))}
                  </div>
                )}

                {step === 2 && (
                  <div className="grid gap-8 md:grid-cols-[auto_1fr]">
                    <Calendar
                      mode="single"
                      locale={ptBR}
                      selected={data.date}
                      onSelect={(d) => set("date", d)}
                      disabled={{ before: new Date() }}
                      className="pointer-events-auto border border-border p-3"
                    />
                    <div>
                      <p className="mb-3 font-mono text-xs uppercase tracking-[0.25em] text-muted-foreground">
                        Horários
                      </p>
                      <div className="flex flex-wrap gap-2">
                        {timeSlots.map((t) => (
                          <button
                            key={t}
                            type="button"
                            onClick={() => set("time", t)}
                            className={cn(
                              "border px-4 py-2 text-sm transition-colors",
                              data.time === t
                                ? "border-primary bg-primary/10"
                                : "border-border text-muted-foreground hover:border-primary/50 hover:text-foreground",
                            )}
                          >
                            {t}
                          </button>
                        ))}
                      </div>
                    </div>
                  </div>
                )}

                {step === 3 && (
                  <div className="grid gap-5">
                    <div className="grid gap-2">
                      <Label htmlFor="name">Nome completo</Label>
                      <Input
                        id="name"
                        value={data.name}
                        onChange={(e) => set("name", e.target.value)}
                        placeholder="Como te chamamos?"
                      />
                    </div>
                    <div className="grid gap-5 sm:grid-cols-2">
                      <div className="grid gap-2">
                        <Label htmlFor="email">E-mail</Label>
                        <Input
                          id="email"
                          type="email"
                          value={data.email}
                          onChange={(e) => set("email", e.target.value)}
                          placeholder="voce@email.com"
                        />
                      </div>
                      <div className="grid gap-2">
                        <Label htmlFor="phone">WhatsApp</Label>
                        <Input
                          id="phone"
                          value={data.phone}
                          onChange={(e) => set("phone", e.target.value)}
                          placeholder="(85) 90000-0000"
                        />
                      </div>
                    </div>
                    <div className="grid gap-2">
                      <Label htmlFor="notes">Ideia da tattoo</Label>
                      <Textarea
                        id="notes"
                        rows={3}
                        value={data.notes}
                        onChange={(e) => set("notes", e.target.value)}
                        placeholder="Tamanho, local do corpo, referências..."
                      />
                    </div>

                    <div className="border border-border bg-secondary/40 p-4 text-sm text-muted-foreground">
                      <span className="font-mono text-[10px] uppercase tracking-[0.25em] text-primary">
                        Resumo
                      </span>
                      <p className="mt-2">
                        {styleLabel || "—"} · {artistName || "—"} ·{" "}
                        {data.date
                          ? format(data.date, "dd 'de' MMMM", { locale: ptBR })
                          : "—"}{" "}
                        às {data.time || "—"}
                      </p>
                    </div>
                  </div>
                )}
              </motion.div>
            </AnimatePresence>

            {error && <p className="mt-6 text-sm text-destructive">{error}</p>}

            <div className="mt-8 flex items-center justify-between gap-4">
              <button
                type="button"
                onClick={() => setStep((s) => Math.max(0, s - 1))}
                disabled={step === 0}
                className="text-sm uppercase tracking-[0.2em] text-muted-foreground transition-colors hover:text-foreground disabled:opacity-30"
              >
                Voltar
              </button>
              <button
                type="button"
                onClick={next}
                className="bg-primary px-7 py-3 text-sm font-semibold uppercase tracking-[0.2em] text-primary-foreground transition-transform duration-300 hover:-translate-y-0.5"
                style={{ boxShadow: "var(--shadow-blood)" }}
              >
                {step === steps.length - 1 ? "Confirmar pedido" : "Continuar"}
              </button>
            </div>
          </div>
        </div>

        <p className="mt-4 text-center text-xs text-muted-foreground">
          Demonstração visual — nenhum dado é armazenado.
        </p>
      </div>
    </section>
  );
}