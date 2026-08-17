import { useEffect, useState } from "react";
import { cn } from "@/lib/utils";

const SECTIONS = [
  { id: "mestres", label: "Mestres" },
  { id: "lutadores", label: "Lutadores" },
  { id: "apoiadores", label: "Apoiadores" },
] as const;

export function TriboSectionNav() {
  const [active, setActive] = useState<string>("mestres");

  useEffect(() => {
    const ids = SECTIONS.map((s) => s.id);
    const elements = ids
      .map((id) => document.getElementById(id))
      .filter((el): el is HTMLElement => el !== null);

    if (elements.length === 0) return;

    const observer = new IntersectionObserver(
      (entries) => {
        const visible = entries
          .filter((e) => e.isIntersecting)
          .sort((a, b) => b.intersectionRatio - a.intersectionRatio);
        if (visible[0]?.target.id) {
          setActive(visible[0].target.id);
        }
      },
      { rootMargin: "-35% 0px -50% 0px", threshold: [0, 0.25, 0.5] },
    );

    for (const el of elements) observer.observe(el);
    return () => observer.disconnect();
  }, []);

  return (
    <nav
      aria-label="Seções da tribo"
      className="sticky top-14 sm:top-[72px] z-40 border-b border-border/60 bg-background/90 backdrop-blur-xl supports-[backdrop-filter]:bg-background/80 md:hidden"
    >
      <div className="container mx-auto px-4 sm:px-6">
        <div className="grid grid-cols-3 gap-1.5 py-2 sm:flex sm:gap-2 sm:py-3">
          {SECTIONS.map((section) => (
            <a
              key={section.id}
              href={`#${section.id}`}
              className={cn(
                "flex items-center justify-center min-w-0 px-2 py-2.5 sm:px-4 sm:py-2 rounded-full",
                "text-[10px] sm:text-xs font-bold uppercase tracking-wide sm:tracking-widest transition-all",
                active === section.id
                  ? "bg-primary text-primary-foreground shadow-glow"
                  : "text-muted-foreground hover:text-foreground hover:bg-card/60",
              )}
            >
              {section.label}
            </a>
          ))}
        </div>
      </div>
    </nav>
  );
}
