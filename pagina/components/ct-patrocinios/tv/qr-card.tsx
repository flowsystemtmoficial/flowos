"use client";

import { QRCodeCanvas } from "qrcode.react";
import { Instagram, Smartphone } from "lucide-react";
import { formatInstagramHandle } from "@/lib/ct-patrocinios";

type QRCardVariant = "instagram" | "app-download";

interface QRCardProps {
  url?: string | null;
  handle?: string | null;
  variant?: QRCardVariant;
  title?: string | null;
}

const QR_SIZE = 64;

export function QRCard({
  url,
  handle,
  variant = "instagram",
  title,
}: QRCardProps) {
  if (!url) return null;

  const isApp = variant === "app-download";
  const displayHandle = formatInstagramHandle(handle) ?? "Instagram";
  const headline = isApp ? "Baixe o App" : "Siga o CT";
  const subtitle = isApp ? title?.trim() || "Nosso App" : displayHandle;
  const Icon = isApp ? Smartphone : Instagram;

  return (
    <div className="flex items-center gap-3 rounded-lg border border-gold/20 bg-card/30 p-2.5">
      <div className="flex size-[76px] shrink-0 items-center justify-center overflow-hidden rounded-lg bg-white p-1.5 shadow-[0_0_30px_-8px_var(--gold-dim)]">
        <QRCodeCanvas
          value={url}
          size={QR_SIZE}
          level="M"
          bgColor="#ffffff"
          fgColor="#14121c"
          className="size-[64px]"
        />
      </div>
      <div className="min-w-0">
        <p className="flex items-center gap-2 text-xs font-semibold tracking-[0.25em] text-gold uppercase">
          <Icon className="h-4 w-4" />
          {headline}
        </p>
        <p className="font-display mt-0.5 truncate text-lg tracking-wider text-foreground">
          {subtitle}
        </p>
        <p className="mt-1 text-[10px] tracking-widest text-muted-foreground uppercase">
          Aponte a câmera
        </p>
      </div>
    </div>
  );
}
