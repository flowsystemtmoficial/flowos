import type { ReactNode } from "react";
import { GoogleOAuthProvider } from "@react-oauth/google";
import { isGoogleLoginEnabled } from "@/lib/google-auth-config";

const googleClientId = import.meta.env.VITE_GOOGLE_CLIENT_ID?.trim() ?? "";

export function GoogleAuthProvider({ children }: { children: ReactNode }) {
  if (!isGoogleLoginEnabled() || !googleClientId) {
    return children;
  }

  return <GoogleOAuthProvider clientId={googleClientId}>{children}</GoogleOAuthProvider>;
}
