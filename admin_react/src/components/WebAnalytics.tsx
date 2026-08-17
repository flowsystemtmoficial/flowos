import { lazy, Suspense, type ComponentType } from "react";

function EmptyAnalytics() {
  return null;
}

const WebAnalyticsBundle = lazy(
  (): Promise<{ default: ComponentType }> =>
    import.meta.env.VITE_NATIVE_BUILD === "true"
      ? Promise.resolve({ default: EmptyAnalytics })
      : import("@/components/WebAnalyticsBundle").then((m) => ({ default: m.default })),
);

export function WebAnalytics() {
  return (
    <Suspense fallback={null}>
      <WebAnalyticsBundle />
    </Suspense>
  );
}
