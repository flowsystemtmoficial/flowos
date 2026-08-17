import { SocialLogin } from "@capgo/capacitor-social-login";
import { isNativeApp } from "@/lib/platform";

let nativeInitPromise: Promise<void> | null = null;

function getWebClientId(): string | undefined {
  return import.meta.env.VITE_GOOGLE_CLIENT_ID?.trim() || undefined;
}

function getIosClientId(): string | undefined {
  return import.meta.env.VITE_GOOGLE_IOS_CLIENT_ID?.trim() || undefined;
}

export async function ensureNativeGoogleSignInReady(): Promise<void> {
  if (!isNativeApp()) return;

  const webClientId = getWebClientId();
  if (!webClientId) {
    throw new Error("Login com Google não configurado neste ambiente.");
  }

  if (!nativeInitPromise) {
    nativeInitPromise = SocialLogin.initialize({
      google: {
        webClientId,
        iOSClientId: getIosClientId(),
        mode: "online",
      },
    }).then(() => undefined);
  }

  await nativeInitPromise;
}

export async function signInWithNativeGoogle(): Promise<string> {
  await ensureNativeGoogleSignInReady();

  const result = await SocialLogin.login({
    provider: "google",
    options: {
      scopes: ["email", "profile"],
    },
  });

  if (result.result.responseType !== "online" || !result.result.idToken) {
    throw new Error("Falha na autenticação com Google. Tente novamente.");
  }

  return result.result.idToken;
}
