"use client";

import { Monitor, Moon, Sun } from "lucide-react";
import { cn } from "@/lib/utils";
import { useTheme } from "@/components/imobgrowth/app/Providers";
import { Card, Page } from "@/components/imobgrowth/app/ui";

const THEMES = [
  { value: "light", label: "Claro", hint: "Fundo claro", icon: Sun },
  { value: "dark", label: "Escuro", hint: "Fundo escuro", icon: Moon },
  { value: "system", label: "Automático", hint: "Segue o aparelho", icon: Monitor },
];

export function SettingsScreen() {
  const { mode, setMode } = useTheme();
  return (
    <Page title="Configurações" subtitle="Preferências deste navegador">
      <h2 className="text-sm font-semibold">Tema</h2>
      <div className="grid max-w-2xl gap-3 sm:grid-cols-3">
        {THEMES.map((t) => (
          <button key={t.value} type="button" aria-pressed={mode === t.value} className="cursor-pointer text-left" onClick={() => setMode(t.value)}>
            <Card className={cn("flex h-full items-center gap-3 border-2", mode === t.value && "border-primary")}>
              <t.icon className="size-5 shrink-0 text-primary" />
              <div>
                <p className="text-sm font-semibold">{t.label}</p>
                <p className="text-xs text-muted-foreground">{t.hint}</p>
              </div>
            </Card>
          </button>
        ))}
      </div>
    </Page>
  );
}
