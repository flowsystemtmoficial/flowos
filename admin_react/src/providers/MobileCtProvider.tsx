import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
  type ReactNode,
} from "react";
import { App as CapApp } from "@capacitor/app";
import { Preferences } from "@capacitor/preferences";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { BrandedLauncherWarningOverlay } from "@/components/mobile/BrandedLauncherWarningOverlay";
import {
  clearMobileCt,
  loadSavedMobileCt,
  parseDeepLinkCt,
  saveMobileCt,
  type SavedMobileCt,
} from "@/lib/mobile-ct-storage";
import {
  applyBrandedLauncher,
  applyCachedBrandedLauncher,
  previewBrandedLauncherChange,
  resetBrandedLauncher,
} from "@/lib/native-launcher-branding";
import { ctToSavedMobileCt } from "@/lib/post-login-ct";
import { isNativeApp } from "@/lib/platform";
import { useAuth } from "@/hooks/use-auth";

type MobileCtContextValue = {
  savedCt: SavedMobileCt | null;
  isLoading: boolean;
  isResolvingCt: boolean;
  ctResolutionFailed: boolean;
  selectCt: (unidade: SavedMobileCt) => Promise<void>;
  clearCt: () => Promise<void>;
};

const MobileCtContext = createContext<MobileCtContextValue | null>(null);
const LAUNCHER_DEFER_TOAST_SHOWN_KEY = "ff_launcher_defer_toast_shown";

export function useMobileCtContext(): MobileCtContextValue | null {
  return useContext(MobileCtContext);
}

export function MobileCtProvider({ children }: { children: ReactNode }) {
  const [savedCt, setSavedCt] = useState<SavedMobileCt | null>(null);
  const [isLoading, setIsLoading] = useState(isNativeApp());
  const [showLauncherWarning, setShowLauncherWarning] = useState(false);
  const [launcherWarningLogoUrl, setLauncherWarningLogoUrl] = useState<string | null>(null);
  const { user, token, isLoading: authLoading } = useAuth();
  const sessionCtIntentRef = useRef(false);
  const launcherApplyInProgressRef = useRef(false);
  const pendingLauncherOptionsRef = useRef<{
    subdomain: string;
    brandedLauncher: boolean;
  } | null>(null);

  const myCt = useQuery(
    api.cts.getMyCT,
    isNativeApp() && token && user && !savedCt ? { token } : "skip",
  );

  const ctBranding = useQuery(
    api.cts.getByDomain,
    isNativeApp() && savedCt
      ? {
          domain: savedCt.subdomain,
          isCustom: savedCt.isCustom,
          minimal: true,
        }
      : "skip",
  );

  const selectCt = useCallback(async (unidade: SavedMobileCt) => {
    sessionCtIntentRef.current = true;
    await saveMobileCt(unidade);
    setSavedCt(unidade);
  }, []);

  const clearCt = useCallback(async () => {
    sessionCtIntentRef.current = false;
    await clearMobileCt();
    setSavedCt(null);
    await resetBrandedLauncher();
  }, []);

  const handleLauncherWarningComplete = useCallback(() => {
    const options = pendingLauncherOptionsRef.current;
    pendingLauncherOptionsRef.current = null;
    setShowLauncherWarning(false);
    launcherApplyInProgressRef.current = false;

    if (!options) return;

    void (async () => {
      await Preferences.set({ key: LAUNCHER_DEFER_TOAST_SHOWN_KEY, value: "true" });
      await applyBrandedLauncher(options);
    })();
  }, []);

  useEffect(() => {
    if (!isNativeApp() || isLoading || authLoading) return;

    if (token || !savedCt || sessionCtIntentRef.current) return;

    void clearMobileCt().then(() => {
      setSavedCt(null);
    });
  }, [isLoading, authLoading, token, savedCt]);

  useEffect(() => {
    if (!isNativeApp()) return;

    document.body.classList.add("capacitor-native");

    let cancelled = false;

    void (async () => {
      await applyCachedBrandedLauncher();
      const stored = await loadSavedMobileCt();
      if (!cancelled) {
        setSavedCt(stored);
        setIsLoading(false);
      }
    })();

    return () => {
      cancelled = true;
      document.body.classList.remove("capacitor-native");
    };
  }, []);

  useEffect(() => {
    if (!isNativeApp() || savedCt || !myCt) return;
    void selectCt(ctToSavedMobileCt(myCt));
  }, [myCt, savedCt, selectCt]);

  useEffect(() => {
    if (!isNativeApp()) return;

    void CapApp.getLaunchUrl().then((result) => {
      if (result?.url) {
        const parsed = parseDeepLinkCt(result.url);
        if (parsed) {
          void selectCt(parsed);
        }
      }
    });

    const handleDeepLink = CapApp.addListener("appUrlOpen", (event) => {
      const parsed = parseDeepLinkCt(event.url);
      if (parsed) {
        void selectCt(parsed);
      }
    });

    return () => {
      void handleDeepLink.then((listener) => listener.remove());
    };
  }, [selectCt]);

  useEffect(() => {
    if (!isNativeApp()) return;
    if (launcherApplyInProgressRef.current) return;

    if (!token) {
      if (!savedCt) {
        void resetBrandedLauncher();
      }
      return;
    }

    if (!savedCt) {
      return;
    }

    if (ctBranding === undefined) return;

    if (ctBranding === null) {
      void resetBrandedLauncher();
      return;
    }

    const options = {
      subdomain: ctBranding.subdomain ?? savedCt.subdomain,
      brandedLauncher: !!ctBranding.brandedLauncher,
    };

    void (async () => {
      launcherApplyInProgressRef.current = true;

      try {
        const preview = await previewBrandedLauncherChange(options);

        if (preview.willChange && preview.isFirstTime) {
          const shown = await Preferences.get({ key: LAUNCHER_DEFER_TOAST_SHOWN_KEY });
          if (shown.value !== "true") {
            pendingLauncherOptionsRef.current = options;
            setLauncherWarningLogoUrl(ctBranding.logoUrl ?? null);
            setShowLauncherWarning(true);
            return;
          }
        }

        launcherApplyInProgressRef.current = false;
        await applyBrandedLauncher(options);
      } catch {
        launcherApplyInProgressRef.current = false;
      }
    })();
  }, [savedCt, token, ctBranding]);

  useEffect(() => {
    if (!isNativeApp()) return;

    const backListener = CapApp.addListener("backButton", ({ canGoBack }) => {
      if (canGoBack) {
        window.history.back();
      } else {
        void CapApp.exitApp();
      }
    });

    return () => {
      void backListener.then((listener) => listener.remove());
    };
  }, []);

  const needsCtResolution = isNativeApp() && !!token && !!user && !savedCt;
  const isResolvingCt = needsCtResolution && myCt === undefined;
  const ctResolutionFailed = needsCtResolution && myCt === null;

  const contextValue = useMemo(
    (): MobileCtContextValue => ({
      savedCt,
      isLoading,
      isResolvingCt,
      ctResolutionFailed,
      selectCt,
      clearCt,
    }),
    [savedCt, isLoading, isResolvingCt, ctResolutionFailed, selectCt, clearCt],
  );

  if (!isNativeApp()) {
    return <>{children}</>;
  }

  return (
    <MobileCtContext.Provider value={contextValue}>
      {children}
      {showLauncherWarning ? (
        <BrandedLauncherWarningOverlay
          logoUrl={launcherWarningLogoUrl}
          onComplete={handleLauncherWarningComplete}
        />
      ) : null}
    </MobileCtContext.Provider>
  );
}
