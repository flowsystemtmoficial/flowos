import { Router } from "wouter";
import { PWAUpdater } from "@/components/PWAUpdater";
import { TooltipProvider } from "@/components/ui/tooltip";
import { AppRouter } from "@/router/AppRouter";
import { AppBootGate } from "@/components/AppBootGate";

import { ConvexClientProvider } from "@/components/ConvexClientProvider";
import { GoogleAuthProvider } from "@/components/auth/GoogleAuthProvider";
import { AuthProvider } from "@/hooks/use-auth";
import { StoreCartProvider } from "@/hooks/use-store-cart";
import { MobileCtProvider } from "@/providers/MobileCtProvider";
import { NativeCtGate } from "@/components/mobile/NativeCtGate";
import { NetworkStatusBanner } from "@/components/mobile/NetworkStatusBanner";
import { PushNotificationsBootstrap } from "@/components/PushNotificationsBootstrap";
import { PaymentApprovalFromNotification } from "@/components/PaymentApprovalFromNotification";
import { WebAnalytics } from "@/components/WebAnalytics";
import { ThemeProvider } from "@/hooks/use-theme";
import { SafeAreaProvider } from "@/providers/SafeAreaProvider";

export default function App() {
  return (
    <ConvexClientProvider>
      <GoogleAuthProvider>
        <Router base={import.meta.env.BASE_URL.replace(/\/$/, "")}>
          <ThemeProvider>
            <SafeAreaProvider>
              <AuthProvider>
                <StoreCartProvider>
                  <MobileCtProvider>
                    <PushNotificationsBootstrap />
                    <PaymentApprovalFromNotification />
                    <TooltipProvider>
                      <PWAUpdater />
                      <AppBootGate>
                        <NativeCtGate>
                          <NetworkStatusBanner />
                          <AppRouter />
                        </NativeCtGate>
                      </AppBootGate>
                      <WebAnalytics />
                    </TooltipProvider>
                  </MobileCtProvider>
                </StoreCartProvider>
              </AuthProvider>
            </SafeAreaProvider>
          </ThemeProvider>
        </Router>
      </GoogleAuthProvider>
    </ConvexClientProvider>
  );
}
