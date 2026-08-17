import { createRoot } from "react-dom/client";
import App from "./App";
import { AppErrorBoundary } from "@/components/AppErrorBoundary";
import "./index.css";

// Remove o splash screen original do index.html O MAIS CEDO POSSÍVEL
const loadingSplash = document.getElementById("loading-splash");
if (loadingSplash) {
  loadingSplash.style.display = "none";
  loadingSplash.remove();
}

// Debug safe area insets
if (typeof window !== "undefined") {
  const logSafeArea = () => {
    const rootStyles = getComputedStyle(document.documentElement);
    console.log("🔍 [Safe Area Debug]");
    console.log("  --safe-area-inset-top:", rootStyles.getPropertyValue("--safe-area-inset-top"));
    console.log(
      "  --safe-area-inset-bottom:",
      rootStyles.getPropertyValue("--safe-area-inset-bottom"),
    );
    console.log("  --safe-area-inset-left:", rootStyles.getPropertyValue("--safe-area-inset-left"));
    console.log(
      "  --safe-area-inset-right:",
      rootStyles.getPropertyValue("--safe-area-inset-right"),
    );
    console.log("  --ff-safe-top:", rootStyles.getPropertyValue("--ff-safe-top"));
    console.log("  --ff-safe-bottom:", rootStyles.getPropertyValue("--ff-safe-bottom"));
  };

  logSafeArea();
  window.addEventListener("resize", logSafeArea);
  window.addEventListener("orientationchange", logSafeArea);
}

const root = createRoot(document.getElementById("root")!);
root.render(
  <AppErrorBoundary>
    <App />
  </AppErrorBoundary>,
);
