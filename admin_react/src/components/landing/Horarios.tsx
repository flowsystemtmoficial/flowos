import { useState, useEffect } from "react";
import { motion } from "framer-motion";
import { cn } from "@/lib/utils";

const dias = ["Seg", "Ter", "Qua", "Qui", "Sex", "Sáb", "Dom"];

interface HorarioItem {
  time: string;
  info: string;
}

interface HorariosProps {
  data?: Record<string, Record<string, HorarioItem[]>>;
  isLoading?: boolean;
}

export function Horarios({ data, isLoading }: HorariosProps) {
  const grade = data;
  const modalidades = grade && typeof grade === "object" ? Object.keys(grade) : [];
  const [active, setActive] = useState("");

  // Set active modality when data arrives
  useEffect(() => {
    if (!active && modalidades.length > 0) {
      setActive(modalidades[0]);
    }
  }, [active, modalidades]);

  // Filter days that have schedules for the active modality
  const activeSchedules =
    grade && active && typeof grade === "object" && !Array.isArray(grade)
      ? (grade as any)[active] || {}
      : {};
  const activeDays = dias.filter((dia) => {
    const daySchedule = activeSchedules[dia];
    return Array.isArray(daySchedule) && daySchedule.length > 0;
  });

  return (
    <section id="horarios" className="relative py-24 lg:py-32 bg-card/40">
      <div className="container mx-auto px-6">
        <div className="max-w-2xl mb-12">
          <span className="text-xs uppercase tracking-[0.3em] text-primary">Horários</span>
          <h2 className="font-display text-5xl lg:text-7xl mt-3 uppercase leading-none">
            Sua hora de <span className="text-gradient-gold">treinar.</span>
          </h2>
        </div>

        {isLoading ? (
          <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-7 gap-3">
            {[1, 2, 3, 4, 5, 6, 7].map((i) => (
              <div key={i} className="h-32 rounded-lg bg-muted/20 animate-pulse" />
            ))}
          </div>
        ) : modalidades.length > 0 ? (
          <>
            <div className="flex flex-wrap gap-2 mb-8">
              {modalidades.map((m) => (
                <button
                  key={m}
                  onClick={() => setActive(m)}
                  className={`px-5 py-2.5 rounded-full text-sm font-medium uppercase tracking-wider border transition ${
                    active === m
                      ? "bg-primary text-primary-foreground border-primary shadow-glow"
                      : "border-border text-muted-foreground hover:text-foreground hover:border-primary/50"
                  }`}
                >
                  {m}
                </button>
              ))}
            </div>

            <motion.div
              key={active}
              initial={{ opacity: 0, y: 12 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.4 }}
              className={cn(
                "grid gap-3",
                activeDays.length === 1
                  ? "grid-cols-1 max-w-sm"
                  : activeDays.length === 2
                    ? "grid-cols-2 max-w-2xl"
                    : activeDays.length === 3
                      ? "grid-cols-1 md:grid-cols-3"
                      : activeDays.length === 4
                        ? "grid-cols-2 md:grid-cols-4"
                        : "grid-cols-2 md:grid-cols-4 lg:grid-cols-7",
              )}
            >
              {activeDays.map((dia) => (
                <div
                  key={dia}
                  className="p-5 rounded-lg border border-border/60 bg-background/40 hover:border-primary/40 transition"
                >
                  <div className="font-display text-xl uppercase tracking-wider text-primary">
                    {dia}
                  </div>
                  <ul className="mt-4 space-y-4">
                    {Array.isArray(activeSchedules?.[dia]) &&
                      activeSchedules[dia].map((item: HorarioItem, idx: number) => (
                        <li key={`${item.time}-${idx}`} className="flex flex-col gap-0.5">
                          <span className="text-sm font-bold tabular-nums text-foreground">
                            {item.time}
                          </span>
                          {item.info && (
                            <span className="text-[10px] text-muted-foreground uppercase tracking-widest font-black leading-tight">
                              {item.info}
                            </span>
                          )}
                        </li>
                      ))}
                  </ul>
                </div>
              ))}
            </motion.div>
          </>
        ) : (
          <p className="text-muted-foreground">Horários em breve.</p>
        )}
      </div>
    </section>
  );
}

const defaultGrade: Record<string, Record<string, string[]>> = {
  MMA: {
    Seg: ["07:00", "12:00", "19:30", "21:00"],
    Ter: ["19:30"],
    Qua: ["07:00", "12:00", "19:30", "21:00"],
    Qui: ["19:30"],
    Sex: ["07:00", "19:30"],
    Sáb: ["10:00"],
  },
  "Jiu-Jitsu": {
    Seg: ["06:00", "12:00", "18:00", "20:00"],
    Ter: ["06:00", "18:00", "20:00"],
    Qua: ["06:00", "12:00", "18:00", "20:00"],
    Qui: ["06:00", "18:00", "20:00"],
    Sex: ["06:00", "18:00"],
    Sáb: ["09:00", "11:00"],
  },
  "Muay Thai": {
    Seg: ["07:30", "18:30", "20:30"],
    Ter: ["07:30", "18:30", "20:30"],
    Qua: ["07:30", "18:30", "20:30"],
    Qui: ["07:30", "18:30", "20:30"],
    Sex: ["07:30", "18:30"],
    Sáb: ["10:30"],
  },
  Boxe: {
    Seg: ["08:00", "19:00"],
    Ter: ["08:00", "19:00", "21:00"],
    Qua: ["08:00", "19:00"],
    Qui: ["08:00", "19:00", "21:00"],
    Sex: ["08:00", "19:00"],
    Sáb: ["09:30"],
  },
};
