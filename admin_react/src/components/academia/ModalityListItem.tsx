import { Link } from "wouter";
import { Layers, Sparkles, Users } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { LandingImage } from "@/components/landing/LandingImage";
import { ACADEMIA_ROUTES } from "@/lib/academiaRoutes";
import { getModalityRouteKey, type ModalityRecord } from "@/lib/landingModalities";
import {
  isUsingDefaultDescription,
  isUsingDefaultImage,
  resolveModalityDisplay,
} from "@/lib/modalityPresets";
import { cn } from "@/lib/utils";

type ModalityListItemProps = {
  item: ModalityRecord;
  index: number;
  turmasCount: number;
};

export function ModalityListItem({ item, index, turmasCount }: ModalityListItemProps) {
  const resolved = resolveModalityDisplay(item.name, item.description, item.image);
  const usingDefault =
    isUsingDefaultDescription(item.name, item.description) ||
    isUsingDefaultImage(item.name, item.image);

  return (
    <li>
      <Link
        href={ACADEMIA_ROUTES.modalityDetail(getModalityRouteKey(item))}
        className="flex items-center gap-3 py-3 px-3 md:py-3.5 hover:bg-muted/30 transition-colors min-h-[60px]"
      >
        <div
          className={cn(
            "w-10 h-10 rounded-xl flex items-center justify-center shrink-0 border border-card-border overflow-hidden bg-muted/30",
          )}
        >
          {resolved.image ? (
            <LandingImage
              src={resolved.image}
              alt={item.name}
              className="w-full h-full object-cover"
            />
          ) : (
            <Layers className="w-4 h-4 text-muted-foreground" />
          )}
        </div>

        <div className="flex-1 min-w-0">
          <div className="flex flex-wrap items-center gap-1.5">
            <p className="text-sm font-bold text-foreground truncate">
              {item.name.trim() || "Sem nome"}
            </p>
            {usingDefault && (
              <Badge
                variant="outline"
                className="text-[9px] font-bold uppercase tracking-wide border-green-500/30 text-green-500 bg-green-500/5 shrink-0"
              >
                <Sparkles className="w-2.5 h-2.5 mr-0.5" />
                Padrão
              </Badge>
            )}
          </div>
          <p className="text-xs text-muted-foreground mt-0.5 truncate">
            Posição #{index + 1} na landing
          </p>
        </div>

        <div className="flex flex-col items-end gap-1 shrink-0">
          <p className="text-xs text-muted-foreground flex items-center gap-1 tabular-nums">
            <Users className="w-3 h-3 text-primary shrink-0" />
            {turmasCount}
          </p>
          <span className="text-[10px] font-bold uppercase text-muted-foreground tabular-nums">
            #{index + 1}
          </span>
        </div>
      </Link>
    </li>
  );
}
