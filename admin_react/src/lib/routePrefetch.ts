/** Prefetch de chunks de rota em hover/focus e quando visível na navegação. */

const prefetched = new Set<string>();

function prefetchOnce(key: string, loader: () => Promise<unknown>) {
  if (prefetched.has(key)) return;
  prefetched.add(key);
  void loader();
}

export const routePrefetchHandlers = {} as const;

export function prefetchRouteForHref(href: string) {
  // All specific page prefetches were moved to Flutter or deleted
}

/** Prefetch quando item de navegação entra no viewport (mobile bottom nav). */
export function prefetchRouteWhenVisible(
  href: string,
  element: Element | null,
  prefetch?: (href: string) => void,
) {
  const runPrefetch = prefetch ?? prefetchRouteForHref;

  if (!element || typeof IntersectionObserver === "undefined") {
    runPrefetch(href);
    return () => {};
  }

  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          runPrefetch(href);
          observer.disconnect();
        }
      }
    },
    { rootMargin: "120px" },
  );

  observer.observe(element);
  return () => observer.disconnect();
}
