"use client";

// Prompt para uma IA externa, importação da resposta e exportação do que a tela mostra.
import { useState } from "react";
import { toast } from "sonner";
import { Btn, Modal, copy, inputClass } from "../app/ui";
import { useSave } from "./mapping-parts";

export function AiButton({ title, prompt, onImport, allowReplace, label = "Prompt IA e importação", hint }: {
  title: string;
  prompt: () => string;
  /** Lança erro quando a resposta não serve. Devolve a mensagem de sucesso. */
  onImport?: (text: string, replace: boolean) => Promise<string>;
  allowReplace?: boolean;
  label?: string;
  hint?: string;
}) {
  const [open, setOpen] = useState(false);
  return (
    <>
      <Btn variant="ghost" onClick={() => setOpen(true)}>{label}</Btn>
      {open && <AiModal title={title} prompt={prompt()} onImport={onImport} allowReplace={allowReplace} hint={hint} onClose={() => setOpen(false)} />}
    </>
  );
}

function AiModal({ title, prompt, onImport, allowReplace, hint, onClose }: {
  title: string; prompt: string; onImport?: (text: string, replace: boolean) => Promise<string>; allowReplace?: boolean; hint?: string; onClose: () => void;
}) {
  const [text, setText] = useState("");
  const [replace, setReplace] = useState(false);
  const { busy, save } = useSave();

  const send = async () => {
    let message = "Importado.";
    const ok = await save(async () => (message = await onImport!(text, replace)), "");
    if (!ok) return;
    toast.success(message);
    onClose();
  };

  return (
    <Modal open onClose={onClose} title={title} wide>
      <div className="space-y-3">
        {hint && <p className="text-sm text-muted-foreground">{hint}</p>}
        <textarea className={`${inputClass} font-mono text-xs`} rows={10} readOnly value={prompt} aria-label="Prompt" />
        <Btn onClick={() => void copy(prompt, (m) => toast.success(m))}>Copiar prompt</Btn>
        {onImport && (
          <>
            <textarea className={inputClass} rows={8} placeholder="Cole aqui a resposta da IA" aria-label="Resposta da IA" value={text} onChange={(e) => setText(e.target.value)} />
            {allowReplace && (
              <label className="flex cursor-pointer items-center gap-2 text-sm">
                <input type="checkbox" className="size-4" checked={replace} onChange={(e) => setReplace(e.target.checked)} />
                Substituir o que já está preenchido (senão só completa)
              </label>
            )}
            <Btn loading={busy} disabled={!text.trim()} onClick={() => void send()}>Importar</Btn>
          </>
        )}
      </div>
    </Modal>
  );
}

function download(name: string, type: string, content: string) {
  const url = URL.createObjectURL(new Blob([content], { type }));
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  a.click();
  URL.revokeObjectURL(url);
}

/** Imprime o texto numa janela própria; "Salvar como PDF" é a impressora do navegador. */
function print(title: string, markdown: string) {
  const win = window.open("", "_blank");
  if (!win) return void toast.error("Libere os pop-ups para gerar o PDF.");
  win.document.title = title;
  const pre = win.document.createElement("pre");
  pre.style.cssText = "white-space:pre-wrap;font:14px/1.5 system-ui,sans-serif";
  pre.textContent = markdown;
  win.document.body.append(pre);
  win.print();
}

/** `body` vazio = não há o que exportar. */
export function ExportButton({ title, name, body, json }: { title: string; name: string; body: string; json?: unknown }) {
  const [open, setOpen] = useState(false);
  const markdown = `# ${title}\n\n${body.trim()}\n`;
  const file = `${name.toLowerCase().replace(/[^a-z0-9à-ú]+/g, "_").replace(/^_+|_+$/g, "") || "exportacao"}_${new Date().toLocaleDateString("sv-SE")}`;
  return (
    <>
      <Btn variant="ghost" disabled={!body.trim()} onClick={() => setOpen(true)}>Exportar</Btn>
      <Modal open={open} onClose={() => setOpen(false)} title={`Exportar · ${title}`}>
        <div className="flex flex-col gap-2">
          <Btn variant="ghost" onClick={() => void copy(markdown, (m) => toast.success(m))}>Copiar texto</Btn>
          <Btn variant="ghost" onClick={() => download(`${file}.md`, "text/markdown", markdown)}>Baixar Markdown</Btn>
          {json !== undefined && <Btn variant="ghost" onClick={() => download(`${file}.json`, "application/json", JSON.stringify(json, null, 2))}>Baixar JSON</Btn>}
          <Btn variant="ghost" onClick={() => print(title, markdown)}>PDF (imprimir)</Btn>
        </div>
      </Modal>
    </>
  );
}
