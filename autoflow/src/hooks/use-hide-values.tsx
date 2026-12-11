import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react";
import {
  HIDE_VALUES_STORAGE_KEY,
  readHideValuesPreference,
} from "@/lib/hideValues";

type HideValuesContextType = {
  hideValues: boolean;
  setHideValues: (value: boolean) => void;
  toggleHideValues: () => void;
};

const HideValuesContext = createContext<HideValuesContextType | undefined>(
  undefined,
);

export function HideValuesProvider({ children }: { children: ReactNode }) {
  const [hideValues, setHideValuesState] = useState(readHideValuesPreference);

  useEffect(() => {
    localStorage.setItem(HIDE_VALUES_STORAGE_KEY, String(hideValues));
  }, [hideValues]);

  const setHideValues = useCallback((value: boolean) => {
    setHideValuesState(value);
  }, []);

  const toggleHideValues = useCallback(() => {
    setHideValuesState((prev) => !prev);
  }, []);

  return (
    <HideValuesContext.Provider
      value={{ hideValues, setHideValues, toggleHideValues }}
    >
      {children}
    </HideValuesContext.Provider>
  );
}

export function useHideValues() {
  const ctx = useContext(HideValuesContext);
  if (!ctx) {
    throw new Error("useHideValues must be used within HideValuesProvider");
  }
  return ctx;
}
