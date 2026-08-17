import { Preferences } from "@capacitor/preferences";
import { NativeBiometric } from "@capgo/capacitor-native-biometric";
import { isNativeApp } from "@/lib/platform";

const BIOMETRIC_TOKEN_KEY = "ff_biometric_session_token";
const BIOMETRIC_ENABLED_KEY = "ff_biometric_enabled";

export async function isBiometricAvailable(): Promise<boolean> {
  if (!isNativeApp()) return false;

  try {
    const result = await NativeBiometric.isAvailable();
    return result.isAvailable;
  } catch {
    return false;
  }
}

export async function enableBiometricLogin(sessionToken: string): Promise<boolean> {
  if (!isNativeApp()) return false;

  const available = await isBiometricAvailable();
  if (!available) return false;

  try {
    await NativeBiometric.verifyIdentity({
      reason: "Confirmar para ativar login biométrico",
      title: "FitFlow",
      subtitle: "Login rápido",
      description: "Use sua biometria para entrar mais rápido",
    });

    await Preferences.set({ key: BIOMETRIC_TOKEN_KEY, value: sessionToken });
    await Preferences.set({ key: BIOMETRIC_ENABLED_KEY, value: "true" });
    return true;
  } catch {
    return false;
  }
}

export async function disableBiometricLogin(): Promise<void> {
  await Preferences.remove({ key: BIOMETRIC_TOKEN_KEY });
  await Preferences.set({ key: BIOMETRIC_ENABLED_KEY, value: "false" });
}

export async function isBiometricLoginEnabled(): Promise<boolean> {
  if (!isNativeApp()) return false;
  const enabled = await Preferences.get({ key: BIOMETRIC_ENABLED_KEY });
  const token = await Preferences.get({ key: BIOMETRIC_TOKEN_KEY });
  return enabled.value === "true" && !!token.value;
}

export async function getBiometricSessionToken(): Promise<string | null> {
  if (!isNativeApp()) return null;

  const enabled = await isBiometricLoginEnabled();
  if (!enabled) return null;

  try {
    await NativeBiometric.verifyIdentity({
      reason: "Entrar no FitFlow",
      title: "FitFlow",
      subtitle: "Login biométrico",
      description: "Confirme sua identidade",
    });

    const stored = await Preferences.get({ key: BIOMETRIC_TOKEN_KEY });
    return stored.value ?? null;
  } catch {
    return null;
  }
}

export async function updateBiometricSessionToken(sessionToken: string): Promise<void> {
  const enabled = await isBiometricLoginEnabled();
  if (!enabled) return;
  await Preferences.set({ key: BIOMETRIC_TOKEN_KEY, value: sessionToken });
}
