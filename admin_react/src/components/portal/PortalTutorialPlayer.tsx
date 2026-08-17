import { useState } from "react";
import { PlayCircle } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { YoutubeEmbed } from "@/components/portal/YoutubeEmbed";

export type PortalTutorialItem = {
  _id: string;
  title: string;
  description?: string;
  sourceType: "youtube" | "upload";
  youtubeVideoId?: string;
  videoUrl?: string;
};

type PortalTutorialPlayerProps = {
  primaryColor: string;
  tutorial: PortalTutorialItem;
  compact?: boolean;
};

export function PortalTutorialPlayer({
  primaryColor,
  tutorial,
  compact = false,
}: PortalTutorialPlayerProps) {
  const [open, setOpen] = useState(false);
  const description = tutorial.description ?? "Assista ao vídeo da academia.";

  const player =
    tutorial.sourceType === "youtube" && tutorial.youtubeVideoId ? (
      <YoutubeEmbed videoId={tutorial.youtubeVideoId} title={tutorial.title} />
    ) : tutorial.sourceType === "upload" && tutorial.videoUrl ? (
      <div className="overflow-hidden rounded-2xl border border-white/10 bg-black/20">
        <video
          src={tutorial.videoUrl}
          controls
          playsInline
          className="aspect-video w-full bg-black"
        />
      </div>
    ) : null;

  if (!player) return null;

  if (compact) {
    return (
      <>
        <div
          className="overflow-hidden rounded-2xl border border-white/10 bg-card/60 p-4"
          style={{ boxShadow: `0 18px 52px ${primaryColor}10` }}
        >
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0">
              <p className="text-base font-bold leading-snug text-foreground">{tutorial.title}</p>
              {tutorial.description ? (
                <p className="mt-1 text-sm text-muted-foreground">{tutorial.description}</p>
              ) : null}
            </div>
            <Button
              type="button"
              variant="outline"
              className="shrink-0 rounded-xl"
              onClick={() => setOpen(true)}
            >
              <PlayCircle className="mr-2 h-4 w-4" />
              Tela cheia
            </Button>
          </div>
          <div className="mt-4">{player}</div>
        </div>

        <Dialog open={open} onOpenChange={setOpen}>
          <DialogContent className="w-[96vw] max-w-4xl overflow-hidden p-0">
            <div className="border-b border-white/10 bg-background/70 px-6 py-5">
              <DialogHeader className="pr-8">
                <DialogTitle>{tutorial.title}</DialogTitle>
                <DialogDescription>{description}</DialogDescription>
              </DialogHeader>
            </div>
            <div className="bg-black/30 p-3 sm:p-4">{player}</div>
          </DialogContent>
        </Dialog>
      </>
    );
  }

  return (
    <div className="space-y-4">
      <div>
        <h2 className="text-lg font-bold text-foreground">{tutorial.title}</h2>
        {tutorial.description ? (
          <p className="mt-1 text-sm text-muted-foreground">{tutorial.description}</p>
        ) : null}
      </div>
      {player}
    </div>
  );
}
