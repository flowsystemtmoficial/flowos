import { useEffect } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { AuthWordmark } from "@/components/auth/AuthMarketingPanel";
import { OnboardingChatFlow } from "@/components/onboarding/OnboardingChatFlow";
import { PLATFORM_NAME } from "@/lib/platform";
import { Loader2 } from "lucide-react";

export default function Onboarding() {
  const { token } = useAuth();

  const dashboard = useQuery(
    api.onboarding.getDashboard,
    token ? { token } : "skip",
  );

  const ensureStarted = useMutation(api.onboarding.ensureStarted);

  useEffect(() => {
    document.title = `Configuração inicial — ${PLATFORM_NAME}`;
  }, []);

  useEffect(() => {
    if (!token) return;
    void ensureStarted({ token });
  }, [token, ensureStarted]);

  if (!dashboard) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-background">
        <Loader2 className="h-8 w-8 animate-spin text-primary" />
      </div>
    );
  }

  return (
    <div className="flex h-screen flex-col bg-background">
      <header className="shrink-0 border-b border-border px-6 py-4 flex items-center">
        <AuthWordmark />
      </header>

      <main className="flex flex-1 min-h-0 flex-col">
        <OnboardingChatFlow />
      </main>
    </div>
  );
}
