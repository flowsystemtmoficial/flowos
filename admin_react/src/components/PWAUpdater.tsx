import { useEffect } from "react";
import { useRegisterSW } from "virtual:pwa-register/react";
import { isNativeApp, isNativeBuild } from "@/lib/platform";

function PWAUpdaterInner() {
  const {
    offlineReady: [offlineReady, setOfflineReady],
    needRefresh: [needRefresh],
    updateServiceWorker,
  } = useRegisterSW({
    onRegistered(r) {
      if (r) {
        setInterval(
          () => {
            r.update();
          },
          5 * 60 * 1000,
        );
      }
    },
    onRegisterError(error) {
      console.error("SW registration error", error);
    },
  });

  useEffect(() => {
    if (offlineReady) {
      setOfflineReady(false);
    }
  }, [offlineReady, setOfflineReady]);

  useEffect(() => {
    if (needRefresh) {
      void updateServiceWorker(true);
    }
  }, [needRefresh, updateServiceWorker]);

  return null;
}

export function PWAUpdater() {
  if (isNativeApp() || isNativeBuild()) {
    return null;
  }
  return <PWAUpdaterInner />;
}
