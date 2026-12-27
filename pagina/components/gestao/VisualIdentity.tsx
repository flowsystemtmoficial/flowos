"use client";

// Identidade visual do app do ImobGrowth (`ecosystem_configs`): nome, cor, logo e vídeo do login.
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { toast } from "sonner";
import { mutate, query, uploadImage } from "@/lib/imob-app/api";
import { str, type Obj } from "@/lib/gestao/mapping";
import { loginVideoPrompt, logoPrompt } from "@/lib/gestao/prompts/positioning";
import { Btn, Field, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { AiButton } from "./AiTools";
import { Section, useSave } from "./mapping-parts";
import { P } from "@/lib/gestao/product";

const ECOSYSTEM = P.ecosystem;
const KEY = ["visualIdentity", ECOSYSTEM];
const load = () => query<Obj | null>("system:getConfigByEcosystem", { ecosystem: ECOSYSTEM });

/** A mutation regrava a linha inteira: o que não muda volta como está. */
export async function saveVisualIdentity(patch: Obj) {
  const current = await load();
  if (!current) throw new Error("Não deu para ler a identidade visual atual.");
  const { logoUrl, videoUrl, primaryColor, monthlyPrice, setupFee, marginPercent, agendaOsFeatures } = current;
  await mutate("system:updateEcosystemVisuals", {
    ecosystem: ECOSYSTEM, logoUrl, videoUrl, primaryColor, monthlyPrice, setupFee, marginPercent, agendaOsFeatures, ...patch,
  });
}

export const useVisualIdentity = () => useQuery({ queryKey: KEY, queryFn: load });

export function VisualIdentity({ context }: { context: string }) {
  const q = useVisualIdentity();
  return (
    <Section title="Identidade visual do app" hint="Nome, cor, logo e vídeo da tela de login">
      <QueryState q={q} />
      {q.data && <Form key={q.dataUpdatedAt} data={q.data} context={context} />}
    </Section>
  );
}

function Form({ data, context }: { data: Obj; context: string }) {
  const client = useQueryClient();
  const { busy, save } = useSave();
  const [uploading, setUploading] = useState(false);
  const [name, setName] = useState(str(data.displayName));
  const [color, setColor] = useState(str(data.primaryColor).replace("#", ""));
  const [logo, setLogo] = useState(str(data.logoUrl));
  const [video, setVideo] = useState(str(data.videoUrl));
  const label = name || `${P.name}`;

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
    if (hex && !/^[0-9a-f]{6}$/i.test(hex)) return void toast.error("A cor precisa ter 6 dígitos hexadecimais.");
    if (await save(() => saveVisualIdentity({ displayName: name.trim(), primaryColor: hex, logoUrl: logo.trim(), videoUrl: video.trim() }), "Identidade visual salva.")) {
      await client.invalidateQueries({ queryKey: KEY });
    }
  };

  return (
    <form className="space-y-3" onSubmit={submit}>
      <div className="grid gap-3 md:grid-cols-2">
        <Field label="Nome do app"><input className={inputClass} value={name} onChange={(e) => setName(e.target.value)} /></Field>
        <Field label="Cor primária (hex)">
          <div className="flex items-center gap-2">
            <span className="size-9 shrink-0 rounded-lg border border-border" style={{ background: /^[0-9a-f]{6}$/i.test(color) ? `#${color}` : "transparent" }} />
            <input className={inputClass} value={color} onChange={(e) => setColor(e.target.value)} />
          </div>
        </Field>
        <Field label="Endereço da logo">
          <input className={inputClass} value={logo} onChange={(e) => setLogo(e.target.value)} />
          <input type="file" accept="image/*" disabled={uploading} aria-label="Enviar logo" onChange={(e) => { void upload(e.target.files?.[0], setLogo); e.target.value = ""; }} />
        </Field>
        <Field label="Endereço do vídeo do login">
          <input className={inputClass} value={video} onChange={(e) => setVideo(e.target.value)} />
          <input type="file" accept="video/*" disabled={uploading} aria-label="Enviar vídeo" onChange={(e) => { void upload(e.target.files?.[0], setVideo); e.target.value = ""; }} />
        </Field>
      </div>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      {logo && <img src={logo} alt={`Logo ${label}`} className="h-20 w-auto rounded-lg" />}
      {video && <video src={video} className="h-40 rounded-lg" muted loop autoPlay playsInline />}
      <div className="flex flex-wrap gap-2">
        <Btn type="submit" loading={busy || uploading}>Salvar identidade</Btn>
        <AiButton title={`Prompt da logo · ${label}`} label="Prompt da logo" prompt={() => logoPrompt(label, color, context)} />
        <AiButton title={`Prompt do vídeo de login · ${label}`} label="Prompt do vídeo" prompt={() => loginVideoPrompt(label, color, context)} />
      </div>
    </form>
  );
}
