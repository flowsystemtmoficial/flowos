import { motion } from "framer-motion";
import { Link } from "wouter";
import { Trophy, GraduationCap, Award, CalendarDays } from "lucide-react";
import { LandingImage } from "./LandingImage";
import { cn } from "@/lib/utils";

/**
 * Dados consumidos pelo card.  Subset do retorno de
 * `api.events.listPublicByCt` / `api.events.getPublicBySlug`.
 */
export interface EventCardData {
  _id: string;
  slug: string;
  title: string;
  type: "graduation" | "tournament" | "seminar";
  startsAt: number;
  endsAt?: number | null;
  location?: string | null;
  coverUrl?: string | null;
  priceCents?: number;
  capacity?: number | null;
  confirmedCount?: number;
  registrationOpensAt?: number | null;
  registrationClosesAt?: number | null;
}

const TYPE_META: Record<
  EventCardData["type"],
  { label: string; icon: typeof Award; tint: string }
> = {
  tournament: {
    label: "TORNEIO",
    icon: Trophy,
    tint: "text-amber-500",
  },
  graduation: {
    label: "GRADUAÇÃO",
    icon: GraduationCap,
    tint: "text-orange-500",
  },
  seminar: {
    label: "SEMINÁRIO",
    icon: Award,
    tint: "text-sky-500",
  },
};

/**
 * Decide o estado do badge superior do card a partir das janelas de
 * inscrição e da capacidade.  Em ordem: lotado > encerrado > aberto > em breve.
 */
function getRegistrationState(
  event: EventCardData,
  now: number,
): {
  label: string;
  color: string;
} {
  const capacity = event.capacity ?? null;
  const confirmed = event.confirmedCount ?? 0;
  if (capacity != null && confirmed >= capacity) {
    return {
      label: "LOTADO",
      color: "bg-zinc-700 text-white",
    };
  }
  const opens = event.registrationOpensAt ?? null;
  const closes = event.registrationClosesAt ?? event.startsAt;
  if (closes != null && now > closes) {
    return {
      label: "ENCERRADAS",
      color: "bg-zinc-700 text-white",
    };
  }
  if (opens != null && now < opens) {
    return {
      label: "EM BREVE",
      color: "bg-zinc-800 text-white",
    };
  }
  return {
    label: "INSCRIÇÕES ABERTAS",
    color: "bg-emerald-600 text-white",
  };
}

function formatDate(ts: number): string {
  const d = new Date(ts);
  const dd = String(d.getDate()).padStart(2, "0");
  const mm = String(d.getMonth() + 1).padStart(2, "0");
  const yyyy = d.getFullYear();
  return `${dd}/${mm}/${yyyy}`;
}

interface EventCardProps {
  event: EventCardData;
  index?: number;
  /**
   * Timestamp de referência usado para calcular o estado do badge superior.
   * Quem usa o card injeta `Date.now()` no client para evitar `Date.now()` na
   * query (que quebraria o cache do Convex).
   */
  now: number;
}

/**
 * Card de evento usado tanto na seção `EventosLanding` quanto na página
 * pública `/eventos`.  Layout vertical com poster, badges sobrepostos e bloco
 * informativo embaixo, baseado em listagens de torneios de Jiu-Jitsu.
 */
export function EventCard({ event, index = 0, now }: EventCardProps) {
  const typeMeta = TYPE_META[event.type];
  const IconType = typeMeta.icon;
  const regState = getRegistrationState(event, now);
  const year = new Date(event.startsAt).getFullYear();
  const formattedDate = formatDate(event.startsAt);
  const href = `/evento/${event.slug}`;

  return (
    <motion.div
      initial={{ opacity: 0, y: 20 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, margin: "-50px" }}
      transition={{ duration: 0.5, delay: index * 0.06 }}
      className="group relative"
    >
      <Link href={href}>
        <div className="relative cursor-pointer overflow-hidden rounded-xl border border-border/60 bg-card transition-all hover:border-primary/40 hover:shadow-xl">
          {/* Poster + badges sobrepostos */}
          <div className="relative aspect-square overflow-hidden bg-gradient-to-br from-muted/40 to-card">
            {event.coverUrl ? (
              <LandingImage
                src={event.coverUrl}
                alt={event.title}
                className="absolute inset-0 h-full w-full object-cover transition-transform duration-500 group-hover:scale-105"
              />
            ) : (
              <div className="absolute inset-0 flex items-center justify-center">
                <IconType className={cn("h-24 w-24 opacity-30", typeMeta.tint)} />
              </div>
            )}

            {/* Faixa de badges no rodapé da imagem */}
            <div className="absolute inset-x-0 bottom-0 flex gap-1.5 p-2">
              <span
                className={cn(
                  "rounded-sm px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider",
                  regState.color,
                )}
              >
                {regState.label}
              </span>
              <span className="rounded-sm bg-red-600 px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-white">
                Inscrever-se
              </span>
            </div>
          </div>

          {/* Bloco inferior com informações textuais */}
          <div className="relative bg-card p-4 pt-3">
            <div className="flex items-center justify-between gap-2 text-[11px] font-semibold uppercase tracking-wider text-muted-foreground">
              <span className="flex-1 truncate">{event.location || "—"}</span>
              <span className={cn("flex items-center gap-1", typeMeta.tint)}>
                <IconType className="h-3 w-3" />
                {typeMeta.label}
              </span>
            </div>
            <h3 className="mt-2 line-clamp-2 font-display text-base font-bold uppercase leading-tight lg:text-lg">
              {event.title}
            </h3>
            <p className="mt-1 text-[11px] tracking-wider text-muted-foreground">{year} - EDIÇÃO</p>

            {/* Espaço extra para o badge de data sobreposto não cortar texto */}
            <div className="h-6" />
          </div>

          {/* Badge de data vermelho sobreposto */}
          <div className="pointer-events-none absolute bottom-3 left-3 flex items-center gap-1.5 rounded-md bg-red-600 px-3 py-1.5 text-sm font-bold text-white shadow-lg">
            <CalendarDays className="h-3.5 w-3.5" />
            {formattedDate}
          </div>
        </div>
      </Link>
    </motion.div>
  );
}
