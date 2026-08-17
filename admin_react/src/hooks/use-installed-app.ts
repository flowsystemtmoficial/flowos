import { useEffect, useState } from "react";
import { isInstalledApp } from "@/lib/platform";

export function useInstalledApp(): boolean {
  const [installed, setInstalled] = useState(false);

  useEffect(() => {
    setInstalled(isInstalledApp());

    const mediaQuery = window.matchMedia("(display-mode: standalone)");
    const handleChange = () => setInstalled(isInstalledApp());
    mediaQuery.addEventListener("change", handleChange);
    return () => mediaQuery.removeEventListener("change", handleChange);
  }, []);

  return installed;
}
