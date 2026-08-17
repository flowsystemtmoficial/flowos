import { useEffect, type ReactNode } from "react";
import { isNativeApp } from "@/lib/platform";

function updateSafeAreaVariables() {
  const root = document.documentElement;

  // Set all safe area insets to 0px to avoid extra padding
  root.style.setProperty("--safe-area-inset-top", "0px");
  root.style.setProperty("--safe-area-inset-bottom", "0px");
  root.style.setProperty("--safe-area-inset-left", "0px");
  root.style.setProperty("--safe-area-inset-right", "0px");
  root.style.setProperty("--ff-safe-top", "0px");
  root.style.setProperty("--ff-safe-bottom", "0px");
  root.style.setProperty("--ff-safe-left", "0px");
  root.style.setProperty("--ff-safe-right", "0px");

  console.log("✅ [SafeAreaProvider] Reset all safe area variables to 0px");
}

export function SafeAreaProvider({ children }: { children: ReactNode }) {
  useEffect(() => {
    if (!isNativeApp()) return;

    // Update on initial load
    updateSafeAreaVariables();

    // Update on resize or orientation change
    const handleUpdate = () => {
      updateSafeAreaVariables();
    };

    window.addEventListener("resize", handleUpdate);
    window.addEventListener("orientationchange", handleUpdate);

    // Also check again after a short delay in case SystemBars plugin needs time
    const timer = setTimeout(updateSafeAreaVariables, 500);

    return () => {
      window.removeEventListener("resize", handleUpdate);
      window.removeEventListener("orientationchange", handleUpdate);
      clearTimeout(timer);
    };
  }, []);

  return <>{children}</>;
}
