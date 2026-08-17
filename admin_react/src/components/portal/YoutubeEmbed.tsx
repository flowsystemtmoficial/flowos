import { useMemo } from "react";
import { AspectRatio } from "@/components/ui/aspect-ratio";

type YoutubeEmbedProps = {
  videoId: string;
  title: string;
  className?: string;
};

export function YoutubeEmbed({ videoId, title, className }: YoutubeEmbedProps) {
  const embedUrl = useMemo(() => {
    const id = videoId.trim();
    if (!id) return null;
    return `https://www.youtube-nocookie.com/embed/${id}?rel=0&modestbranding=1`;
  }, [videoId]);

  if (!embedUrl) return null;

  return (
    <div className={className}>
      <AspectRatio ratio={16 / 9}>
        <iframe
          className="h-full w-full"
          src={embedUrl}
          title={title}
          allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
          referrerPolicy="strict-origin-when-cross-origin"
          allowFullScreen
        />
      </AspectRatio>
    </div>
  );
}
