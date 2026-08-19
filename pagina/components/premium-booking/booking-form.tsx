"use client";

import { useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { toast } from "sonner";
import { Calendar } from "@/components/ui/calendar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Reveal } from "@/components/ui/reveal";
import { cn } from "@/lib/utils";

interface Service {
  id: string;
  name: string;
  description: string;
  priceCents: number;
  durationMinutes: number;
}

interface Professional {
  id: string;
  name: string;
  role: string;
  photo_url?: string | null;
}

interface BookingFormProps {
  organizationId: string;
  services: Service[];
  professionals: Professional[];
  businessType: 'barber' | 'tattoo';
}

const timeSlots = [
  "09:00",
  "10:00",
  "11:00",
  "13:00",
  "14:00",
  "15:00",
  "16:00",
  "17:00",
  "18:00",
];

export function BookingForm({ organizationId, services, professionals, businessType }: BookingFormProps) {
  const isBarber = businessType === "barber";
  const steps = [
    isBarber ? "Serviço" : "Estilo/Serviço",
    isBarber ? "Barbeiro" : "Tatuador",
    "Data e hora",
    "Seus dados"
  ];

  const [step, setStep] = useState(0);
  const [selectedService, setSelectedService] = useState<Service | null>(null);
  const [selectedProfessional, setSelectedProfessional] = useState<Professional | null>(null);
  const [selectedDate, setSelectedDate] = useState<Date | undefined>(undefined);
  const [selectedTime, setSelectedTime] = useState<string>("");
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [error, setError] = useState("");
  const [isSubmitting, setIsSubmitting] = useState(false);

  const defaultImages = isBarber
    ? [
        "/assets/barbearia/barber-1.jpg",
        "/assets/barbearia/barber-2.jpg",
        "/assets/barbearia/barber-3.jpg"
      ]
    : [
        "/assets/tatuagem/artist-1.jpg",
        "/assets/tatuagem/artist-2.jpg",
        "/assets/tatuagem/artist-3.jpg"
      ];

  const validate = () => {
    if (step === 0 && !selectedService) return "Escolha um serviço para continuar.";
    if (step === 1 && !selectedProfessional) return `Escolha um ${isBarber ? "barbeiro" : "tatuador"}.`;
    if (step === 2 && (!selectedDate || !selectedTime)) return "Escolha data e horário.";
    if (step === 3) {
      if (name.trim().length < 3) return "Informe seu nome completo.";
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return "Informe um e-mail válido.";
      if (phone.replace(/\D/g, "").length < 10) return "Informe um telefone válido com DDD.";
    }
    return "";
  };

  const handleNext = async () => {
    const msg = validate();
    if (msg) {
      setError(msg);
      return;
    }
    setError("");

    if (step === steps.length - 1) {
      await handleSubmit();
      return;
    }
    setStep((s) => s + 1);
  };

  const handleBack = () => {
    setError("");
    setStep((s) => s - 1);
  };

  const handleSubmit = async () => {
    setIsSubmitting(true);
    try {
      const formattedDate = selectedDate ? format(selectedDate, "yyyy-MM-dd") : "";
      
      const res = await fetch("/api/appointments", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          organizationId,
          customerName: name,
          service: selectedService?.name,
          barber: selectedProfessional?.name,
          date: formattedDate,
          time: selectedTime,
          email,
          phone
        }),
      });

      if (!res.ok) {
        throw new Error("Erro ao criar agendamento");
      }

      toast.success("Agendamento efetuado com sucesso!", {
        description: `${name}, confirmamos seu horário para ${formattedDate} às ${selectedTime}.`,
      });

      // Reset form
      setStep(0);
      setSelectedService(null);
      setSelectedProfessional(null);
      setSelectedDate(undefined);
      setSelectedTime("");
      setName("");
      setEmail("");
      setPhone("");
    } catch (e) {
      console.error(e);
      toast.error("Ocorreu um erro ao realizar seu agendamento. Tente novamente.");
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <section id="agendar" className="border-t border-border py-28 bg-background">
      <div className="mx-auto max-w-3xl px-6">
        <Reveal>
          <p className="font-mono text-xs uppercase tracking-[0.4em] text-primary">
            03 — Agendamento
          </p>
          <h2 className="mt-4 text-4xl font-bold sm:text-5xl text-white">Reserve sua sessão</h2>
        </Reveal>

        <div className="mt-10 border border-border bg-card">
          {/* Barra de Progresso */}
          <div className="border-b border-border p-6">
            <div className="flex items-center justify-between gap-2">
              {steps.map((label, i) => (
                <div key={label} className="flex-1">
                  <p
                    className={cn(
                      "mb-2 font-mono text-[10px] uppercase tracking-[0.2em]",
                      i <= step ? "text-primary font-bold" : "text-muted-foreground",
                    )}
                  >
                    {String(i + 1).padStart(2, "0")}
                    <span className="hidden sm:inline"> {label}</span>
                  </p>
                  <div className="h-px w-full bg-border relative">
                    {i <= step && (
                      <motion.div
                        className="absolute top-0 left-0 h-px bg-primary w-full"
                        initial={{ scaleX: 0 }}
                        animate={{ scaleX: 1 }}
                        style={{ originX: 0 }}
                        transition={{ duration: 0.4 }}
                      />
                    )}
                  </div>
                </div>
              ))}
            </div>
          </div>

          <div className="p-6 sm:p-8">
            {error && (
              <div className="mb-6 p-4 border border-red-500/30 bg-red-500/10 text-red-400 text-sm font-medium">
                {error}
              </div>
            )}

            <AnimatePresence mode="wait">
              <motion.div
                key={step}
                initial={{ opacity: 0, x: 24 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -24 }}
                transition={{ duration: 0.35, ease: [0.22, 1, 0.36, 1] }}
              >
                {/* Passo 1: Serviços */}
                {step === 0 && (
                  <div className="grid gap-3 sm:grid-cols-2">
                    {services.map((s) => (
                      <button
                        key={s.id}
                        type="button"
                        onClick={() => {
                          setSelectedService(s);
                          setError("");
                        }}
                        className={cn(
                          "border p-5 text-left transition-colors flex flex-col justify-between cursor-pointer rounded-lg",
                          selectedService?.id === s.id
                            ? "border-primary bg-primary/10 text-white"
                            : "border-border text-muted-foreground hover:border-primary/50 hover:text-white",
                        )}
                      >
                        <div>
                          <p className="font-semibold text-white uppercase text-sm tracking-wider">{s.name}</p>
                          <p className="text-xs mt-2 text-muted-foreground line-clamp-2">
                            {s.description || "Sem descrição disponível."}
                          </p>
                        </div>
                        <div className="mt-4 flex items-center justify-between border-t border-border/50 pt-3 w-full">
                          <span className="font-mono text-xs opacity-75">{s.durationMinutes || 30} min</span>
                          <span className="font-semibold text-primary">
                            R$ {((s.priceCents || 0) / 100).toFixed(2)}
                          </span>
                        </div>
                      </button>
                    ))}
                    {services.length === 0 && (
                      <p className="text-muted-foreground text-center col-span-2 py-6">
                        Nenhum serviço disponível.
                      </p>
                    )}
                  </div>
                )}

                {/* Passo 2: Profissionais */}
                {step === 1 && (
                  <div className="grid gap-3 sm:grid-cols-3">
                    {professionals.map((p, idx) => (
                      <button
                        key={p.id}
                        type="button"
                        onClick={() => {
                          setSelectedProfessional(p);
                          setError("");
                        }}
                        className={cn(
                          "group relative flex flex-col items-center border border-border bg-card p-6 text-center transition-colors cursor-pointer",
                          selectedProfessional?.id === p.id
                            ? "border-primary bg-primary/10"
                            : "hover:border-primary/50",
                        )}
                      >
                        <div className="relative mb-4 h-32 w-32 overflow-hidden rounded-full border border-border">
                          <img
                            src={p.photo_url || defaultImages[idx % defaultImages.length]}
                            alt={p.name}
                            className="h-full w-full object-cover grayscale transition-transform duration-500 group-hover:scale-105 group-hover:grayscale-0"
                          />
                        </div>
                        <p className="font-mono text-sm uppercase tracking-wider text-white">
                          {p.name}
                        </p>
                        <p className="mt-1 text-xs text-muted-foreground font-mono uppercase">
                          {p.role || (isBarber ? "Barbeiro" : "Tatuador")}
                        </p>
                      </button>
                    ))}
                    {professionals.length === 0 && (
                      <p className="text-muted-foreground text-center col-span-3 py-6">
                        Nenhum profissional disponível.
                      </p>
                    )}
                  </div>
                )}

                {/* Passo 3: Data e Hora */}
                {step === 2 && (
                  <div className="flex flex-col md:flex-row gap-6 items-start justify-center">
                    <div className="border border-border p-2 bg-black/20 rounded-md">
                      <Calendar
                        mode="single"
                        selected={selectedDate}
                        onSelect={(date) => {
                          setSelectedDate(date);
                          setError("");
                        }}
                        disabled={{ before: new Date() }}
                        locale={ptBR}
                      />
                    </div>
                    <div className="flex-1 w-full">
                      <p className="font-mono text-xs uppercase tracking-wider text-muted-foreground mb-4">
                        Horários Disponíveis:
                      </p>
                      <div className="grid grid-cols-3 gap-2">
                        {timeSlots.map((time) => (
                          <button
                            key={time}
                            type="button"
                            onClick={() => {
                              setSelectedTime(time);
                              setError("");
                            }}
                            className={cn(
                              "border py-3 text-center font-mono text-xs transition-colors cursor-pointer rounded",
                              selectedTime === time
                                ? "border-primary bg-primary/20 text-white font-bold"
                                : "border-border text-muted-foreground hover:border-primary/50 hover:text-white",
                            )}
                          >
                            {time}
                          </button>
                        ))}
                      </div>
                    </div>
                  </div>
                )}

                {/* Passo 4: Dados Pessoais */}
                {step === 3 && (
                  <div className="grid gap-6">
                    <div className="grid gap-2">
                      <Label htmlFor="name" className="text-white">Nome Completo</Label>
                      <Input
                        id="name"
                        type="text"
                        value={name}
                        onChange={(e) => setName(e.target.value)}
                        placeholder="Seu nome"
                        className="bg-black/20 text-white border-border focus:border-primary"
                        required
                      />
                    </div>

                    <div className="grid gap-2">
                      <Label htmlFor="email" className="text-white">E-mail</Label>
                      <Input
                        id="email"
                        type="email"
                        value={email}
                        onChange={(e) => setEmail(e.target.value)}
                        placeholder="seu@email.com"
                        className="bg-black/20 text-white border-border focus:border-primary"
                        required
                      />
                    </div>

                    <div className="grid gap-2">
                      <Label htmlFor="phone" className="text-white">Telefone (WhatsApp)</Label>
                      <Input
                        id="phone"
                        type="tel"
                        value={phone}
                        onChange={(e) => setPhone(e.target.value)}
                        placeholder="(00) 99999-9999"
                        className="bg-black/20 text-white border-border focus:border-primary"
                        required
                      />
                    </div>
                  </div>
                )}
              </motion.div>
            </AnimatePresence>

            {/* Ações / Botões de Navegação */}
            <div className="mt-8 flex justify-between border-t border-border/50 pt-6">
              {step > 0 ? (
                <button
                  type="button"
                  onClick={handleBack}
                  disabled={isSubmitting}
                  className="border border-border hover:border-primary/50 text-white px-6 py-3 text-xs uppercase tracking-widest transition-colors cursor-pointer"
                >
                  Voltar
                </button>
              ) : (
                <div />
              )}

              <button
                type="button"
                onClick={handleNext}
                disabled={isSubmitting}
                className="bg-primary hover:opacity-90 text-primary-foreground font-semibold px-8 py-3 text-xs uppercase tracking-widest transition-opacity cursor-pointer shadow-lg shadow-primary/20"
              >
                {isSubmitting
                  ? "Processando..."
                  : step === steps.length - 1
                  ? "Confirmar Agendamento"
                  : "Avançar"}
              </button>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
