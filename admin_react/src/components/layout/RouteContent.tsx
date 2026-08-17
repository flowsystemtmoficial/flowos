import { lazy, Suspense, useEffect, useState, type ReactNode } from "react";
import { useReducedMotion } from "@/hooks/use-reduced-motion";

const RouteContentMotion = lazy(() => import("@/components/layout/RouteContentMotion"));

type RouteContentProps = {
  routeKey: string;
  children: ReactNode;
};

/** Animated wrapper for main route content — defers framer-motion until after first paint. */
export function RouteContent({ routeKey, children }: RouteContentProps) {
  const reducedMotion = useReducedMotion();
  const [motionReady, setMotionReady] = useState(false);

  useEffect(() => {
    const id = requestAnimationFrame(() => setMotionReady(true));
    return () => cancelAnimationFrame(id);
  }, []);

  if (reducedMotion || !motionReady) {
    return <div>{children}</div>;
  }

  return (
    <Suspense fallback={<div>{children}</div>}>
      <RouteContentMotion routeKey={routeKey}>{children}</RouteContentMotion>
    </Suspense>
  );
}
