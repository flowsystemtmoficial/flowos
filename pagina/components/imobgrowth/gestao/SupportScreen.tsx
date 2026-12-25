"use client";

import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction, useImob } from "@/lib/imob-app/queries";
import { whatsappUrl } from "@/lib/imob-gestao/tenants";
import { Btn, Card, Empty, Modal, Page, Pill, QueryState, inputClass } from "../app/ui";
import { Chips } from "./parts";

type Ticket = {
  _id?: string; id?: string; subject?: string; message?: string; status?: string; adminReply?: string | null;
  createdAt?: string; tenantName?: string | null; tenantWhatsapp?: string | null;
};

const STATUS: Record<string, [string, string]> = { open: ["Aberto", "#F59E0B"], answered: ["Respondido", "#10B981"], closed: ["Encerrado", "#94A3B8"] };
const idOf = (t: Ticket) => String(t._id ?? t.id);

export function SupportScreen() {
  const q = useImob<Ticket[]>("adminListTickets", { status: "all" }, { refetchInterval: 20_000 });
  const [filter, setFilter] = useState("open");
  const [replying, setReplying] = useState<Ticket | null>(null);
  const { busy, run } = useAction();
  const all = q.data ?? [];
  const list = all.filter((t) => filter === "all" || (t.status || "open") === filter);
  const setStatus = (t: Ticket, status: string) => void run(() => mutate("imob:adminReplyTicket", { id: idOf(t), status }));

  return (
    <Page title="ImobGrowth · Suporte">
      <Chips
        options={{ open: `Abertos (${all.filter((t) => (t.status || "open") === "open").length})`, answered: "Respondidos", closed: "Encerrados", all: "Todos" }}
        value={filter}
        onChange={setFilter}
      />
      <QueryState q={q} />
      {q.data && list.length === 0 && <Empty>Nenhum chamado aqui.</Empty>}
      <div className="space-y-3">
        {list.map((t) => {
          const [label, color] = STATUS[t.status || "open"] ?? STATUS.open;
          const whats = whatsappUrl(t.tenantWhatsapp);
          return (
            <Card key={idOf(t)} className="space-y-2">
              <div className="flex items-start justify-between gap-2">
                <div className="font-bold">{t.subject}</div>
                <Pill color={color}>{label}</Pill>
              </div>
              <div className="text-xs text-muted-foreground">
                {t.tenantName || "Cliente"}
                {t.createdAt && ` · ${new Date(t.createdAt).toLocaleString("pt-BR", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" })}`}
              </div>
              <p className="whitespace-pre-wrap text-sm">{t.message}</p>
              {t.adminReply && <p className="whitespace-pre-wrap rounded-lg bg-muted p-2 text-sm">Você: {t.adminReply}</p>}
              <div className="flex flex-wrap gap-2">
                <Btn onClick={() => setReplying(t)}>{t.adminReply ? "Editar resposta" : "Responder"}</Btn>
                {whats && <Btn variant="ghost" onClick={() => window.open(whats, "_blank", "noopener")}>WhatsApp do cliente</Btn>}
                <Btn variant="ghost" disabled={busy} onClick={() => setStatus(t, t.status === "closed" ? "open" : "closed")}>
                  {t.status === "closed" ? "Reabrir" : "Encerrar"}
                </Btn>
              </div>
            </Card>
          );
        })}
      </div>
      {replying && <ReplyModal ticket={replying} onClose={() => setReplying(null)} />}
    </Page>
  );
}

function ReplyModal({ ticket, onClose }: { ticket: Ticket; onClose: () => void }) {
  const [reply, setReply] = useState(ticket.adminReply ?? "");
  const { busy, run } = useAction();
  const send = async () => {
    const ok = await run(async () => {
      await mutate("imob:adminReplyTicket", { id: idOf(ticket), reply: reply.trim() });
      return true;
    }, "Resposta enviada.");
    if (ok) onClose();
  };
  return (
    <Modal open onClose={onClose} title={`Responder · ${ticket.subject ?? ""}`}>
      <textarea className={inputClass} rows={6} autoFocus placeholder="Escreva a resposta para o corretor" value={reply} onChange={(e) => setReply(e.target.value)} />
      <Btn loading={busy} disabled={!reply.trim()} onClick={() => void send()}>Enviar resposta</Btn>
    </Modal>
  );
}
