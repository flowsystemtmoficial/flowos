import type { SavedMobileCt } from "@/lib/mobile-ct-storage";
import { isBiometricLoginEnabled, updateBiometricSessionToken } from "@/lib/biometric-auth";
import { isNativeApp } from "@/lib/platform";

export type LoginCtInfo = {
  subdomain: string;
  customDomain?: string;
  customDomainStatus?: "pending" | "active" | "none";
};

export function isMainPlatformDomain(
  hostname: string = typeof window !== "undefined" ? window.location.hostname : "",
): boolean {
  return (
    hostname === "www.fightflowtm.com.br" ||
    hostname === "fightflowtm.com.br" ||
    hostname === "localhost"
  );
}

export function ctToSavedMobileCt(unidade: LoginCtInfo): SavedMobileCt {
  if (unidade.customDomain?.trim() && unidade.customDomainStatus === "active") {
    return {
      subdomain: unidade.customDomain.trim().replace(/^https?:\/\//, ""),
      isCustom: true,
    };
  }
  return {
    subdomain: unidade.subdomain,
    isCustom: false,
  };
}

export function buildCtLoginUrl(unidade: LoginCtInfo): string {
  const protocol = window.location.protocol;
  const hostname = window.location.hostname;
  const port = window.location.port;

  if (unidade.customDomain?.trim() && unidade.customDomainStatus === "active") {
    return `${protocol}//${unidade.customDomain.trim().replace(/^https?:\/\//, "")}`;
  }

  if (unidade.customDomain) {
    return `${protocol}//${unidade.customDomain}`;
  }

  if (hostname.endsWith("localhost")) {
    return `${protocol}//${unidade.subdomain}.localhost${port ? `:${port}` : ""}`;
  }

  if (hostname.endsWith("fightflowtm.com.br")) {
    return `${protocol}//${unidade.subdomain}.fightflowtm.com.br`;
  }

  const parts = hostname.split(".");
  if (parts.length > 2) {
    parts[0] = unidade.subdomain;
    return `${protocol}//${parts.join(".")}${port ? `:${port}` : ""}`;
  }

  return `${protocol}//${unidade.subdomain}.${hostname}${port ? `:${port}` : ""}`;
}

export function buildCtAutoLoginUrl(
  unidade: LoginCtInfo,
  token: string,
  options?: { firstAccess?: boolean },
): string {
  const origin = new URL(buildCtLoginUrl(unidade)).origin;
  const params = new URLSearchParams({ token, autoLogin: "true" });
  if (options?.firstAccess) {
    params.set("firstAccess", "true");
  }

  return `${origin}/?${params.toString()}`;
}

type MobileCtSelector = {
  selectCt: (unidade: SavedMobileCt) => Promise<void>;
};

export type CompletePostLoginSessionOptions = {
  sessionToken: string;
  unidade: LoginCtInfo | null;
  login: (token: string) => void;
  setLocation: (path: string) => void;
  mobileCtx: MobileCtSelector | null;
  isMainDomain?: boolean;
  onMissingCt?: () => void;
};

export async function completePostLoginSession(
  options: CompletePostLoginSessionOptions,
): Promise<boolean> {
  const {
    sessionToken,
    unidade,
    login,
    setLocation,
    mobileCtx,
    isMainDomain = isMainPlatformDomain(),
    onMissingCt,
  } = options;

  if (!unidade) {
    onMissingCt?.();
    return false;
  }

  login(sessionToken);

  if (isNativeApp()) {
    if (mobileCtx) {
      await mobileCtx.selectCt(ctToSavedMobileCt(unidade));
    }
    const biometricEnabled = await isBiometricLoginEnabled();
    if (biometricEnabled) {
      await updateBiometricSessionToken(sessionToken);
    }
    setLocation("/");
    return true;
  }

  if (isMainDomain) {
    window.location.href = buildCtAutoLoginUrl(unidade, sessionToken);
    return true;
  }

  setLocation("/");
  return true;
}

export function redirectWebMustChangePassword(
  unidade: LoginCtInfo,
  setLocation: (path: string) => void,
): void {
  if (isNativeApp()) {
    setLocation("/login");
    return;
  }
  window.location.href = `${buildCtLoginUrl(unidade)}/login`;
}
