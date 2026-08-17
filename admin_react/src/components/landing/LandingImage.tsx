import { useCachedFileUrl } from "@/hooks/use-cached-file-url";
import { cn } from "@/lib/utils";

interface LandingImageProps {
  src?: string;
  alt: string;
  fallback?: string;
  className?: string;
  width?: number;
  height?: number;
  loading?: "lazy" | "eager";
}

export function LandingImage({
  src,
  alt,
  fallback,
  className,
  width,
  height,
  loading = "lazy",
}: LandingImageProps) {
  const isDirectSrc =
    src && (src.startsWith("http") || src.startsWith("data:") || src.startsWith("/"));

  const imageUrl = useCachedFileUrl(src && !isDirectSrc ? src : undefined);

  const displayUrl = isDirectSrc ? src : imageUrl || fallback;

  if (!displayUrl) {
    return (
      <div className={cn("bg-muted/20 flex items-center justify-center", className)}>
        <span className="text-muted-foreground text-xs">Sem imagem</span>
      </div>
    );
  }

  return (
    <img
      src={displayUrl}
      alt={alt}
      loading={loading}
      decoding="async"
      className={className}
      width={width}
      height={height}
    />
  );
}
