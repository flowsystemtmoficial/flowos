import { useEffect } from "react";

/** Lenis smooth scroll, browser-only, disabled for reduced-motion users. */
export function SmoothScroll() {
  useEffect(() => {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    let raf = 0;
    let destroyed = false;
    let instance: { raf: (t: number) => void; destroy: () => void } | null = null;

    void (async () => {
      const { default: Lenis } = await import("lenis");
      if (destroyed) return;
      const lenis = new Lenis({
        duration: 1.15,
        smoothWheel: true,
        easing: (t: number) => 1 - Math.pow(1 - t, 3),
      });
      instance = {
        raf: (time: number) => lenis.raf(time),
        destroy: () => lenis.destroy(),
      };
      const loop = (time: number) => {
        instance?.raf(time);
        raf = requestAnimationFrame(loop);
      };
      raf = requestAnimationFrame(loop);
    })();

    return () => {
      destroyed = true;
      cancelAnimationFrame(raf);
      instance?.destroy();
    };
  }, []);

  return null;
}