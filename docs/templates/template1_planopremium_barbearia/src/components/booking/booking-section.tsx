import { useState } from "react";
import { motion, AnimatePresence } from "motion/react";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import { z } from "zod";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { CalendarIcon, Check } from "lucide-react";
import { toast } from "sonner";

import { barbers, bookedSlots, services, timeSlots } from "./data";
import { SectionHeading } from "./section-heading";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Calendar } from "@/components/ui/calendar";
import { Input } from "@/components/ui/input";
import { Textarea } from "@/components/ui/textarea";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import {
  Form,
  FormControl,
  FormField,
  FormItem,
  FormLabel,
  FormMessage,
} from "@/components/ui/form";

const schema = z.object({
  serviceId: z.string().min(1, "Escolha um serviço"),
  barberId: z.string().min(1, "Escolha um barbeiro"),
  date: z.date({ required_error: "Escolha uma data" }),
  time: z.string().min(1, "Escolha um horário"),
  name: z.string().min(3, "Informe seu nome completo"),
  phone: z.string().min(10, "Informe um telefone válido"),
  notes: z.string().max(280, "Máximo de 280 caracteres").optional(),
});

type BookingValues = z.infer<typeof schema>;

export function BookingSection() {
  const [confirmed, setConfirmed] = useState<BookingValues | null>(null);

  const form = useForm<BookingValues>({
    resolver: zodResolver(schema),
    defaultValues: { serviceId: "", barberId: "", time: "", name: "", phone: "", notes: "" },
  });

  function onSubmit(values: BookingValues) {
    setConfirmed(values);
    toast.success("Horário reservado!", {
      description: `${format(values.date, "d 'de' MMMM", { locale: ptBR })} às ${values.time}`,
    });
  }

  const selectedService = services.find((s) => s.id === form.watch("serviceId"));
  const selectedBarber = barbers.find((b) => b.id === form.watch("barberId"));

  return (
    <section id="agendar" className="relative border-y border-border/60 bg-card/30">
      <div className="mx-auto max-w-6xl px-6 py-24">
        <SectionHeading
          eyebrow="Agendamento"
          title="Reserve sua cadeira"
          description="Selecione serviço, profissional e horário. Confirmamos na hora."
        />

        <Form {...form}>
          <form
            onSubmit={form.handleSubmit(onSubmit)}
            className="mt-14 grid gap-10 lg:grid-cols-[1.15fr_1fr]"
          >
            <div className="space-y-10">
              <FormField
                control={form.control}
                name="serviceId"
                render={({ field }) => (
                  <FormItem>
                    <FormLabel className="text-xs tracking-[0.3em] uppercase">Serviço</FormLabel>
                    <FormControl>
                      <div className="grid gap-3 sm:grid-cols-2">
                        {services.map((service) => (
                          <button
                            key={service.id}
                            type="button"
                            onClick={() => field.onChange(service.id)}
                            className={cn(
                              "rounded-sm border px-4 py-3 text-left transition-colors",
                              field.value === service.id
                                ? "border-primary bg-primary/10"
                                : "border-border/70 hover:border-primary/50",
                            )}
                          >
                            <span className="flex items-baseline justify-between gap-3">
                              <span className="font-display text-base">{service.name}</span>
                              <span className="text-sm text-primary">{service.price}</span>
                            </span>
                            <span className="mt-1 block text-xs text-muted-foreground">
                              {service.duration}
                            </span>
                          </button>
                        ))}
                      </div>
                    </FormControl>
                    <FormMessage />
                  </FormItem>
                )}
              />

              <FormField
                control={form.control}
                name="barberId"
                render={({ field }) => (
                  <FormItem>
                    <FormLabel className="text-xs tracking-[0.3em] uppercase">Barbeiro</FormLabel>
                    <FormControl>
                      <div className="grid gap-3 sm:grid-cols-3">
                        {barbers.map((barber) => (
                          <button
                            key={barber.id}
                            type="button"
                            onClick={() => field.onChange(barber.id)}
                            className={cn(
                              "flex items-center gap-3 rounded-sm border p-3 text-left transition-colors",
                              field.value === barber.id
                                ? "border-primary bg-primary/10"
                                : "border-border/70 hover:border-primary/50",
                            )}
                          >
                            <img
                              src={barber.image}
                              alt=""
                              width={768}
                              height={960}
                              loading="lazy"
                              className="size-10 rounded-full object-cover"
                            />
                            <span className="text-sm">{barber.name.split(" ")[0]}</span>
                          </button>
                        ))}
                      </div>
                    </FormControl>
                    <FormMessage />
                  </FormItem>
                )}
              />

              <div className="grid gap-6 sm:grid-cols-2">
                <FormField
                  control={form.control}
                  name="date"
                  render={({ field }) => (
                    <FormItem className="flex flex-col">
                      <FormLabel className="text-xs tracking-[0.3em] uppercase">Data</FormLabel>
                      <Popover>
                        <PopoverTrigger asChild>
                          <FormControl>
                            <Button
                              type="button"
                              variant="outline"
                              className={cn(
                                "justify-start rounded-sm text-left font-normal",
                                !field.value && "text-muted-foreground",
                              )}
                            >
                              <CalendarIcon />
                              {field.value
                                ? format(field.value, "PPP", { locale: ptBR })
                                : "Escolha a data"}
                            </Button>
                          </FormControl>
                        </PopoverTrigger>
                        <PopoverContent className="w-auto p-0" align="start">
                          <Calendar
                            mode="single"
                            selected={field.value}
                            onSelect={field.onChange}
                            locale={ptBR}
                            disabled={(date) =>
                              date < new Date(new Date().setHours(0, 0, 0, 0)) ||
                              date.getDay() === 0 ||
                              date.getDay() === 1
                            }
                            className={cn("pointer-events-auto p-3")}
                          />
                        </PopoverContent>
                      </Popover>
                      <FormMessage />
                    </FormItem>
                  )}
                />

                <FormField
                  control={form.control}
                  name="time"
                  render={({ field }) => (
                    <FormItem>
                      <FormLabel className="text-xs tracking-[0.3em] uppercase">Horário</FormLabel>
                      <FormControl>
                        <div className="flex flex-wrap gap-2">
                          {timeSlots.map((slot) => {
                            const busy = bookedSlots.includes(slot);
                            return (
                              <button
                                key={slot}
                                type="button"
                                disabled={busy}
                                onClick={() => field.onChange(slot)}
                                className={cn(
                                  "rounded-sm border px-3 py-2 text-sm transition-colors",
                                  busy && "cursor-not-allowed border-border/40 text-muted-foreground/40 line-through",
                                  !busy && field.value === slot
                                    ? "border-primary bg-primary text-primary-foreground"
                                    : !busy && "border-border/70 hover:border-primary/60",
                                )}
                              >
                                {slot}
                              </button>
                            );
                          })}
                        </div>
                      </FormControl>
                      <FormMessage />
                    </FormItem>
                  )}
                />
              </div>
            </div>

            <div className="space-y-6 rounded-md border border-border/70 bg-card p-6">
              <FormField
                control={form.control}
                name="name"
                render={({ field }) => (
                  <FormItem>
                    <FormLabel className="text-xs tracking-[0.3em] uppercase">Nome</FormLabel>
                    <FormControl>
                      <Input placeholder="Seu nome completo" className="rounded-sm" {...field} />
                    </FormControl>
                    <FormMessage />
                  </FormItem>
                )}
              />
              <FormField
                control={form.control}
                name="phone"
                render={({ field }) => (
                  <FormItem>
                    <FormLabel className="text-xs tracking-[0.3em] uppercase">WhatsApp</FormLabel>
                    <FormControl>
                      <Input placeholder="(85) 90000-0000" className="rounded-sm" {...field} />
                    </FormControl>
                    <FormMessage />
                  </FormItem>
                )}
              />
              <FormField
                control={form.control}
                name="notes"
                render={({ field }) => (
                  <FormItem>
                    <FormLabel className="text-xs tracking-[0.3em] uppercase">Observação</FormLabel>
                    <FormControl>
                      <Textarea
                        rows={3}
                        placeholder="Alguma preferência de corte?"
                        className="rounded-sm"
                        {...field}
                      />
                    </FormControl>
                    <FormMessage />
                  </FormItem>
                )}
              />

              <div className="space-y-1 border-t border-border/60 pt-4 text-sm text-muted-foreground">
                <p>{selectedService ? selectedService.name : "Serviço não escolhido"}</p>
                <p>{selectedBarber ? selectedBarber.name : "Barbeiro não escolhido"}</p>
              </div>

              <motion.button
                type="submit"
                whileHover={{ scale: 1.02 }}
                whileTap={{ scale: 0.98 }}
                className="w-full rounded-sm bg-gradient-gold px-6 py-4 text-sm font-semibold tracking-[0.2em] text-primary-foreground uppercase shadow-gold"
              >
                Confirmar agendamento
              </motion.button>

              <AnimatePresence>
                {confirmed ? (
                  <motion.div
                    initial={{ opacity: 0, height: 0 }}
                    animate={{ opacity: 1, height: "auto" }}
                    exit={{ opacity: 0, height: 0 }}
                    className="overflow-hidden rounded-sm border border-primary/40 bg-primary/10 p-4"
                  >
                    <p className="flex items-center gap-2 text-sm text-primary">
                      <Check className="size-4" /> Reserva registrada
                    </p>
                    <p className="mt-2 text-sm text-muted-foreground">
                      {confirmed.name}, {selectedService?.name} com {selectedBarber?.name} em{" "}
                      {format(confirmed.date, "d 'de' MMMM", { locale: ptBR })} às {confirmed.time}.
                    </p>
                  </motion.div>
                ) : null}
              </AnimatePresence>
            </div>
          </form>
        </Form>
      </div>
    </section>
  );
}