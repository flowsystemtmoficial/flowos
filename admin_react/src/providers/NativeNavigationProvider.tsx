import { createContext, useContext, useMemo, type ReactNode } from "react";

type NativeNavigationContextValue = {
  enabled: boolean;
};

const NativeNavigationContext = createContext<NativeNavigationContextValue>({
  enabled: false,
});

export function useNativeNavigation(): NativeNavigationContextValue {
  return useContext(NativeNavigationContext);
}

/**
 * Native tab bar plugin is disabled: Android Material BottomNavigation crashes
 * with more than 5 tabs, and admin nav needs 7+. The web MobileBottomNav
 * (scrollable) is used instead.
 */
export function NativeNavigationProvider({ children }: { children: ReactNode }) {
  const contextValue = useMemo((): NativeNavigationContextValue => ({ enabled: false }), []);

  return (
    <NativeNavigationContext.Provider value={contextValue}>
      {children}
    </NativeNavigationContext.Provider>
  );
}
