import { useMemo, useState, useEffect } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { Link } from "wouter";
import { ArrowRight } from "lucide-react";
import { EventCard, type EventCardData } from "./EventCard";

interface EventosLandingProps {
  subdomain?: string;
  customDomain?: string;
  data?: {
    enabled?: boolean;
    title?: string;
    subtitle?: string;
  };
}

const VISIBLE_LIMIT = 6;

export function EventosLanding({ subdomain, customDomain, data }: EventosLandingProps) {
  const events = useQuery(
    api.events.listPublicByCt,
    customDomain ? { customDomain } : subdomain ? { subdomain } : "skip",
  );

  // Mantém `now` estável durante a vida da página (atualiza a cada 60s, mas
  // sem disparar re-render em cada cálculo de badge) para evitar `Date.now()`
  // direto na query do Convex.
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 60_000);
    return () => clearInterval(id);
  }, []);

  const futureEvents = useMemo(() => {
    if (!events) return [];
    return events.filter((e: EventCardData) => (e.endsAt ?? e.startsAt) >= now);
  }, [events, now]);

  if (data?.enabled === false) return null;
  if (events === undefined) return null;
  if (futureEvents.length === 0) return null;

  const title = data?.title ?? "Próximos Eventos";
  const subtitle = data?.subtitle ?? "Faça parte da nossa história.";

  const visible = futureEvents.slice(0, VISIBLE_LIMIT);
  const hasMore = futureEvents.length > VISIBLE_LIMIT;

  return (
    <section id="eventos" className="relative py-24 lg:py-32">
      <div className="container mx-auto px-6">
        <div className="mb-12 flex items-end justify-between gap-6 flex-wrap">
          <div className="max-w-2xl">
            <span className="text-xs uppercase tracking-[0.3em] text-primary">{subtitle}</span>
            <h2 className="font-display text-5xl lg:text-7xl mt-3 uppercase leading-none">
              {title}
            </h2>
          </div>

          {hasMore && (
            <Link href="/eventos">
              <span className="inline-flex items-center gap-2 text-sm font-bold uppercase tracking-wider text-primary hover:gap-3 transition-all cursor-pointer">
                Ver todos os eventos
                <ArrowRight className="w-4 h-4" />
              </span>
            </Link>
          )}
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-5">
          {visible.map((e: EventCardData, i: number) => (
            <EventCard key={e._id} event={e} index={i} now={now} />
          ))}
        </div>
      </div>
    </section>
  );
}
