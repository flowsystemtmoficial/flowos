import { useCallback, useEffect, useState } from "react";
import { GoogleLogin, type CredentialResponse } from "@react-oauth/google";
import { useAction } from "convex/react";
import { api } from "@convex/_generated/api";
import { Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { formatError, cn } from "@/lib/utils";
import { isNativeApp } from "@/lib/platform";
import type { AuthSessionResponse } from "@/lib/auth-session";
import { isGoogleLoginEnabled } from "@/lib/google-auth-config";
import { ensureNativeGoogleSignInReady, signInWithNativeGoogle } from "@/lib/google-auth-native";

export type GoogleLoginButtonProps = {
  subdomain?: string;
  disabled?: boolean;
  onSuccess: (result: AuthSessionResponse) => void | Promise<void>;
  onError?: (message: string) => void;
  className?: string;
};

function GoogleIcon() {
  return (
    <svg viewBox="0 0 24 24" className="h-5 w-5" aria-hidden="true">
      <path
        fill="#4285F4"
        d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z"
      />
      <path
        fill="#34A853"
        d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z"
      />
      <path
        fill="#FBBC05"
        d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93l2.85-2.22.81-.62z"
      />
      <path
        fill="#EA4335"
        d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z"
      />
    </svg>
  );
}

export function AuthDivider() {
  return (
    <div className="relative my-6">
      <div className="absolute inset-0 flex items-center">
        <span className="w-full border-t border-border/60" />
      </div>
      <div className="relative flex justify-center text-xs uppercase">
        <span className="bg-transparent px-3 text-muted-foreground font-medium tracking-wider">
          ou
        </span>
      </div>
    </div>
  );
}

export function GoogleLoginButton({
  subdomain,
  disabled = false,
  onSuccess,
  onError,
  className,
}: GoogleLoginButtonProps) {
  const loginWithGoogle = useAction(api.authGoogle.loginWithGoogle);
  const [isLoading, setIsLoading] = useState(false);
  const nativeMode = isNativeApp();
  const googleLoginEnabled = isGoogleLoginEnabled();

  const completeGoogleLogin = useCallback(
    async (idToken: string) => {
      setIsLoading(true);
      try {
        const result = await loginWithGoogle({
          idToken,
          subdomain,
        });
        await onSuccess(result);
      } catch (error: unknown) {
        const message = formatError(error) || "Falha na autenticação com Google. Tente novamente.";
        onError?.(message);
      } finally {
        setIsLoading(false);
      }
    },
    [loginWithGoogle, onError, onSuccess, subdomain],
  );

  useEffect(() => {
    if (nativeMode && googleLoginEnabled) {
      void ensureNativeGoogleSignInReady();
    }
  }, [nativeMode, googleLoginEnabled]);

  const handleWebSuccess = (response: CredentialResponse) => {
    if (!response.credential) {
      onError?.("Falha na autenticação com Google. Tente novamente.");
      return;
    }
    void completeGoogleLogin(response.credential);
  };

  const handleNativeClick = async () => {
    if (disabled || isLoading) return;
    setIsLoading(true);
    try {
      const idToken = await signInWithNativeGoogle();
      await completeGoogleLogin(idToken);
    } catch (error: unknown) {
      const message = formatError(error) || "Falha na autenticação com Google. Tente novamente.";
      onError?.(message);
      setIsLoading(false);
    }
  };

  if (!googleLoginEnabled) {
    return null;
  }

  if (nativeMode) {
    return (
      <Button
        type="button"
        variant="outline"
        className={cn("w-full h-12 rounded-xl font-semibold bg-background/80", className)}
        onClick={() => void handleNativeClick()}
        disabled={disabled || isLoading}
      >
        {isLoading ? (
          <>
            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
            Conectando...
          </>
        ) : (
          <>
            <GoogleIcon />
            <span className="ml-2">Continuar com Google</span>
          </>
        )}
      </Button>
    );
  }

  return (
    <div className={cn("w-full flex justify-center", className)}>
      {isLoading ? (
        <Button
          type="button"
          variant="outline"
          className="w-full h-12 rounded-xl font-semibold bg-background/80"
          disabled
        >
          <Loader2 className="mr-2 h-4 w-4 animate-spin" />
          Conectando...
        </Button>
      ) : (
        <GoogleLogin
          onSuccess={handleWebSuccess}
          onError={() => onError?.("Falha na autenticação com Google. Tente novamente.")}
          text="continue_with"
          theme="outline"
          size="large"
          width="100%"
          shape="rectangular"
        />
      )}
    </div>
  );
}

export function GoogleLoginSection(props: GoogleLoginButtonProps) {
  if (!isGoogleLoginEnabled()) {
    return null;
  }

  return (
    <>
      <AuthDivider />
      <GoogleLoginButton {...props} />
    </>
  );
}
