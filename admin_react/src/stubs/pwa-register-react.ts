/** Stub for native builds where vite-plugin-pwa is disabled. */
export function useRegisterSW(_options?: unknown) {
  return {
    offlineReady: [false, () => {}] as const,
    needRefresh: [false] as const,
    updateServiceWorker: async (_reloadPage?: boolean) => {},
  };
}
