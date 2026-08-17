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

type SelfServiceHelpVideoProps = {
  primaryColor: string;
  videoId: string;
  title?: string;
  description?: string;
};

export function SelfServiceHelpVideo({
  primaryColor,
  videoId,
  title = "Como usar o autoatendimento",
  description = "Assista o passo a passo (leva menos de 1 minuto).",
}: SelfServiceHelpVideoProps) {
  const [open, setOpen] = useState(false);

  if (!videoId.trim()) return null;

  return (
    <>
      <div
        className="mb-6 overflow-hidden rounded-2xl border border-white/10 bg-card/60 p-4"
        style={{
          boxShadow: `0 18px 52px ${primaryColor}10`,
        }}
      >
        <div className="flex items-start justify-between gap-3">
          <div className="min-w-0">
            <p className="text-[10px] font-bold uppercase tracking-[0.22em] text-muted-foreground">
              Tutorial
            </p>
            <p className="mt-2 text-base font-bold leading-snug text-foreground">{title}</p>
            <p className="mt-1 text-sm text-muted-foreground">{description}</p>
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

        <div className="mt-4 overflow-hidden rounded-2xl border border-white/10 bg-black/20">
          <YoutubeEmbed videoId={videoId} title={title} />
        </div>
      </div>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="w-[96vw] max-w-4xl overflow-hidden p-0">
          <div className="border-b border-white/10 bg-background/70 px-6 py-5">
            <DialogHeader className="pr-8">
              <DialogTitle>{title}</DialogTitle>
              <DialogDescription>{description}</DialogDescription>
            </DialogHeader>
          </div>
          <div className="bg-black/30 p-3 sm:p-4">
            <div className="overflow-hidden rounded-xl border border-white/10">
              <YoutubeEmbed videoId={videoId} title={title} />
            </div>
          </div>
        </DialogContent>
      </Dialog>
    </>
  );
}
