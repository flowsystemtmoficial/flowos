"use client";

import { useState } from "react";
import { Switch } from "@/components/ui/switch";
import { useAction, useImob, useTenant } from "@/lib/imob-app/queries";
import type { WaStatus } from "@/lib/imob-app/types";
import { AiSettings } from "./Copilot";
import { Btn, Card, Page, Pill, QueryState } from "./ui";

export default function WhatsappScreen() {
  const manager = !!useTenant().data?.isManager;
  const [qr, setQr] = useState<string | null>(null);
  const status = useImob<WaStatus>("getWhatsapp", {}, { refetchInterval: qr ? 5000 : undefined });
  const { busy, save } = useAction();
  const s = status.data;
  const connected = s?.state === "open";

  async function connect(replace = false) {
    const out = await save<{ base64?: string }>("connectWhatsapp", { replace });
    if (out?.base64) setQr(out.base64.startsWith("data:") ? out.base64 : `data:image/png;base64,${out.base64}`);
  }

  return (
    <Page title="WhatsApp" subtitle="Atenda dentro da ficha do cliente">
      <QueryState q={status} />
      <div className="grid max-w-3xl gap-4 md:grid-cols-2">
        {s && (
          <Card className="space-y-3">
            <Pill color={connected ? "#34D399" : "#94A3B8"}>{connected ? "Conectado" : "Desconectado"}</Pill>
            {!s.available && <p className="text-sm text-muted-foreground">A conexão do WhatsApp ainda não está disponível neste servidor.</p>}
            {s.available && manager && (
              <>
                {qr && !connected && (
                  <>
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={qr} alt="QR Code do WhatsApp" className="size-56 rounded-lg bg-white p-2" />
                    <p className="text-xs text-muted-foreground">No celular: WhatsApp › Aparelhos conectados › Conectar aparelho.</p>
                  </>
                )}
                <div className="flex flex-wrap gap-2">
                  {!connected && <Btn loading={busy} onClick={() => void connect()}>{qr ? "Gerar outro QR" : "Conectar"}</Btn>}
                  {connected && <Btn variant="ghost" loading={busy} onClick={() => void connect(true)}>Trocar número</Btn>}
                  {connected && <Btn variant="danger" onClick={() => confirm("Desconectar o WhatsApp?") && void save("disconnectWhatsapp", {}, "Desconectado")}>Desconectar</Btn>}
                </div>
                <label className="flex items-center justify-between gap-3 text-sm">
                  Criar atendimento para número novo
                  <Switch checked={s.autoLead} disabled={busy} onCheckedChange={(enabled) => void save("setWhatsappAutoLead", { enabled })} />
                </label>
              </>
            )}
            {s.available && !manager && <p className="text-sm text-muted-foreground">O gestor conecta o número da imobiliária.</p>}
          </Card>
        )}
        <AiSettings manager={manager} />
      </div>
    </Page>
  );
}
