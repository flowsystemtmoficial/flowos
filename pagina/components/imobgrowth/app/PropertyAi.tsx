"use client";

import { Sparkles } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { useAction, useMyScreens } from "@/lib/imob-app/queries";
import { Btn, Card, inputClass } from "./ui";

const MAX_BYTES = 7 * 1024 * 1024;

const toBase64 = (file: File) =>
  new Promise<string>((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result).split(",")[1] ?? "");
    reader.onerror = () => reject(reader.error);
    reader.readAsDataURL(file);
  });

/** Lê texto, áudio, foto ou PDF e devolve os campos do cadastro. Não grava nada. */
export function FillWithAi({ onFields }: { onFields: (fields: Record<string, unknown>) => void }) {
  const { busy, save } = useAction();
  const [text, setText] = useState("");
  const [file, setFile] = useState<File | null>(null);

  async function fill() {
    if (file && file.size > MAX_BYTES) return void toast.error("O arquivo passa de 7 MB.");
    const out = await save<{ fields: Record<string, unknown> }>(
      "parseProperty",
      { text, ...(file ? { fileBase64: await toBase64(file), mimeType: file.type } : {}) },
      "Campos preenchidos. Confira antes de salvar.",
    );
    if (out) onFields(out.fields);
  }

  return (
    <Card className="space-y-2">
      <p className="flex items-center gap-2 text-sm font-semibold"><Sparkles className="size-4 text-primary" /> Preencher com IA</p>
      <textarea className={inputClass} rows={3} value={text} onChange={(e) => setText(e.target.value)}
        placeholder="Casa no centro, 3 quartos, 2 vagas, 350 mil. Ou anexe áudio, foto ou PDF (anúncio ou matrícula)." />
      <input type="file" accept="audio/*,image/jpeg,image/png,image/webp,application/pdf" className="text-xs"
        onChange={(e) => setFile(e.target.files?.[0] ?? null)} />
      <Btn variant="ghost" loading={busy} disabled={!text.trim() && !file} onClick={() => void fill()}>Preencher campos vazios</Btn>
    </Card>
  );
}

/** Legenda de Instagram ou rascunho de artigo a partir do imóvel já salvo. */
export function GeneratePost({ propertyId, coverUrl, manager }: { propertyId: string; coverUrl?: string; manager: boolean }) {
  const { busy, save } = useAction();
  const [caption, setCaption] = useState("");
  const blogOn = useMyScreens().allowed("blog");

  async function blog() {
    const post = await save<{ title: string; excerpt: string; body: string }>("generatePost", { propertyId, channel: "blog" });
    if (post) await save("savePost", { ...post, kind: "post", coverUrl: coverUrl ?? "", published: false }, "Rascunho salvo no Blog");
  }

  return (
    <Card className="space-y-2">
      <p className="flex items-center gap-2 text-sm font-semibold"><Sparkles className="size-4 text-primary" /> Gerar post</p>
      <p className="text-xs text-muted-foreground">Usa os dados já salvos do imóvel. Nada é publicado sozinho.</p>
      {caption && <textarea className={inputClass} rows={6} value={caption} onChange={(e) => setCaption(e.target.value)} />}
      <div className="flex flex-wrap gap-2">
        <Btn loading={busy} onClick={async () => {
          const out = await save<{ caption: string }>("generatePost", { propertyId, channel: "instagram" });
          if (out) setCaption(out.caption);
        }}>Legenda para Instagram</Btn>
        {manager && blogOn && <Btn variant="ghost" loading={busy} onClick={() => void blog()}>Artigo do blog</Btn>}
        {caption && <Btn variant="ghost" onClick={() => void navigator.clipboard.writeText(caption).then(() => toast.success("Legenda copiada"))}>Copiar</Btn>}
      </div>
    </Card>
  );
}
