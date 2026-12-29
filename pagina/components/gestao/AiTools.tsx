"use client";

// Prompt para uma IA externa, importação da resposta e exportação do que a tela mostra.
import { Check, ClipboardPaste, Copy, ExternalLink, Layers, Replace, Sparkles } from "lucide-react";
import { createContext, useContext, useState, type ReactNode } from "react";
import { toast } from "sonner";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { extractAiJson } from "@/lib/gestao/ai";
import { useRegionBlock } from "@/lib/gestao/regiao";
import { cn } from "@/lib/utils";
import { Btn, Modal, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { useSave } from "./mapping-parts";

/** Contexto posto no começo de todo prompt da árvore (ex.: a Empresa, nas telas do Produto). */
export const PromptBrief = createContext<() => string>(() => "");

export function AiButton({ title, prompt, onImport, allowReplace, label = "Prompt IA e importação", hint, header }: {
  title: string;
  prompt: () => string;
  /** Lança erro quando a resposta não serve. Devolve a mensagem de sucesso. */
  onImport?: (text: string, replace: boolean) => Promise<string>;
  allowReplace?: boolean;
  label?: string;
  hint?: string;
  /** Faixa extra no topo do modal (ex.: o mapa dos 5 anos da Odisseia). */
  header?: ReactNode;
}) {
  const [open, setOpen] = useState(false);
  const brief = useContext(PromptBrief);
  const region = useRegionBlock();
  return (
    <>
      <Btn variant="ghost" onClick={() => setOpen(true)}>{label}</Btn>
      {open && <AiModal title={title} prompt={region + brief() + prompt()} onImport={onImport} allowReplace={allowReplace} hint={hint} header={header} onClose={() => setOpen(false)} />}
    </>
  );
}

const AI_LINKS = [["Claude", "https://claude.ai/new"], ["ChatGPT", "https://chatgpt.com/"]] as const;

const MODES = [
  { replace: false, icon: Layers, title: "Completar lacunas", text: "Mantém o que já existe e preenche o que falta.", on: "border-primary bg-primary/10" },
  { replace: true, icon: Replace, title: "Substituir o plano", text: "Troca o que está preenchido pela resposta.", on: "border-amber-500 bg-amber-500/10" },
] as const;

/** `current` é a etapa em andamento; as anteriores aparecem concluídas. */
function Mission({ steps, current }: { steps: string[]; current: number }) {
  return (
    <ol className="flex items-center gap-2">
      {steps.map((step, i) => (
        <li key={step} className={cn("flex items-center gap-2", i > 0 && "flex-1")}>
          {i > 0 && <span aria-hidden className={cn("h-px flex-1 transition-colors", i <= current ? "bg-primary" : "bg-border")} />}
          <span aria-current={i === current ? "step" : undefined}
            className={cn("flex size-7 shrink-0 items-center justify-center rounded-full border text-xs font-bold transition-colors",
              i < current ? "border-primary bg-primary text-primary-foreground" : i === current ? "border-primary text-primary ring-4 ring-primary/20" : "border-border text-muted-foreground")}>
            {i < current ? <Check className="size-4" /> : i + 1}
          </span>
          <span className={cn("text-xs font-semibold", i > current && "text-muted-foreground", i !== current && "hidden sm:inline")}>{step}</span>
        </li>
      ))}
    </ol>
  );
}

function AiModal({ title, prompt, onImport, allowReplace, hint, header, onClose }: {
  title: string; prompt: string; onImport?: (text: string, replace: boolean) => Promise<string>; allowReplace?: boolean; hint?: string; header?: ReactNode; onClose: () => void;
}) {
  const [text, setText] = useState("");
  const [replace, setReplace] = useState(false);
  const [copied, setCopied] = useState(false);
  const { busy, save } = useSave();

  // Só orienta: quem valida de verdade é o `onImport`.
  let detected = false;
  try {
    detected = !!text.trim() && !!extractAiJson(text);
  } catch {}

  const send = async () => {
    let message = "Importado.";
    const ok = await save(async () => (message = await onImport!(text, replace)), "");
    if (!ok) return;
    toast.success(message);
    onClose();
  };
  const copyPrompt = () => void copy(prompt, (m) => (setCopied(true), toast.success(m)));
  const paste = async () => {
    try {
      setText(await navigator.clipboard.readText());
    } catch {
      toast.error("O navegador bloqueou a área de transferência. Cole com Ctrl+V.");
    }
  };

  const steps = onImport ? ["Briefing", "Estratégia", "Execução"] : ["Briefing", "Estratégia"];
  const current = onImport && text.trim() ? 2 : copied ? 1 : 0;

  return (
    <Dialog open onOpenChange={(v) => !v && onClose()}>
      <DialogContent className={cn("max-h-[92vh] grid-cols-[minmax(0,1fr)] gap-0 overflow-y-auto p-0", onImport ? "sm:max-w-4xl" : "sm:max-w-2xl")} aria-describedby={undefined}>
        <div className="relative overflow-hidden border-b border-border px-6 pb-5 pt-6">
          <div aria-hidden className="pointer-events-none absolute inset-0 bg-gradient-to-br from-primary/25 via-primary/5 to-transparent" />
          <div aria-hidden className="pointer-events-none absolute -right-16 -top-20 size-56 rounded-full bg-primary/20 blur-3xl motion-safe:animate-pulse" />
          <div className="relative flex items-center gap-3 pr-8">
            <span className="flex size-11 shrink-0 items-center justify-center rounded-xl border border-primary/40 bg-primary/15 text-primary shadow-lg shadow-primary/20">
              <Sparkles className="size-5" />
            </span>
            <div className="min-w-0 space-y-1">
              <p className="text-[10px] font-bold uppercase tracking-[0.3em] text-primary">Sala de comando</p>
              <DialogTitle className="leading-snug">{title}</DialogTitle>
            </div>
          </div>
          <div className="relative mt-5"><Mission steps={steps} current={current} /></div>
        </div>

        <div className="space-y-4 p-6">
          {hint && <p className="rounded-lg border border-border bg-muted/50 px-3 py-2 text-sm text-muted-foreground">{hint}</p>}
          {header}
          <div className={cn("grid gap-4", onImport && "md:grid-cols-2")}>
            <section className="flex min-w-0 flex-col gap-2 rounded-xl border border-border bg-card p-3 motion-safe:animate-in motion-safe:fade-in-0 motion-safe:slide-in-from-bottom-2">
              <div className="flex items-baseline justify-between gap-2">
                <h3 className="text-sm font-bold">1 · Briefing para a IA</h3>
                <span className="text-xs text-muted-foreground">{prompt.length.toLocaleString("pt-BR")} caracteres</span>
              </div>
              <textarea className={cn(inputClass, "min-h-56 flex-1 resize-none font-mono text-xs leading-relaxed text-muted-foreground")} readOnly value={prompt} aria-label="Prompt" />
              <Btn className="w-full py-2.5" onClick={copyPrompt}>
                {copied ? <Check className="size-4" /> : <Copy className="size-4" />}
                {copied ? "Briefing copiado" : "Copiar briefing"}
              </Btn>
              <div className="flex gap-2">
                {AI_LINKS.map(([name, url]) => (
                  <a key={name} href={url} target="_blank" rel="noopener noreferrer"
                    className="inline-flex flex-1 items-center justify-center gap-1.5 rounded-lg border border-border px-3 py-1.5 text-xs font-semibold hover:bg-muted">
                    Abrir {name}<ExternalLink className="size-3" />
                  </a>
                ))}
              </div>
            </section>

            {onImport && (
              <section className={cn("flex min-w-0 flex-col gap-2 rounded-xl border bg-card p-3 transition-colors motion-safe:animate-in motion-safe:fade-in-0 motion-safe:slide-in-from-bottom-2", detected ? "border-emerald-500/60" : "border-border")}>
                <div className="flex items-center justify-between gap-2">
                  <h3 className="text-sm font-bold">3 · Retorno da IA</h3>
                  <button type="button" onClick={() => void paste()} className="inline-flex cursor-pointer items-center gap-1.5 rounded-md px-2 py-1 text-xs font-semibold text-primary hover:bg-primary/10">
                    <ClipboardPaste className="size-3.5" />Colar
                  </button>
                </div>
                <textarea className={cn(inputClass, "min-h-56 flex-1 resize-none font-mono text-xs")} placeholder="Cole aqui a resposta da IA" aria-label="Resposta da IA" value={text} onChange={(e) => setText(e.target.value)} />
                <p role="status" className={cn("flex items-center gap-2 text-xs", detected ? "font-semibold text-emerald-500" : text.trim() ? "text-amber-500" : "text-muted-foreground")}>
                  <span aria-hidden className={cn("size-2 rounded-full bg-current", !text.trim() && "motion-safe:animate-pulse")} />
                  {detected ? "Plano detectado, pronto para importar" : text.trim() ? "Ainda não achei um JSON válido na resposta" : "Aguardando a resposta da IA"}
                </p>
              </section>
            )}
          </div>

          {onImport && allowReplace && (
            <fieldset className="grid gap-2 sm:grid-cols-2">
              <legend className="sr-only">Como importar</legend>
              {MODES.map(({ icon: Icon, ...mode }) => (
                <label key={mode.title} className={cn("flex cursor-pointer items-start gap-3 rounded-xl border p-3 transition-colors focus-within:ring-2 focus-within:ring-ring", replace === mode.replace ? mode.on : "border-border hover:bg-muted")}>
                  <input type="radio" name="ai-import-mode" className="sr-only" checked={replace === mode.replace} onChange={() => setReplace(mode.replace)} />
                  <Icon className={cn("mt-0.5 size-4 shrink-0", mode.replace && replace && "text-amber-500")} />
                  <span>
                    <span className="block text-sm font-semibold">{mode.title}</span>
                    <span className="block text-xs text-muted-foreground">{mode.text}</span>
                  </span>
                </label>
              ))}
            </fieldset>
          )}

          {onImport && (
            <Btn className="w-full py-3 shadow-lg shadow-primary/25" loading={busy} disabled={!text.trim()} onClick={() => void send()}>
              {replace ? "Substituir pelo novo plano" : "Executar importação"}
            </Btn>
          )}
        </div>
      </DialogContent>
    </Dialog>
  );
}

export function download(name: string, type: string, content: string) {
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
export function ExportButton({ title, name, body, json, csv, label = "Exportar" }: { title: string; name: string; body: string; json?: unknown; csv?: string; label?: string }) {
  const [open, setOpen] = useState(false);
  const markdown = `# ${title}\n\n${body.trim()}\n`;
  const file = `${name.toLowerCase().replace(/[^a-z0-9à-ú]+/g, "_").replace(/^_+|_+$/g, "") || "exportacao"}_${new Date().toLocaleDateString("sv-SE")}`;
  return (
    <>
      <Btn variant="ghost" disabled={!body.trim()} onClick={() => setOpen(true)}>{label}</Btn>
      <Modal open={open} onClose={() => setOpen(false)} title={`Exportar · ${title}`}>
        <div className="flex flex-col gap-2">
          <Btn variant="ghost" onClick={() => void copy(markdown, (m) => toast.success(m))}>Copiar texto</Btn>
          <Btn variant="ghost" onClick={() => download(`${file}.md`, "text/markdown", markdown)}>Baixar Markdown</Btn>
          {json !== undefined && <Btn variant="ghost" onClick={() => download(`${file}.json`, "application/json", JSON.stringify(json, null, 2))}>Baixar JSON</Btn>}
          {/* O BOM faz o Excel ler os acentos. */}
          {csv !== undefined && <Btn variant="ghost" onClick={() => download(`${file}.csv`, "text/csv;charset=utf-8", `\uFEFF${csv}`)}>Baixar planilha (CSV)</Btn>}
          <Btn variant="ghost" onClick={() => print(title, markdown)}>PDF (imprimir)</Btn>
        </div>
      </Modal>
    </>
  );
}
