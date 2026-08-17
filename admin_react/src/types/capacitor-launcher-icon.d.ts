import type { Plugin } from "@capacitor/core";

export interface LauncherIconPlugin extends Plugin {
  setAlias(options: { alias: string }): Promise<{ alias: string }>;
  reset(): Promise<{ alias: string }>;
  getCurrentAlias(): Promise<{ alias: string }>;
}

declare module "@capacitor/core" {
  interface PluginRegistry {
    LauncherIcon: LauncherIconPlugin;
  }
}
