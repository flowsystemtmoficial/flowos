import { AppErrorBoundary } from "@/components/AppErrorBoundary";
import { Router } from "wouter";
import { Toaster } from "@/components/ui/toaster";
import { PWAUpdater } from "@/components/PWAUpdater";
import { TooltipProvider } from "@/components/ui/tooltip";
import { AppRouter } from "@/router/AppRouter";
import { Analytics } from "@vercel/analytics/react";
import { SpeedInsights } from "@vercel/speed-insights/react";

import { ConvexClientProvider } from "@/components/ConvexClientProvider";
import { AuthProvider } from "@/hooks/use-auth";
import { useTheme } from "@/hooks/use-theme";

function DarkThemeEnforcer() {
  useTheme();
  return null;
}

export default function App() {
  return (
    <AppErrorBoundary>
      <ConvexClientProvider>
        <Router base={import.meta.env.BASE_URL.replace(/\/$/, "")}>
          <AuthProvider>
            <TooltipProvider>
              <DarkThemeEnforcer />
              <PWAUpdater />
              <AppRouter />
              <Toaster />
              <Analytics />
              <SpeedInsights />
            </TooltipProvider>
          </AuthProvider>
        </Router>
      </ConvexClientProvider>
    </AppErrorBoundary>
  );
}
