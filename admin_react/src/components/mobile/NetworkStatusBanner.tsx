import { useEffect, useState } from "react";
import { Network } from "@capacitor/network";
import { WifiOff } from "lucide-react";
import { isNativeApp } from "@/lib/platform";

export function NetworkStatusBanner() {
  const [isOnline, setIsOnline] = useState(true);

  useEffect(() => {
    if (!isNativeApp()) {
      const handleOnline = () => setIsOnline(true);
      const handleOffline = () => setIsOnline(false);
      setIsOnline(navigator.onLine);
      window.addEventListener("online", handleOnline);
      window.addEventListener("offline", handleOffline);
      return () => {
        window.removeEventListener("online", handleOnline);
        window.removeEventListener("offline", handleOffline);
      };
    }

    let cancelled = false;

    void Network.getStatus().then((status) => {
      if (!cancelled) setIsOnline(status.connected);
    });

    const listener = Network.addListener("networkStatusChange", (status) => {
      setIsOnline(status.connected);
    });

    return () => {
      cancelled = true;
      void listener.then((handle) => handle.remove());
    };
  }, []);

  if (isOnline) return null;

  return (
    <div
      role="status"
      className="fixed top-0 left-0 right-0 z-[60] flex items-center justify-center gap-2 bg-amber-600 px-4 py-2 text-xs font-semibold text-white pt-safe-min-sm"
    >
      <WifiOff className="h-3.5 w-3.5 shrink-0" />
      Sem conexão — alguns dados podem estar desatualizados
    </div>
  );
}
