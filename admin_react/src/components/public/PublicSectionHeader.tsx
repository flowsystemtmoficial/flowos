import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

type PublicSectionHeaderProps = {
  eyebrow?: string;
  title: ReactNode;
  description?: ReactNode;
  align?: "left" | "center";
  className?: string;
  titleClassName?: string;
  descriptionClassName?: string;
};

export function PublicSectionHeader({
  eyebrow,
  title,
  description,
  align = "left",
  className,
  titleClassName,
  descriptionClassName,
}: PublicSectionHeaderProps) {
  return (
    <div
      className={cn(
        "mb-10 md:mb-14",
        align === "center" && "text-center mx-auto max-w-3xl",
        className,
      )}
    >
      {eyebrow && (
        <p className="mb-3 text-xs font-bold uppercase tracking-wider text-primary">{eyebrow}</p>
      )}
      <h2
        className={cn(
          "text-2xl md:text-4xl font-bold tracking-tight text-foreground",
          titleClassName,
        )}
      >
        {title}
      </h2>
      {description && (
        <p className={cn("mt-4 text-base md:text-lg text-muted-foreground", descriptionClassName)}>
          {description}
        </p>
      )}
    </div>
  );
}
