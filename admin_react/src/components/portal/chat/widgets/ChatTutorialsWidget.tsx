import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { ChevronRight, Loader2, PlayCircle } from "lucide-react";
import { Button } from "@/components/ui/button";
import { PortalTutorialPlayer } from "@/components/portal/PortalTutorialPlayer";
import { cn } from "@/lib/utils";

type ChatTutorialsWidgetProps = {
  primaryColor: string;
  subdomain: string;
  isCustom: boolean;
  selectedId: string | null;
  onSelect: (id: string | null) => void;
  onBackToMenu?: () => void;
};

export function ChatTutorialsWidget({
  primaryColor,
  subdomain,
  isCustom,
  selectedId,
  onSelect,
  onBackToMenu,
}: ChatTutorialsWidgetProps) {
  const tutorials = useQuery(api.tutorials.listPublicByDomain, { subdomain, isCustom });

  if (tutorials === undefined) {
    return (
      <div className="flex justify-center py-6">
        <Loader2 className="h-6 w-6 animate-spin" style={{ color: primaryColor }} />
      </div>
    );
  }

  const selected = tutorials.find((t) => t._id === selectedId);

  if (selected) {
    return (
      <div className="space-y-3">
        <PortalTutorialPlayer primaryColor={primaryColor} tutorial={selected} />
        <Button
          type="button"
          variant="outline"
          size="sm"
          className="w-full"
          onClick={() => onSelect(null)}
        >
          Voltar à lista
        </Button>
      </div>
    );
  }

  if (tutorials.length === 0) {
    return (
      <p className="py-4 text-center text-sm text-muted-foreground">
        Nenhum tutorial disponível no momento.
      </p>
    );
  }

  return (
    <ul className="flex flex-col gap-2">
      {tutorials.map((item) => (
        <li key={item._id}>
          <button
            type="button"
            onClick={() => onSelect(item._id)}
            className={cn(
              "flex w-full items-center gap-3 rounded-xl border border-white/10 bg-background/30 p-3 text-left",
              "transition-colors hover:border-white/20",
            )}
          >
            <div
              className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg"
              style={{ background: `${primaryColor}22` }}
            >
              <PlayCircle className="h-4 w-4" style={{ color: primaryColor }} />
            </div>
            <span className="min-w-0 flex-1 truncate text-sm font-semibold">{item.title}</span>
            <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground" />
          </button>
        </li>
      ))}
      {onBackToMenu && (
        <Button
          type="button"
          variant="ghost"
          size="sm"
          className="mt-2 w-full"
          onClick={onBackToMenu}
        >
          Voltar ao menu
        </Button>
      )}
    </ul>
  );
}
