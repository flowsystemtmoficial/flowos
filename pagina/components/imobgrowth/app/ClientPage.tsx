"use client";

// Página do cliente dentro do atendimento: imóveis escolhidos, link e respostas.
import { useState } from "react";
import { toast } from "sonner";
import { registerContact } from "@/lib/imob-app/api";
import { useAction, useImob, useProperties } from "@/lib/imob-app/queries";
import { leadLabel, money, siteUrl, whatsappUrl, type Lead, type Property, type Tenant } from "@/lib/imob-app/types";
import { Btn, Card, inputClass } from "./ui";

type Selection = {
  token: string;
  message?: string | null;
  lastViewedAt?: string | number | null;
  items: { propertyId: string; title: string; reaction?: string | null; visible: boolean }[];
};

const REACTIONS: Record<string, string> = {
  interest: "Gostou",
  info: "Quer mais informações",
  visit: "Quer visitar",
  discard: "Não faz sentido",
};

export function ClientPage({ lead, tenant, suggested }: { lead: Lead; tenant: Tenant; suggested: (Property & { reasons: string[] })[] }) {
  // Recarrega sozinho para as respostas do cliente aparecerem.
  const selection = useImob<Selection | null>("getSelection", { leadId: lead._id }, { refetchInterval: 30_000 });
  const properties = useProperties();
  const { busy, save } = useAction();
  const [editing, setEditing] = useState(false);
  const [picked, setPicked] = useState<string[]>([]);
  const [message, setMessage] = useState("");

  if (selection.data === undefined) return null;
  const current = selection.data;
  const url = current ? `${siteUrl(tenant)}/selecao/${current.token}` : "";

  const reasons = new Map(suggested.map((p) => [p._id, p.reasons.join(" · ")]));
  const options = (properties.data || [])
    .filter((p) => p.status !== "hidden" && !p.pendingApproval)
    .sort((a, b) => Number(reasons.has(b._id)) - Number(reasons.has(a._id)));

  function edit() {
    const available = new Set(options.map((p) => p._id));
    setPicked((current ? current.items.map((i) => i.propertyId) : [...reasons.keys()]).filter((id) => available.has(id)));
    setMessage(current?.message || "");
    setEditing(true);
  }

  return (
    <div className="space-y-2">
      <p className="text-sm font-semibold">Página do cliente</p>
      {editing ? (
        <Card className="space-y-2 p-3">
          <textarea className={inputClass} rows={3} maxLength={600} value={message} onChange={(e) => setMessage(e.target.value)} placeholder="Recado para o cliente (opcional)" />
          <div className="max-h-56 space-y-2 overflow-y-auto">
            {options.map((p) => (
              <label key={p._id} className="flex cursor-pointer items-start gap-2 text-sm">
                <input
                  type="checkbox"
                  className="mt-1"
                  checked={picked.includes(p._id)}
                  onChange={(e) => setPicked((ids) => (e.target.checked ? [...ids, p._id] : ids.filter((id) => id !== p._id)))}
                />
                <span>
                  <span className="font-semibold">{p.title}</span>
                  <span className="block text-xs text-muted-foreground">
                    {money(p.price)}{reasons.has(p._id) ? ` · sugerido: ${reasons.get(p._id)}` : ""}
                  </span>
                </span>
              </label>
            ))}
          </div>
          <div className="flex gap-2">
            <Btn loading={busy} disabled={!picked.length} onClick={async () => {
              const out = await save("saveSelection", { leadId: lead._id, propertyIds: picked, message });
              if (out !== undefined) setEditing(false);
            }}>Salvar ({picked.length})</Btn>
            <Btn variant="ghost" onClick={() => setEditing(false)}>Cancelar</Btn>
          </div>
        </Card>
      ) : !current ? (
        <Btn variant="ghost" onClick={edit} disabled={properties.data === undefined}>Montar página com imóveis</Btn>
      ) : (
        <Card className="space-y-2 p-3">
          <p className="text-xs text-muted-foreground">{current.lastViewedAt ? "O cliente já abriu a página." : "Ainda não foi aberta."}</p>
          {current.items.map((i) => (
            <div key={i.propertyId} className="flex justify-between gap-2 text-sm">
              <span>{i.title}</span>
              <span className={i.reaction ? "shrink-0 text-xs font-semibold text-primary" : "shrink-0 text-xs text-muted-foreground"}>
                {!i.visible ? "Fora da página" : REACTIONS[i.reaction || ""] || "Sem resposta"}
              </span>
            </div>
          ))}
          <div className="flex flex-wrap gap-x-3 gap-y-1 text-xs font-semibold text-primary">
            {lead.phone && (
              <a target="_blank" rel="noreferrer" onClick={() => registerContact(lead._id)}
                href={whatsappUrl(lead.phone, `${leadLabel(lead).split(" ")[0]}, separei alguns imóveis para você. Veja e me diga o que achou: ${url}`)}>
                Enviar ao cliente
              </a>
            )}
            <button type="button" className="cursor-pointer" onClick={async () => {
              await navigator.clipboard.writeText(url);
              toast.success("Link copiado.");
            }}>Copiar link</button>
            {/* ?previa=1: a conferência do corretor não conta como abertura do cliente. */}
            <a href={`${url}?previa=1`} target="_blank" rel="noreferrer">Ver</a>
            <button type="button" className="cursor-pointer" onClick={edit}>Editar</button>
            <button type="button" className="cursor-pointer text-red-500" disabled={busy} onClick={() => {
              if (window.confirm("Desativar o link? O cliente deixa de acessar a página.")) void save("revokeSelection", { leadId: lead._id });
            }}>Desativar</button>
          </div>
        </Card>
      )}
    </div>
  );
}
