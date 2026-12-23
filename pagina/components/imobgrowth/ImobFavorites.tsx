"use client";

// Imóveis favoritos do visitante, guardados só no navegador dele.
import { useCallback, useMemo, useSyncExternalStore, type MouseEvent } from "react";
import { Heart } from "lucide-react";

const listeners = new Set<() => void>();
const subscribe = (cb: () => void) => {
  listeners.add(cb);
  window.addEventListener("storage", cb);
  return () => {
    listeners.delete(cb);
    window.removeEventListener("storage", cb);
  };
};
const keyOf = (tenant: string) => `imob_favs_${tenant}`;
const read = (tenant: string) => {
  try {
    return localStorage.getItem(keyOf(tenant)) || "[]";
  } catch {
    return "[]";
  }
};

export function useFavorites(tenant: string) {
  const raw = useSyncExternalStore(subscribe, () => read(tenant), () => "[]");
  const favorites = useMemo(() => {
    try {
      const list = JSON.parse(raw);
      return new Set<string>(Array.isArray(list) ? list : []);
    } catch {
      return new Set<string>();
    }
  }, [raw]);
  const toggle = useCallback(
    (id: string) => {
      const next = new Set(favorites);
      if (!next.delete(id)) next.add(id);
      try {
        localStorage.setItem(keyOf(tenant), JSON.stringify([...next]));
      } catch {
        // navegação privada: sem favoritos
      }
      listeners.forEach((cb) => cb());
    },
    [favorites, tenant],
  );
  return { favorites, toggle };
}

export function FavoriteButton({ tenant, id, className = "", label = false }: { tenant: string; id: string; className?: string; label?: boolean }) {
  const { favorites, toggle } = useFavorites(tenant);
  const on = favorites.has(id);
  return (
    <button
      type="button"
      aria-pressed={on}
      aria-label={on ? "Remover dos favoritos" : "Salvar nos favoritos"}
      onClick={(e: MouseEvent) => {
        e.preventDefault();
        e.stopPropagation();
        toggle(id);
      }}
      className={className}
    >
      <Heart className={`h-4 w-4 ${on ? "fill-rose-500 text-rose-500" : ""}`} />
      {label && (on ? "Salvo" : "Favoritar")}
    </button>
  );
}
