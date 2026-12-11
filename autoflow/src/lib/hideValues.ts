import { formatCurrency } from "@/lib/utils";

export const HIDE_VALUES_STORAGE_KEY = "autoflow-hide-values";
/** @deprecated Use HIDE_VALUES_STORAGE_KEY */
export const LEGACY_HIDE_VALUES_STORAGE_KEY = "fightflow-home-hide-values";

export const HIDDEN_CURRENCY_LABEL = "R$ ••••";

export function readHideValuesPreference(): boolean {
  if (typeof window === "undefined") return false;
  const current = localStorage.getItem(HIDE_VALUES_STORAGE_KEY);
  if (current !== null) return current === "true";
  const legacy = localStorage.getItem(LEGACY_HIDE_VALUES_STORAGE_KEY);
  if (legacy !== null) {
    localStorage.setItem(HIDE_VALUES_STORAGE_KEY, legacy);
    localStorage.removeItem(LEGACY_HIDE_VALUES_STORAGE_KEY);
    return legacy === "true";
  }
  return false;
}

export function displayCurrency(value: number, hideValues: boolean) {
  return hideValues ? HIDDEN_CURRENCY_LABEL : formatCurrency(value);
}

export function displayPercent(value: number, hideValues: boolean) {
  return hideValues ? "••%" : `${Math.round(value)}%`;
}
