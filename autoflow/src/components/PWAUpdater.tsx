import { useEffect, useRef } from "react";
import { useRegisterSW } from "virtual:pwa-register/react";

const UPDATE_INTERVAL_MS = 5 * 60 * 1000;

function checkForUpdates(registration: ServiceWorkerRegistration | undefined) {
  void registration?.update();
}

export function PWAUpdater() {
  const registrationRef = useRef<ServiceWorkerRegistration | undefined>(undefined);
  const autoUpdateTriggeredRef = useRef(false);
  const reloadedForNewSwRef = useRef(false);

  const {
    offlineReady: [offlineReady, setOfflineReady],
    needRefresh: [needRefresh],
    updateServiceWorker,
  } = useRegisterSW({
    onRegistered(r) {
      registrationRef.current = r;
      checkForUpdates(r);
    },
    onRegisterError(error) {
      console.error("SW registration error", error);
    },
  });

  useEffect(() => {
    // Quando o SW novo assume o controle, recarrega para garantir
    // que o app passe a usar os assets novos imediatamente.
    if (!("serviceWorker" in navigator)) {
      return;
    }

    const onControllerChange = () => {
      if (reloadedForNewSwRef.current) return;
      reloadedForNewSwRef.current = true;
      window.location.reload();
    };

    navigator.serviceWorker.addEventListener("controllerchange", onControllerChange);
    return () => {
      navigator.serviceWorker.removeEventListener(
        "controllerchange",
        onControllerChange,
      );
    };
  }, []);

  useEffect(() => {
    const onVisibilityChange = () => {
      if (document.visibilityState === 'visible') {
        checkForUpdates(registrationRef.current);
      }
    };

    const onPageShow = () => checkForUpdates(registrationRef.current);
    const onFocus = () => checkForUpdates(registrationRef.current);

    document.addEventListener('visibilitychange', onVisibilityChange);
    window.addEventListener('pageshow', onPageShow);
    window.addEventListener('focus', onFocus);

    const intervalId = window.setInterval(() => {
      checkForUpdates(registrationRef.current);
    }, UPDATE_INTERVAL_MS);

    return () => {
      document.removeEventListener('visibilitychange', onVisibilityChange);
      window.removeEventListener('pageshow', onPageShow);
      window.removeEventListener('focus', onFocus);
      window.clearInterval(intervalId);
    };
  }, []);

  useEffect(() => {
    if (offlineReady) {
      setOfflineReady(false);
    }
  }, [offlineReady, setOfflineReady]);

  useEffect(() => {
    if (!needRefresh || autoUpdateTriggeredRef.current) return;
    autoUpdateTriggeredRef.current = true;
    void updateServiceWorker(true);
  }, [needRefresh, updateServiceWorker]);

  return null;
}
