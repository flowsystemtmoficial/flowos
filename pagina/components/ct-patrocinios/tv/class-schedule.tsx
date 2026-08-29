"use client";

import { useEffect, useState } from "react";
import { Swords } from "lucide-react";
import type { ClassSession } from "@/components/ct-patrocinios/sponsors-data";

function toMinutes(hhmm: string) {
  const [h = 0, m = 0] = hhmm.split(":").map(Number);
  return h * 60 + m;
}

export function ClassSchedule({ classes }: { classes: ClassSession[] }) {
  const [current, setCurrent] = useState(0);

  useEffect(() => {
    const tick = () => {
      const now = new Date();
      setCurrent(now.getHours() * 60 + now.getMinutes());
    };
    tick();
    const id = setInterval(tick, 30_000);
    return () => clearInterval(id);
  }, []);

  return (
    <div>
      <h3 className="flex items-center gap-2 text-sm font-semibold tracking-[0.35em] text-gold uppercase">
        <Swords className="h-4 w-4" />
        Treinos de hoje
      </h3>
      <ul className="mt-3 space-y-2">
        {classes.map((c) => {
          const live = current >= toMinutes(c.start) && current < toMinutes(c.end);
          return (
            <li
              key={c.name}
              className={`flex items-center justify-between rounded-md border px-4 py-2 ${
                live
                  ? "border-gold/60 bg-gold/10 shadow-[0_0_24px_-6px_var(--gold-dim)]"
                  : "border-border bg-card/40"
              }`}
            >
              <span
                className={`font-display text-xl tracking-wider uppercase ${
                  live ? "text-gold" : "text-foreground/80"
                }`}
              >
                {c.name}
              </span>
              <span className="flex items-center gap-2 text-sm text-muted-foreground tabular-nums">
                {c.start} – {c.end}
                {live && (
                  <span className="rounded-sm bg-ember px-2 py-0.5 text-[10px] font-bold tracking-widest text-foreground uppercase">
                    Agora
                  </span>
                )}
              </span>
            </li>
          );
        })}
      </ul>
    </div>
  );
}
