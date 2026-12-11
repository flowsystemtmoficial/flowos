import { useCallback, useEffect, useRef, useState } from "react";

export type AutoSaveStatus = "idle" | "saving" | "saved" | "error";

type UseAutoSaveOptions<T extends Record<string, unknown>> = {
  values: T;
  onSave: (values: T) => Promise<void>;
  enabled?: boolean;
  debounceMs?: number;
  validate?: (values: T) => boolean;
  resetKey?: string | number;
};

export function useAutoSave<T extends Record<string, unknown>>({
  values,
  onSave,
  enabled = true,
  debounceMs = 800,
  validate,
  resetKey,
}: UseAutoSaveOptions<T>) {
  const [saveStatus, setSaveStatus] = useState<AutoSaveStatus>("idle");

  const skipAutoSaveRef = useRef(true);
  const saveTimerRef = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
  const saveInFlightRef = useRef(false);
  const pendingSaveRef = useRef(false);
  const pendingOverridesRef = useRef<Partial<T> | undefined>(undefined);
  const savedStatusTimerRef = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
  const onSaveRef = useRef(onSave);
  const validateRef = useRef(validate);
  const valuesRef = useRef(values);

  onSaveRef.current = onSave;
  validateRef.current = validate;
  valuesRef.current = values;

  const runAutoSave = useCallback(
    async (overrides?: Partial<T>) => {
      if (!enabled) return;

      const snapshot = { ...valuesRef.current, ...overrides } as T;
      if (validateRef.current && !validateRef.current(snapshot)) return;

      if (saveInFlightRef.current) {
        pendingSaveRef.current = true;
        pendingOverridesRef.current = {
          ...pendingOverridesRef.current,
          ...overrides,
        } as Partial<T>;
        return;
      }

      saveInFlightRef.current = true;
      setSaveStatus("saving");

      try {
        await onSaveRef.current(snapshot);
        setSaveStatus("saved");
        if (savedStatusTimerRef.current) clearTimeout(savedStatusTimerRef.current);
        savedStatusTimerRef.current = setTimeout(() => setSaveStatus("idle"), 2000);
      } catch {
        setSaveStatus("error");
      } finally {
        saveInFlightRef.current = false;
        if (pendingSaveRef.current) {
          pendingSaveRef.current = false;
          const nextOverrides = pendingOverridesRef.current;
          pendingOverridesRef.current = undefined;
          if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
          saveTimerRef.current = setTimeout(() => {
            void runAutoSave(nextOverrides);
          }, 400);
        }
      }
    },
    [enabled],
  );

  const triggerSave = useCallback(
    (overrides?: Partial<T>) => {
      if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
      void runAutoSave(overrides);
    },
    [runAutoSave],
  );

  useEffect(() => {
    skipAutoSaveRef.current = true;
  }, [resetKey]);

  useEffect(() => {
    if (!enabled) return;

    if (skipAutoSaveRef.current) {
      skipAutoSaveRef.current = false;
      return;
    }

    if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
    saveTimerRef.current = setTimeout(() => {
      void runAutoSave();
    }, debounceMs);

    return () => {
      if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
    };
  }, [values, enabled, debounceMs, runAutoSave]);

  useEffect(() => {
    return () => {
      if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
      if (savedStatusTimerRef.current) clearTimeout(savedStatusTimerRef.current);
    };
  }, []);

  return { saveStatus, triggerSave };
}
