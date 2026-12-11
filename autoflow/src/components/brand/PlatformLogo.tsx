import { cn } from "@/lib/utils";
import {
  PLATFORM_LOGO_MARK_URL,
  PLATFORM_LOGO_URL,
  PLATFORM_NAME,
} from "@/lib/platform";

export type PlatformLogoVariant = "full" | "mark";

export type PlatformLogoProps = {
  variant?: PlatformLogoVariant;
  height?: number;
  showTagline?: boolean;
  tagline?: string;
  className?: string;
  imgClassName?: string;
};

export function PlatformLogo({
  variant = "full",
  height,
  showTagline = false,
  tagline = " ",
  className,
  imgClassName,
}: PlatformLogoProps) {
  const src = variant === "mark" ? PLATFORM_LOGO_MARK_URL : PLATFORM_LOGO_URL;
  const resolvedHeight = height ?? (variant === "mark" ? 40 : 36);

  const image = (
    <img
      src={src}
      alt={PLATFORM_NAME}
      height={resolvedHeight}
      className={cn(
        "shrink-0 object-contain",
        variant === "full" ? "h-auto w-auto" : "aspect-square",
        imgClassName,
      )}
      style={{ height: resolvedHeight, width: variant === "mark" ? resolvedHeight : "auto" }}
    />
  );

  if (!showTagline) {
    return <div className={cn("inline-flex items-center", className)}>{image}</div>;
  }

  return (
    <div className={cn("inline-flex flex-col items-start gap-1", className)}>
      {image}
      <p className="text-[10px] font-medium uppercase tracking-[0.2em] text-muted-foreground">
        {tagline}
      </p>
    </div>
  );
}
