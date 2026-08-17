import { useEffect, useState } from "react";
import { useLocation } from "wouter";
import { useConvex } from "convex/react";
import { Fingerprint } from "lucide-react";
import { api } from "@convex/_generated/api";
import { Button } from "@/components/ui/button";
import { isNativeApp } from "@/lib/platform";
import { getBiometricSessionToken, isBiometricLoginEnabled } from "@/lib/biometric-auth";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { useMobileCtContext } from "@/providers/MobileCtProvider";
import {
  completePostLoginSession,
  isMainPlatformDomain,
  type LoginCtInfo,
} from "@/lib/post-login-ct";
import type { SavedMobileCt } from "@/lib/mobile-ct-storage";

function savedMobileCtToLoginCt(saved: SavedMobileCt): LoginCtInfo {
  if (saved.isCustom) {
    return {
      subdomain: saved.subdomain,
      customDomain: saved.subdomain,
      customDomainStatus: "active",
    };
  }
  return { subdomain: saved.subdomain };
}

export function BiometricLoginButton({
  withDivider = false,
  className,
}: {
  withDivider?: boolean;
  className?: string;
} = {}) {
  const { login, isLoading } = useAuth();
  const [, setLocation] = useLocation();
  const { toast } = useToast();
  const mobileCtx = useMobileCtContext();
  const convex = useConvex();
  const [available, setAvailable] = useState(false);

  useEffect(() => {
    void isBiometricLoginEnabled().then(setAvailable);
  }, []);

  if (!isNativeApp() || !available) return null;

  const handleBiometricLogin = async () => {
    const sessionToken = await getBiometricSessionToken();
    if (!sessionToken) {
      toast({
        variant: "destructive",
        title: "Biometria cancelada",
        description: "Não foi possível autenticar com biometria.",
      });
      return;
    }

    let unidade: LoginCtInfo | null = mobileCtx?.savedCt
      ? savedMobileCtToLoginCt(mobileCtx.savedCt)
      : null;

    if (!unidade) {
      const myCt = await convex.query(api.cts.getMyCT, { token: sessionToken });
      if (myCt?.subdomain) {
        unidade = {
          subdomain: myCt.subdomain,
          customDomain: myCt.customDomain,
          customDomainStatus: myCt.customDomainStatus,
        };
      }
    }

    const completed = await completePostLoginSession({
      sessionToken,
      unidade,
      login,
      setLocation,
      mobileCtx,
      isMainDomain: isMainPlatformDomain(),
      onMissingCt: () => {
        toast({
          variant: "destructive",
          title: "Conta sem academia",
          description:
            "Sua conta não está vinculada a uma academia. Entre em contato com o suporte.",
        });
      },
    });

    if (!completed) {
      return;
    }
  };

  return (
    <div className={className}>
      {withDivider && (
        <div className="relative my-4">
          <div className="absolute inset-0 flex items-center">
            <span className="w-full border-t border-white/10" />
          </div>
          <div className="relative flex justify-center text-xs uppercase tracking-widest">
            <span className="bg-card/90 px-3 text-muted-foreground">ou</span>
          </div>
        </div>
      )}
      <Button
        type="button"
        variant="outline"
        className="h-12 w-full rounded-xl border-white/10 bg-transparent hover:bg-white/5"
        disabled={isLoading}
        onClick={() => void handleBiometricLogin()}
      >
        <Fingerprint className="mr-2 h-4 w-4 text-orange-500" />
        Entrar com biometria
      </Button>
    </div>
  );
}
