import { useCallback, useEffect, useState } from "react";
import { ArrowRight, Menu, X } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useLocation } from "wouter";
import { cn } from "@/lib/utils";
import { FightFlowLogo } from "@/components/FightFlowLogo";
import { navigateToAppFlutter } from "@/lib/appFlutterUrl";
import {
  MAIN_LANDING_HEADER_LINKS,
  MAIN_LANDING_SECTION_IDS,
  scrollToMainLandingSection,
} from "@/lib/mainLandingNav";

export function Header() {
  const [scrolled, setScrolled] = useState(false);
  const [open, setOpen] = useState(false);
  const [activeSection, setActiveSection] = useState<string>("top");
  const [, setLocation] = useLocation();

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 24);
    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    return () => window.removeEventListener("scroll", onScroll);
  }, []);

  useEffect(() => {
    const elements = MAIN_LANDING_SECTION_IDS.map((id) => document.getElementById(id)).filter(
      Boolean,
    ) as HTMLElement[];

    if (elements.length === 0) return;

    const observer = new IntersectionObserver(
      (entries) => {
        const visible = entries
          .filter((e) => e.isIntersecting)
          .sort((a, b) => b.intersectionRatio - a.intersectionRatio);
        if (visible[0]?.target.id) {
          setActiveSection(visible[0].target.id);
        }
      },
      { rootMargin: "-40% 0px -45% 0px", threshold: [0, 0.25, 0.5] },
    );

    elements.forEach((el) => observer.observe(el));
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    document.body.style.overflow = open ? "hidden" : "";
    return () => {
      document.body.style.overflow = "";
    };
  }, [open]);

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") setOpen(false);
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, []);

  const navigateTo = useCallback((href: string) => {
    setOpen(false);
    scrollToMainLandingSection(href);
  }, []);

  return (
    <>
      <header
        className={cn(
          "fixed inset-x-0 top-0 z-50 transition-all duration-500",
          scrolled ? "px-3 pt-3 md:px-6" : "px-0 pt-0",
        )}
      >
        <div
          className={cn(
            "mx-auto flex max-w-7xl items-center justify-between transition-all duration-500",
            scrolled
              ? "h-14 rounded-2xl border border-border bg-background/75 px-4 shadow-deep backdrop-blur-xl md:px-6"
              : "h-16 border-b border-transparent px-4 md:h-[4.5rem] md:px-8",
          )}
        >
          <a
            href="/"
            onClick={(e) => {
              e.preventDefault();
              navigateTo("#top");
            }}
            className="flex shrink-0 items-center"
          >
            <FightFlowLogo
              className={cn(
                "transition-all duration-300",
                scrolled ? "h-9 md:h-10" : "h-11 md:h-12",
              )}
            />
          </a>

          <nav
            className="hidden items-center gap-0.5 rounded-xl bg-secondary/60 p-1 xl:flex"
            aria-label="Navegação principal"
          >
            {MAIN_LANDING_HEADER_LINKS.map((l) => {
              const isActive = activeSection === l.id;
              return (
                <a
                  key={l.href}
                  href={l.href}
                  onClick={(e) => {
                    e.preventDefault();
                    navigateTo(l.href);
                  }}
                  className={cn(
                    "relative rounded-lg px-3 py-2 text-sm font-medium transition-all duration-200 2xl:px-4",
                    isActive
                      ? "bg-card text-foreground shadow-sm"
                      : "text-muted-foreground hover:text-foreground",
                  )}
                >
                  {l.label}
                  {isActive && (
                    <span className="absolute inset-x-2 -bottom-0.5 h-0.5 rounded-full bg-primary xl:inset-x-3" />
                  )}
                </a>
              );
            })}
          </nav>

          <div className="hidden items-center gap-2 xl:flex">
            <Button
              variant="ghost"
              size="sm"
              className="rounded-xl font-medium text-muted-foreground hover:bg-secondary hover:text-foreground"
              onClick={() => navigateToAppFlutter("/login")}
            >
              Entrar
            </Button>
            <Button
              size="sm"
              className="group rounded-xl border-0 bg-primary font-bold text-black btn-glow hover:bg-primary-hover"
              onClick={() => navigateToAppFlutter()}
            >
              Teste grátis
              <ArrowRight className="ml-1.5 h-3.5 w-3.5 transition-transform group-hover:translate-x-0.5" />
            </Button>
          </div>

          <button
            type="button"
            aria-label={open ? "Fechar menu" : "Abrir menu"}
            aria-expanded={open}
            onClick={() => setOpen((v) => !v)}
            className="grid h-10 w-10 place-items-center rounded-xl border border-border bg-card transition-colors hover:border-primary/30 xl:hidden"
          >
            {open ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
          </button>
        </div>
      </header>

      <div
        className={cn(
          "fixed inset-0 z-40 bg-background/60 backdrop-blur-sm transition-opacity duration-300 xl:hidden",
          open ? "opacity-100 pointer-events-auto" : "opacity-0 pointer-events-none",
        )}
        onClick={() => setOpen(false)}
        aria-hidden={!open}
      />

      <div
        className={cn(
          "fixed inset-x-0 top-0 z-40 border-b border-border bg-background/95 backdrop-blur-xl transition-all duration-300 xl:hidden",
          open ? "translate-y-0 opacity-100" : "-translate-y-full opacity-0 pointer-events-none",
        )}
      >
        <div className="mx-auto max-w-7xl px-4 pb-6 pt-[4.5rem]">
          <nav className="flex flex-col gap-1" aria-label="Navegação mobile">
            {MAIN_LANDING_HEADER_LINKS.map((l, i) => {
              const isActive = activeSection === l.id;
              return (
                <a
                  key={l.href}
                  href={l.href}
                  onClick={(e) => {
                    e.preventDefault();
                    navigateTo(l.href);
                  }}
                  className={cn(
                    "flex items-center justify-between rounded-xl px-4 py-3.5 text-base font-medium transition-all",
                    isActive
                      ? "bg-primary-soft text-primary"
                      : "text-muted-foreground hover:bg-secondary hover:text-foreground",
                  )}
                  style={{ transitionDelay: open ? `${i * 40}ms` : "0ms" }}
                >
                  {l.label}
                  {isActive && <span className="h-2 w-2 rounded-full bg-primary shadow-glow" />}
                </a>
              );
            })}
          </nav>

          <div className="mt-6 flex flex-col gap-3 border-t border-border pt-6">
            <Button
              variant="outline"
              size="lg"
              className="w-full rounded-xl border-border bg-secondary font-medium"
              onClick={() => {
                setOpen(false);
                navigateToAppFlutter("/login");
              }}
            >
              Entrar
            </Button>
            <Button
              size="lg"
              className="group w-full rounded-xl border-0 bg-primary font-bold text-black btn-glow"
              onClick={() => {
                setOpen(false);
                navigateToAppFlutter();
              }}
            >
              Começar teste grátis — 14 dias
              <ArrowRight className="ml-2 h-4 w-4 transition-transform group-hover:translate-x-1" />
            </Button>
            <p className="text-center text-xs text-muted-foreground">
              Sem cartão · Cancele quando quiser
            </p>
          </div>
        </div>
      </div>
    </>
  );
}
