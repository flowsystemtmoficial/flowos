"use client";

import { useEffect, useState } from "react";
import { Swords } from "lucide-react";
import type { ClassSession } from "@/lib/ct-schedule";
import { QRCard } from "@/components/ct-patrocinios/tv/qr-card";

function toMinutes(hhmm: string) {
  const [h = 0, m = 0] = hhmm.split(":").map(Number);
  return h * 60 + m;
}

function ModalityCover({ session, live }: { session: ClassSession; live: boolean }) {
  if (!session.coverUrl) {
    return (
      <div
        className={`flex h-16 items-end bg-gradient-to-br from-card to-background px-3 pb-2 ${
          live ? "from-gold/20" : ""
        }`}
      >
        <span className="text-[9px] font-semibold tracking-[0.3em] text-muted-foreground uppercase">
          {session.modalities?.[0] ?? "Treino"}
        </span>
      </div>
    );
  }

  return (
    <div className="relative h-16 overflow-hidden">
      <img
        src={session.coverUrl}
        alt={session.modalities?.[0] ?? session.name}
        loading="lazy"
        decoding="async"
        className="absolute inset-0 h-full w-full object-cover"
      />
      <div className="absolute inset-0 bg-gradient-to-t from-black/85 via-black/35 to-black/10" />
      {live && <div className="absolute inset-0 bg-gold/10" />}
      <div className="absolute inset-x-0 bottom-0 px-3 pb-2">
        <span className="text-[9px] font-semibold tracking-[0.3em] text-gold uppercase">
          {session.modalities?.[0] ?? "Modalidade"}
        </span>
      </div>
    </div>
  );
}

export function ClassSchedule({
  classes,
  periodLabel = "Hoje",
  instagramUrl,
  instagramHandle,
  downloadUrl,
  appName,
}: {
  classes: ClassSession[];
  periodLabel?: string;
  instagramUrl?: string | null;
  instagramHandle?: string | null;
  downloadUrl?: string | null;
  appName?: string | null;
}) {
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

  const isToday = periodLabel === "Hoje";

  return (
    <div className="flex h-full min-h-0 flex-col">
      <h3 className="flex shrink-0 items-center gap-1.5 text-xs font-semibold tracking-[0.3em] text-gold uppercase">
        <Swords className="h-3.5 w-3.5" />
        {isToday ? "Treinos de hoje" : `Treinos · ${periodLabel}`}
      </h3>

      {classes.length === 0 ? (
        <p className="mt-4 text-xs tracking-[0.15em] text-muted-foreground uppercase">
          Nenhum treino nos próximos dias
        </p>
      ) : (
        <ul className="mt-3 min-h-0 flex-1 space-y-2 overflow-y-auto pr-1">
          {classes.map((c) => {
            const live = isToday && current >= toMinutes(c.start) && current < toMinutes(c.end);
            return (
              <li
                key={c.id}
                className={`overflow-hidden rounded-md border ${
                  live
                    ? "border-gold/60 shadow-[0_0_16px_-6px_var(--gold-dim)]"
                    : "border-border"
                }`}
              >
                <ModalityCover session={c} live={live} />

                <div
                  className={`flex gap-2 px-3 py-2 ${
                    live ? "bg-gold/10" : "bg-card/40"
                  }`}
                >
                  {c.instructorPhotoUrl && (
                    <div className="shrink-0">
                      <img
                        src={c.instructorPhotoUrl}
                        alt={c.teacher ?? "Instrutor"}
                        loading="lazy"
                        decoding="async"
                        className="h-10 w-10 rounded-full border border-gold/30 object-cover"
                      />
                    </div>
                  )}

                  <div className="min-w-0 flex-1">
                    <span
                      className={`font-display block text-sm leading-tight tracking-wider uppercase ${
                        live ? "text-gold" : "text-foreground/90"
                      }`}
                    >
                      {c.name}
                    </span>
                    {c.teacher && (
                      <span className="mt-0.5 block text-[10px] tracking-wide text-muted-foreground uppercase">
                        Instrutor · {c.teacher}
                      </span>
                    )}
                    <div className="mt-1 flex items-center gap-1.5 text-xs text-muted-foreground tabular-nums">
                      <span>
                        {c.start} – {c.end}
                      </span>
                      {live && (
                        <span className="rounded-sm bg-ember px-1.5 py-px text-[9px] font-bold tracking-widest text-foreground uppercase">
                          Agora
                        </span>
                      )}
                    </div>
                  </div>
                </div>
              </li>
            );
          })}
        </ul>
      )}

      <div className="mt-4 shrink-0 space-y-3 border-t border-gold/15 pt-4">
        <QRCard variant="app-download" url={downloadUrl} title={appName} />
        <QRCard url={instagramUrl} handle={instagramHandle} />
      </div>
    </div>
  );
}
