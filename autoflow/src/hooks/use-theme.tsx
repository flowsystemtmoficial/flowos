import { useEffect } from "react";

/** AutoFlow is dark-only; ensures the document root stays on the dark theme. */
export function useTheme() {
  useEffect(() => {
    const root = window.document.documentElement;
    root.classList.remove("light");
    root.classList.add("dark");
    localStorage.removeItem("fightflow_theme");
  }, []);

  return { theme: "dark" as const };
}
