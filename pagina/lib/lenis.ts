import type Lenis from "lenis";

/** Singleton da instância do Lenis para permitir scrollTo a partir de qualquer componente. */
export const lenisStore: { current: Lenis | null } = { current: null };

export function scrollToId(id: string) {
  if (typeof document === "undefined") return;
  const el = document.getElementById(id);
  if (!el) return;
  if (lenisStore.current) {
    lenisStore.current.scrollTo(el, { offset: -72, duration: 1.6 });
  } else {
    el.scrollIntoView({ behavior: "smooth" });
  }
}
