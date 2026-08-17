import type { CapacitorConfig } from "@capacitor/cli";

const config: CapacitorConfig = {
  appId: "com.fightflowtmx.app",
  appName: "FightFlow",
  webDir: "dist",
  server: {
    androidScheme: "https",
  },
  plugins: {
    SocialLogin: {
      providers: {
        google: true,
      },
    },
    SystemBars: {
      style: "DARK",
      insetsHandling: "css",
    },
    PushNotifications: {
      presentationOptions: ["badge", "sound", "alert"],
    },
  },
};

export default config;
