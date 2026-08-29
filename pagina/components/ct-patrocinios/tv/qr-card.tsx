"use client";

import { QRCodeSVG } from "qrcode.react";
import { Camera } from "lucide-react";

interface QRCardProps {
  url?: string | null;
  handle?: string | null;
}

export function QRCard({ url, handle }: QRCardProps) {
  if (!url) return null;

  const displayHandle = handle?.trim() || "Instagram";

  return (
    <div className="flex items-center gap-4">
      <div className="rounded-lg bg-foreground p-2.5 shadow-[0_0_30px_-8px_var(--gold-dim)]">
        <QRCodeSVG value={url} size={92} bgColor="transparent" fgColor="#14121c" />
      </div>
      <div>
        <p className="flex items-center gap-2 text-sm font-semibold tracking-[0.25em] text-gold uppercase">
          <Camera className="h-4 w-4" />
          Siga o CT
        </p>
        <p className="font-display mt-1 text-2xl tracking-wider text-foreground">{displayHandle}</p>
        <p className="mt-1 text-xs tracking-widest text-muted-foreground uppercase">
          Aponte a câmera
        </p>
      </div>
    </div>
  );
}
