"use client";

import { useState } from "react";
import { Switch } from "@/components/ui/switch";
import { useAction, useTenant } from "@/lib/imob-app/queries";
import { cn } from "@/lib/utils";
import { THEME_KEY, applyTheme, useBrand } from "./Providers";
import { Card, Page } from "./ui";

export default function SettingsScreen() {
  const brand = useBrand();
  const tenant = useTenant().data;
  const { busy, save } = useAction();
  const [mode, setMode] = useState(() => (typeof window === "undefined" ? brand.themeMode : window.localStorage.getItem(THEME_KEY) || brand.themeMode));
  return (
    <Page title="Configurações" subtitle="Preferências deste aparelho">
      <div className="grid max-w-xl grid-cols-2 gap-3">
        {[["dark", "Escuro"], ["light", "Claro"]].map(([value, label]) => (
          <button key={value} type="button" className="cursor-pointer text-left" onClick={() => {
            window.localStorage.setItem(THEME_KEY, value);
            applyTheme(value);
            setMode(value);
          }}>
            <Card className={cn(mode === value && "border-2 border-primary")}>{label}</Card>
          </button>
        ))}
      </div>
      {tenant?.isManager && (
        <Card className="flex max-w-xl items-center justify-between gap-3">
          <div>
            <p className="text-sm font-semibold">Exigir aprovação de imóveis</p>
            <p className="text-xs text-muted-foreground">Imóvel novo de corretor só vai para o site depois que você aprovar.</p>
          </div>
          <Switch checked={!!tenant.requireApproval} disabled={busy} onCheckedChange={(required) => void save("setRequireApproval", { required })} />
        </Card>
      )}
      <Card className="max-w-xl text-sm text-muted-foreground">Atalhos: Ctrl+K busca, N novo atendimento, I novo imóvel.</Card>
    </Page>
  );
}
