"use client";

// Ato 5: a identidade do app (`ecosystem_configs`) com prévia ao vivo, antes de salvar.
import { useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { toast } from "sonner";
import { uploadImage } from "@/lib/imob-app/api";
import { str, type Obj } from "@/lib/gestao/mapping";
import { loginVideoPrompt, logoPrompt } from "@/lib/gestao/prompts/positioning";
import { P } from "@/lib/gestao/product";
import { cn } from "@/lib/utils";
import { Btn, Card, Field, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { AiButton } from "../AiTools";
import { useSave } from "../mapping-parts";
import { Act, Kicker } from "../market/parts";
import { saveVisualIdentity, useVisualIdentity } from "../VisualIdentity";
import { contrast, DARK, inkOn, isHex } from "./model";

export function Showcase({ context, step, fallbackLogo, onLogoRemoved }: {
  context: string; step: number; fallbackLogo: string; onLogoRemoved: () => Promise<unknown>;
}) {
  const q = useVisualIdentity();
  return (
    <Act id="vitrine" step={step} title="Vitrine" question="Como a marca aparece?">
      <QueryState q={q} />
      {q.data && <Studio key={q.dataUpdatedAt} data={q.data} context={context} fallbackLogo={fallbackLogo} onLogoRemoved={onLogoRemoved} />}
    </Act>
  );
}

function Studio({ data, context, fallbackLogo, onLogoRemoved }: { data: Obj; context: string; fallbackLogo: string; onLogoRemoved: () => Promise<unknown> }) {
  const client = useQueryClient();
  const { busy, save } = useSave();
  const [uploading, setUploading] = useState(false);
  const [name, setName] = useState(str(data.displayName));
  const [color, setColor] = useState(str(data.primaryColor).replace("#", ""));
  const [logo, setLogo] = useState(str(data.logoUrl) || fallbackLogo);
  const [video, setVideo] = useState(str(data.videoUrl));
  const label = name || P.name;
  const shown = isHex(color) ? `#${color}` : P.primary;

  const upload = async (file: File | undefined, set: (url: string) => void) => {
    if (!file) return;
    setUploading(true);
    try {
      set(await uploadImage(file));
      toast.success("Arquivo enviado. Falta salvar.");
    } catch (e) {
      toast.error((e as Error).message);
    }
    setUploading(false);
  };

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    const hex = color.trim().replace("#", "");
    if (hex && !isHex(hex)) return void toast.error("A cor precisa ter 6 dígitos hexadecimais.");
    if (await save(() => saveVisualIdentity({ displayName: name.trim(), primaryColor: hex, logoUrl: logo.trim(), videoUrl: video.trim() }), "Identidade visual salva.")) {
      // Sem isto a logo antiga da ficha voltaria no lugar da removida.
      if (!logo.trim() && fallbackLogo) await onLogoRemoved();
      await client.invalidateQueries({ queryKey: ["visualIdentity", P.ecosystem] });
    }
  };

  return (
    <div className="grid gap-3 lg:grid-cols-[1fr_22rem]">
      <div className="space-y-3">
        <LoginPreview name={label} color={shown} logo={logo} video={video} />
        <div className="grid gap-3 sm:grid-cols-3">
          <Tile title="Ícone do app">
            <Icon name={label} color={shown} logo={logo} className="size-20 rounded-[1.4rem] text-3xl" />
            <span className="text-xs font-semibold">{label}</span>
          </Tile>
          <Tile title="Aba do navegador">
            <span className="flex items-center gap-2 rounded-t-lg border border-border bg-muted px-3 py-2 text-xs">
              <Icon name={label} color={shown} logo={logo} className="size-8 rounded-md text-sm" />
              {label}
            </span>
            <span className="text-[11px] text-muted-foreground">Favicon em 32 px</span>
          </Tile>
          <Contrast color={shown} />
        </div>
      </div>

      <Card>
        <form className="space-y-3" onSubmit={submit}>
          <Field label="Nome do app"><input className={inputClass} value={name} onChange={(e) => setName(e.target.value)} /></Field>
          <Field label="Cor primária (hex)">
            <div className="flex items-center gap-2">
              <input type="color" aria-label="Escolher cor" value={shown} onChange={(e) => setColor(e.target.value.slice(1).toUpperCase())}
                className="size-10 shrink-0 cursor-pointer rounded-lg border border-border bg-transparent" />
              <input className={inputClass} value={color} onChange={(e) => setColor(e.target.value.replace("#", ""))} />
            </div>
          </Field>
          <Field label="Logo">
            <input type="file" accept="image/*" disabled={uploading} className="w-full text-xs"
              onChange={(e) => { void upload(e.target.files?.[0], setLogo); e.target.value = ""; }} />
          </Field>
          {logo && <button type="button" onClick={() => setLogo("")} className="cursor-pointer text-xs text-muted-foreground underline hover:text-foreground">Remover logo</button>}
          <Field label="Vídeo do login">
            <input type="file" accept="video/*" disabled={uploading} className="w-full text-xs"
              onChange={(e) => { void upload(e.target.files?.[0], setVideo); e.target.value = ""; }} />
          </Field>
          <details className="text-sm">
            <summary className="cursor-pointer text-xs font-bold text-muted-foreground">Avançado: endereços</summary>
            <div className="mt-2 space-y-3">
              <Field label="Endereço da logo"><input className={inputClass} value={logo} onChange={(e) => setLogo(e.target.value)} /></Field>
              <Field label="Endereço do vídeo do login"><input className={inputClass} value={video} onChange={(e) => setVideo(e.target.value)} /></Field>
            </div>
          </details>
          <Btn type="submit" loading={busy || uploading} className="w-full">Salvar identidade</Btn>
          <div className="grid grid-cols-2 gap-2">
            <AiButton title={`Prompt da logo · ${label}`} label="Prompt da logo" prompt={() => logoPrompt(label, color, context)} />
            <AiButton title={`Prompt do vídeo de login · ${label}`} label="Prompt do vídeo" prompt={() => loginVideoPrompt(label, color, context)} />
          </div>
        </form>
      </Card>
    </div>
  );
}

function Icon({ name, color, logo, className }: { name: string; color: string; logo: string; className: string }) {
  return (
    <span className={cn("grid shrink-0 place-items-center overflow-hidden font-black", className)}
      style={logo ? { background: DARK } : { background: color, color: inkOn(color) }}>
      {logo
        // eslint-disable-next-line @next/next/no-img-element
        ? <img src={logo} alt="" className="size-4/5 object-contain" />
        : name.charAt(0).toUpperCase()}
    </span>
  );
}

/** Tela de login em miniatura, sempre escura como no app. */
function LoginPreview({ name, color, logo, video }: { name: string; color: string; logo: string; video: string }) {
  return (
    <div role="img" aria-label="Prévia da tela de login" className="relative grid min-h-96 place-items-center overflow-hidden rounded-2xl border border-border p-6"
      style={{ background: DARK }}>
      {video
        ? <video key={video} src={video} className="absolute inset-0 size-full object-cover opacity-70" muted loop autoPlay playsInline />
        : <div aria-hidden className="absolute inset-0" style={{ background: `radial-gradient(60% 60% at 50% 100%, ${color}55, transparent)` }} />}
      <div aria-hidden className="relative w-full max-w-64 space-y-3 rounded-2xl border border-white/10 bg-black/60 p-5 text-center text-white backdrop-blur">
        <Icon name={name} color={color} logo={logo} className="mx-auto size-16 rounded-2xl text-2xl" />
        <p className="text-lg font-black">{name}</p>
        <div className="rounded-lg border border-white/15 px-3 py-2 text-left text-xs text-white/50">E-mail</div>
        <div className="rounded-lg border border-white/15 px-3 py-2 text-left text-xs text-white/50">Senha</div>
        <div className="rounded-lg py-2 text-sm font-bold" style={{ background: color, color: inkOn(color) }}>Entrar</div>
      </div>
    </div>
  );
}

function Contrast({ color }: { color: string }) {
  const ratio = contrast(color, DARK);
  const good = ratio >= 3;
  return (
    <Tile title="Contraste no escuro">
      <span className="grid w-full place-items-center rounded-xl py-3 text-2xl font-black" style={{ background: DARK, color }}>Aa</span>
      <span className={cn("text-xs font-black", good ? "text-emerald-500" : "text-red-500")}>
        {good ? "Legível" : "Fraca"} · {ratio.toFixed(1)}:1
      </span>
    </Tile>
  );
}

function Tile({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <Card className="flex flex-col items-center justify-between gap-2 text-center">
      <Kicker>{title}</Kicker>
      {children}
    </Card>
  );
}
