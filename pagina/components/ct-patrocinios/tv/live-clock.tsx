"use client";

import { useEffect, useState } from "react";

export function LiveClock() {
  const [now, setNow] = useState<Date | null>(null);

  useEffect(() => {
    setNow(new Date());
    const id = setInterval(() => setNow(new Date()), 1000);
    return () => clearInterval(id);
  }, []);

  if (!now) {
    return <div className="text-right" aria-hidden />;
  }

  const time = now.toLocaleTimeString("pt-BR", {
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
  });
  const date = now.toLocaleDateString("pt-BR", {
    weekday: "long",
    day: "2-digit",
    month: "long",
  });

  return (
    <div className="text-right">
      <p className="font-display text-5xl leading-none tracking-wider text-foreground tabular-nums">
        {time}
      </p>
      <p className="mt-1 text-sm tracking-[0.25em] text-muted-foreground uppercase">{date}</p>
    </div>
  );
}
