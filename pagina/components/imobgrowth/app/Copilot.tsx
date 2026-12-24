"use client";

import { Sparkles, X } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { Switch } from "@/components/ui/switch";
import { registerContact } from "@/lib/imob-app/api";
import { useAction, useImob } from "@/lib/imob-app/queries";
import { isClick, leadLabel, money, siteUrl, whatsappUrl, type AiInfo, type Lead, type Property, type Tenant } from "@/lib/imob-app/types";
import { ClientPage } from "./ClientPage";
import { Btn, Card, inputClass } from "./ui";

/** Uso do mês e assistente automático do WhatsApp. */
export function AiSettings({ manager }: { manager: boolean }) {
  const ai = useImob<AiInfo>("getAi");
  const { busy, save } = useAction();
  if (!ai.data) return null;
  return (
    <Card className="space-y-3">
      <div className="flex items-center justify-between text-sm">
        <span>Usos de IA neste mês</span>
        <strong>{ai.data.used} / {ai.data.limit}</strong>
      </div>
      <div className="h-1.5 overflow-hidden rounded-full bg-muted">
        <div className="h-full bg-primary" style={{ width: `${Math.min(100, (ai.data.used / Math.max(ai.data.limit, 1)) * 100)}%` }} />
      </div>
      <label className="flex items-center justify-between gap-3 text-sm">
        <span>
          Assistente no WhatsApp
          <span className="block text-xs text-muted-foreground">
            {!ai.data.inPlan ? "Não está no seu plano. Fale com o suporte para contratar."
              : ai.data.assistantAvailable ? "Atende contatos novos por texto ou áudio, mostra imóveis e passa para a equipe." : "Ainda não liberado neste servidor."}
          </span>
        </span>
        <Switch
          checked={ai.data.assistantEnabled}
          disabled={busy || !manager || ((!ai.data.assistantAvailable || !ai.data.inPlan) && !ai.data.assistantEnabled)}
          onCheckedChange={(enabled) => void save("setAiAssistant", { enabled })}
        />
      </label>
      {ai.data.assistantEnabled && ai.data.inPlan && (
        <label className="flex items-center justify-between gap-3 text-sm">
          <span>
            Chamar leads do site e dos portais
            <span className="block text-xs text-muted-foreground">Primeira mensagem a quem deixou o telefone, até 20 por dia. Mensagem ativa pode levar ao bloqueio do número.</span>
          </span>
          <Switch checked={ai.data.outreachEnabled} disabled={busy || !manager} onCheckedChange={(enabled) => void save("setAiOutreach", { enabled })} />
        </label>
      )}
    </Card>
  );
}

/** Sugestão de imóveis e rascunho de resposta para um atendimento. */
export function CopilotLead({ lead, tenant, onUse }: { lead: Lead; tenant: Tenant; onUse: (text: string) => void }) {
  const suggestions = useImob<(Property & { reasons: string[] })[]>("suggestProperties", { leadId: lead._id });
  const { busy, save } = useAction();
  const [draft, setDraft] = useState("");
  return (
    <div className="space-y-4">
      <Card className="space-y-2">
        <p className="flex items-center gap-2 text-sm font-semibold"><Sparkles className="size-4 text-primary" /> Resposta sugerida</p>
        {draft && <textarea className={inputClass} rows={5} value={draft} onChange={(e) => setDraft(e.target.value)} />}
        <div className="flex flex-wrap gap-2">
          <Btn loading={busy} onClick={async () => {
            const out = await save<{ reply: string }>("draftReply", { leadId: lead._id });
            if (out) setDraft(out.reply);
          }}>{draft ? "Gerar outra" : "Escrever resposta"}</Btn>
          {draft && <Btn variant="ghost" onClick={() => onUse(draft)}>Usar na conversa</Btn>}
          {draft && lead.phone && <a href={whatsappUrl(lead.phone, draft)} onClick={() => registerContact(lead._id)} target="_blank" rel="noreferrer" className="self-center text-sm font-semibold text-primary">Abrir no WhatsApp</a>}
        </div>
      </Card>
      <ClientPage lead={lead} tenant={tenant} suggested={suggestions.data || []} />
      <div className="space-y-2">
        <p className="text-sm font-semibold">Imóveis que combinam</p>
        {suggestions.data?.length === 0 && <p className="text-sm text-muted-foreground">Anote o que o cliente procura para receber sugestões.</p>}
        {suggestions.data?.map((p) => (
          <Card key={p._id} className="space-y-1 p-3">
            <Link href={`/painel/imoveis/${p._id}`} className="text-sm font-semibold hover:underline">{p.title}</Link>
            <p className="text-xs text-muted-foreground">{money(p.price)} · {p.reasons.join(" · ")}</p>
            {lead.phone && !isClick(lead) && (
              <a className="text-xs font-semibold text-primary" target="_blank" rel="noreferrer" onClick={() => registerContact(lead._id)}
                href={whatsappUrl(lead.phone, `${leadLabel(lead).split(" ")[0]}, separei este imóvel para você: ${siteUrl(tenant)}/${p.slug}`)}>
                Enviar ao cliente
              </a>
            )}
          </Card>
        ))}
      </div>
    </div>
  );
}

/** Botão flutuante no canto da tela; o conteúdo só monta (e consulta o uso de IA) quando aberto. */
export function CopilotPopup({ manager }: { manager: boolean }) {
  const [open, setOpen] = useState(false);
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger aria-label="Copiloto" title="Copiloto" className="fixed bottom-4 right-4 z-30 flex size-14 cursor-pointer items-center justify-center rounded-full bg-primary text-primary-foreground shadow-lg hover:opacity-90">
        <Sparkles className="size-6" />
      </PopoverTrigger>
      <PopoverContent side="top" align="end" sideOffset={12} aria-label="Copiloto" className="max-h-[min(32rem,calc(100dvh-7rem))] w-[min(22.5rem,calc(100vw-2rem))] space-y-3 overflow-y-auto rounded-2xl border-border shadow-xl">
        <div className="flex items-center justify-between">
          <p className="font-semibold">Copiloto</p>
          <button type="button" onClick={() => setOpen(false)} aria-label="Fechar" className="cursor-pointer rounded-lg p-1 text-muted-foreground hover:bg-muted">
            <X className="size-4" />
          </button>
        </div>
        <AiSettings manager={manager} />
        <Card className="space-y-2 text-sm">
          <p>Abra um atendimento e use a aba <strong>Copiloto</strong> para receber a resposta sugerida e os imóveis que combinam.</p>
          <p>No cadastro do imóvel, <strong>Escrever com IA</strong> monta a descrição a partir dos dados.</p>
          <p className="text-muted-foreground">A IA só sugere: você revisa antes de enviar.</p>
        </Card>
      </PopoverContent>
    </Popover>
  );
}
