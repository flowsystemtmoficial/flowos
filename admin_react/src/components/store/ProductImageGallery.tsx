import { useCallback, useEffect, useRef, useState } from "react";
import { ChevronLeft, ChevronRight, Package, ZoomIn } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogTitle } from "@/components/ui/dialog";
import { cn } from "@/lib/utils";

interface ProductImageGalleryProps {
  name: string;
  imageUrls?: string[] | null;
  /** Legado: usado se imageUrls estiver vazio */
  imageUrl?: string | null;
  className?: string;
  aspectClass?: string;
  showThumbnails?: boolean;
  compactControls?: boolean;
  /** Abre visualização ampliada ao tocar/clicar na imagem */
  enableLightbox?: boolean;
}

export function ProductImageGallery({
  name,
  imageUrls,
  imageUrl,
  className,
  aspectClass = "aspect-square",
  showThumbnails = true,
  compactControls = false,
  enableLightbox = true,
}: ProductImageGalleryProps) {
  const urls = (imageUrls?.length ? imageUrls : imageUrl ? [imageUrl] : []).filter(Boolean);
  const [selectedIndex, setSelectedIndex] = useState(0);
  const [failed, setFailed] = useState<Record<number, boolean>>({});
  const [lightboxOpen, setLightboxOpen] = useState(false);
  const touchStartX = useRef<number | null>(null);

  const safeIndex = urls.length > 0 ? Math.min(selectedIndex, urls.length - 1) : 0;
  const currentUrl = urls[safeIndex];
  const showImage = Boolean(currentUrl) && !failed[safeIndex];
  const hasMultiple = urls.length > 1;

  const goPrev = useCallback(() => {
    setSelectedIndex((i) => (i <= 0 ? urls.length - 1 : i - 1));
  }, [urls.length]);

  const goNext = useCallback(() => {
    setSelectedIndex((i) => (i >= urls.length - 1 ? 0 : i + 1));
  }, [urls.length]);

  useEffect(() => {
    if (!lightboxOpen || urls.length <= 1) return;

    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "ArrowLeft") goPrev();
      if (event.key === "ArrowRight") goNext();
    };

    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [lightboxOpen, urls.length, goPrev, goNext]);

  const openLightbox = () => {
    if (!enableLightbox || !showImage) return;
    setLightboxOpen(true);
  };

  const handleTouchStart = (event: React.TouchEvent) => {
    touchStartX.current = event.touches[0]?.clientX ?? null;
  };

  const handleTouchEnd = (event: React.TouchEvent) => {
    if (touchStartX.current == null || !hasMultiple) return;
    const endX = event.changedTouches[0]?.clientX;
    if (endX == null) return;
    const diff = endX - touchStartX.current;
    if (Math.abs(diff) >= 48) {
      if (diff > 0) goPrev();
      else goNext();
    }
    touchStartX.current = null;
  };

  const frameClass = compactControls
    ? "rounded-xl border border-white/10"
    : "rounded-2xl border border-white/10";

  if (!showImage) {
    return (
      <div
        className={cn(
          "flex w-full items-center justify-center border border-dashed border-white/10 bg-muted/10",
          aspectClass,
          frameClass,
          className,
        )}
      >
        <Package
          className={cn("text-muted-foreground/40", compactControls ? "h-10 w-10" : "h-12 w-12")}
          strokeWidth={1.5}
        />
      </div>
    );
  }

  const arrowClass = compactControls
    ? "absolute top-1/2 z-10 h-7 w-7 -translate-y-1/2 rounded-full bg-black/50 text-white hover:bg-black/70 border-0"
    : "absolute top-1/2 z-10 h-9 w-9 -translate-y-1/2 rounded-full bg-black/50 text-white hover:bg-black/70 border-0";

  const lightboxUrl = urls[safeIndex];

  return (
    <>
      <div className={cn(showThumbnails && hasMultiple ? "space-y-3" : "", className)}>
        <div
          className={cn(
            "relative flex w-full items-center justify-center overflow-hidden bg-muted/20",
            aspectClass,
            frameClass,
            compactControls ? "p-2" : "p-3",
            enableLightbox && "group cursor-zoom-in",
          )}
          role={enableLightbox ? "button" : undefined}
          tabIndex={enableLightbox ? 0 : undefined}
          aria-label={enableLightbox ? `Ampliar foto de ${name}` : undefined}
          onClick={openLightbox}
          onKeyDown={(event) => {
            if (!enableLightbox) return;
            if (event.key === "Enter" || event.key === " ") {
              event.preventDefault();
              openLightbox();
            }
          }}
        >
          <img
            src={currentUrl}
            alt={name}
            className="max-h-full max-w-full object-contain pointer-events-none"
            loading="lazy"
            onError={() => setFailed((prev) => ({ ...prev, [safeIndex]: true }))}
          />

          {enableLightbox && (
            <span
              className={cn(
                "absolute bottom-1.5 left-1.5 z-10 flex items-center gap-1 rounded-md bg-black/55 px-1.5 py-0.5 text-[9px] font-bold uppercase tracking-wide text-white",
                compactControls
                  ? "opacity-80"
                  : "opacity-0 transition-opacity group-hover:opacity-100 group-focus-visible:opacity-100",
              )}
            >
              <ZoomIn className="h-3 w-3" />
              Ampliar
            </span>
          )}

          {hasMultiple && (
            <>
              <Button
                type="button"
                variant="secondary"
                size="icon"
                className={cn(arrowClass, "left-1.5")}
                onClick={(e) => {
                  e.stopPropagation();
                  goPrev();
                }}
                aria-label="Foto anterior"
              >
                <ChevronLeft className={compactControls ? "h-4 w-4" : "h-5 w-5"} />
              </Button>
              <Button
                type="button"
                variant="secondary"
                size="icon"
                className={cn(arrowClass, "right-1.5")}
                onClick={(e) => {
                  e.stopPropagation();
                  goNext();
                }}
                aria-label="Próxima foto"
              >
                <ChevronRight className={compactControls ? "h-4 w-4" : "h-5 w-5"} />
              </Button>
              <span className="absolute bottom-1.5 right-1.5 z-10 rounded-md bg-black/55 px-1.5 py-0.5 text-[9px] font-bold tabular-nums text-white">
                {safeIndex + 1} / {urls.length}
              </span>
            </>
          )}
        </div>

        {showThumbnails && hasMultiple && (
          <div className="flex gap-2 overflow-x-auto pb-1 scrollbar-thin">
            {urls.map((url, index) => {
              const thumbFailed = failed[index];
              return (
                <button
                  key={`${url}-${index}`}
                  type="button"
                  onClick={() => setSelectedIndex(index)}
                  className={cn(
                    "relative h-14 w-14 shrink-0 overflow-hidden rounded-lg border-2 transition-colors",
                    index === safeIndex
                      ? "border-primary"
                      : "border-white/10 opacity-70 hover:opacity-100",
                  )}
                  aria-label={`Ver foto ${index + 1}`}
                  aria-current={index === safeIndex}
                >
                  {!thumbFailed ? (
                    <img
                      src={url}
                      alt=""
                      className="h-full w-full object-contain bg-muted/20 p-0.5"
                      loading="lazy"
                      onError={() => setFailed((prev) => ({ ...prev, [index]: true }))}
                    />
                  ) : (
                    <span className="flex h-full w-full items-center justify-center bg-muted/30">
                      <Package className="h-4 w-4 text-muted-foreground/50" />
                    </span>
                  )}
                </button>
              );
            })}
          </div>
        )}
      </div>

      <Dialog open={lightboxOpen} onOpenChange={setLightboxOpen}>
        <DialogContent
          className={cn(
            "fixed inset-0 left-0 top-0 z-50 flex h-dvh w-full max-w-none translate-x-0 translate-y-0 flex-col",
            "border-0 bg-black/95 p-0 shadow-none sm:rounded-none",
            "data-[state=open]:zoom-in-100 data-[state=closed]:zoom-out-100",
          )}
        >
          <DialogTitle className="sr-only">{name}</DialogTitle>
          <DialogDescription className="sr-only">
            Visualização ampliada das fotos do produto. Use as setas ou deslize para trocar.
          </DialogDescription>

          <div className="flex shrink-0 items-center justify-between gap-3 px-4 pt-4 pb-2">
            <p className="min-w-0 truncate text-sm font-semibold text-white">{name}</p>
            {hasMultiple && (
              <p className="shrink-0 text-xs font-bold tabular-nums text-white/70">
                {safeIndex + 1} / {urls.length}
              </p>
            )}
          </div>

          <div
            className="relative flex min-h-0 flex-1 items-center justify-center px-2 pb-4 touch-pan-y"
            onTouchStart={handleTouchStart}
            onTouchEnd={handleTouchEnd}
          >
            {lightboxUrl && !failed[safeIndex] ? (
              <img
                src={lightboxUrl}
                alt={name}
                className="max-h-[calc(100dvh-8rem)] max-w-full object-contain"
                draggable={false}
              />
            ) : (
              <Package className="h-16 w-16 text-white/30" strokeWidth={1.5} />
            )}

            {hasMultiple && (
              <>
                <Button
                  type="button"
                  variant="secondary"
                  size="icon"
                  className="absolute left-2 top-1/2 h-10 w-10 -translate-y-1/2 rounded-full bg-black/60 text-white hover:bg-black/80 border-0 sm:left-4"
                  onClick={goPrev}
                  aria-label="Foto anterior"
                >
                  <ChevronLeft className="h-6 w-6" />
                </Button>
                <Button
                  type="button"
                  variant="secondary"
                  size="icon"
                  className="absolute right-2 top-1/2 h-10 w-10 -translate-y-1/2 rounded-full bg-black/60 text-white hover:bg-black/80 border-0 sm:right-4"
                  onClick={goNext}
                  aria-label="Próxima foto"
                >
                  <ChevronRight className="h-6 w-6" />
                </Button>
              </>
            )}
          </div>

          {hasMultiple && (
            <div className="flex shrink-0 justify-center gap-2 overflow-x-auto px-4 pb-6 pt-1">
              {urls.map((url, index) => {
                const thumbFailed = failed[index];
                return (
                  <button
                    key={`lightbox-${url}-${index}`}
                    type="button"
                    onClick={() => setSelectedIndex(index)}
                    className={cn(
                      "relative h-16 w-16 shrink-0 overflow-hidden rounded-lg border-2 transition-colors",
                      index === safeIndex
                        ? "border-primary"
                        : "border-white/20 opacity-60 hover:opacity-100",
                    )}
                    aria-label={`Ver foto ${index + 1}`}
                    aria-current={index === safeIndex}
                  >
                    {!thumbFailed ? (
                      <img
                        src={url}
                        alt=""
                        className="h-full w-full object-contain bg-white/5 p-0.5"
                        draggable={false}
                      />
                    ) : (
                      <span className="flex h-full w-full items-center justify-center bg-white/10">
                        <Package className="h-4 w-4 text-white/40" />
                      </span>
                    )}
                  </button>
                );
              })}
            </div>
          )}

          {hasMultiple && (
            <p className="sr-only sm:not-sr-only sm:pb-4 sm:text-center sm:text-xs text-white/50">
              Deslize ou use as setas do teclado para ver outras fotos
            </p>
          )}
        </DialogContent>
      </Dialog>
    </>
  );
}
