import { useState } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { motion } from "framer-motion";
import { ChevronRight, Loader2, PlayCircle } from "lucide-react";
import { PortalScreenCard } from "@/components/portal/PortalChrome";
import {
  PortalTutorialPlayer,
  type PortalTutorialItem,
} from "@/components/portal/PortalTutorialPlayer";
import { cn } from "@/lib/utils";

type PortalTutorialsScreenProps = {
  primaryColor: string;
  subdomain: string;
  isCustom: boolean;
};

export function PortalTutorialsScreen({
  primaryColor,
  subdomain,
  isCustom,
}: PortalTutorialsScreenProps) {
  const tutorials = useQuery(api.tutorials.listPublicByDomain, {
    subdomain,
    isCustom,
  }) as PortalTutorialItem[] | undefined;

  const [selectedId, setSelectedId] = useState<string | null>(null);

  const selected = tutorials?.find((t) => t._id === selectedId) ?? null;

  if (tutorials === undefined) {
    return (
      <motion.div
        key="tutorials-loading"
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        className="flex flex-1 flex-col items-center justify-center gap-3 py-16"
      >
        <Loader2 className="h-8 w-8 animate-spin" style={{ color: primaryColor }} />
        <p className="text-sm text-muted-foreground">Carregando tutoriais…</p>
      </motion.div>
    );
  }

  if (selected) {
    return (
      <motion.div
        key={`tutorial-${selected._id}`}
        initial={{ opacity: 0, y: 12 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: -8 }}
        transition={{ duration: 0.35 }}
      >
        <PortalScreenCard primaryColor={primaryColor} title="Tutorial" description={selected.title}>
          <PortalTutorialPlayer primaryColor={primaryColor} tutorial={selected} />
        </PortalScreenCard>
      </motion.div>
    );
  }

  return (
    <motion.div
      key="tutorials-list"
      initial={{ opacity: 0, y: 12 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, y: -8 }}
      transition={{ duration: 0.35 }}
    >
      <PortalScreenCard
        primaryColor={primaryColor}
        title="Tutoriais"
        description="Vídeos da academia: técnicas, regras e orientações."
      >
        {tutorials.length === 0 ? (
          <p className="text-sm text-muted-foreground text-center py-8">
            Nenhum tutorial disponível no momento.
          </p>
        ) : (
          <ul className="flex flex-col gap-3">
            {tutorials.map((item) => (
              <li key={item._id}>
                <button
                  type="button"
                  onClick={() => setSelectedId(item._id)}
                  className={cn(
                    "w-full flex items-center gap-3 rounded-2xl border border-white/10 bg-card/50 p-4 text-left",
                    "transition-colors hover:border-white/20 hover:bg-card/80",
                  )}
                  style={{ boxShadow: `0 8px 24px ${primaryColor}08` }}
                >
                  <div
                    className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl"
                    style={{ background: `${primaryColor}22` }}
                  >
                    <PlayCircle className="h-5 w-5" style={{ color: primaryColor }} />
                  </div>
                  <div className="min-w-0 flex-1">
                    <p className="font-bold text-foreground leading-snug">{item.title}</p>
                    {item.description ? (
                      <p className="mt-0.5 text-sm text-muted-foreground line-clamp-2">
                        {item.description}
                      </p>
                    ) : null}
                  </div>
                  <ChevronRight className="h-5 w-5 shrink-0 text-muted-foreground" />
                </button>
              </li>
            ))}
          </ul>
        )}
      </PortalScreenCard>
    </motion.div>
  );
}
