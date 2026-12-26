"use client";

import { useState } from "react";
import { useAction, useImob, useTenant, useTickets } from "@/lib/imob-app/queries";
import { dateTime, whatsappUrl } from "@/lib/imob-app/types";
import { Btn, Card, Page, Pill, QueryState, inputClass } from "./ui";

// Também são as respostas prontas do Suporte no /gestao.
export const FAQ = [
  ["Como cadastro um imóvel?", "Aperte I ou use “Novo imóvel”. Arraste as fotos (a primeira é a capa), preencha os dados e clique em “Publicar”. Ele aparece no seu site na hora."],
  ["Como destaco um imóvel no site?", "Na lista de imóveis, clique na estrela do card."],
  ["Como mudo a ordem dos imóveis?", "Na lista, sem filtros, arraste o card ou use as setas. A ordem é a mesma do site."],
  ["Onde pego o link do meu site?", "Em “Meu site” você copia o link e envia o catálogo pelo WhatsApp."],
  ["Como vejo quem se interessou?", "Em “Atendimentos”. Arraste o card para a etapa em que o cliente está."],
  ["Como troco a logo, a cor ou o WhatsApp do site?", "Em “Meu site”, com prévia ao vivo, ou em “Meu perfil”."],
];

export default function SupportScreen() {
  const info = useImob<{ whatsapp: string | null; photoUrl: string | null; name: string | null }>("getSupportInfo");
  const tickets = useTickets();
  const tenant = useTenant().data!;
  const { busy, save } = useAction();
  const [f, setF] = useState({ subject: "", message: "" });
  return (
    <Page title="Suporte">
      <div className="grid gap-4 lg:grid-cols-2">
        <div className="space-y-4">
          {info.data?.whatsapp && (
            <Card className="flex items-center gap-3">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              {info.data.photoUrl && <img src={info.data.photoUrl} alt="" className="size-12 rounded-full object-cover" />}
              <p className="flex-1 font-semibold">{info.data.name ?? "Suporte"}</p>
              <a href={whatsappUrl(info.data.whatsapp, `Olá! Sou da ${tenant.name} e preciso de ajuda.`)} target="_blank" rel="noreferrer"><Btn>Falar no WhatsApp</Btn></a>
            </Card>
          )}
          <Card className="space-y-2">
            <p className="text-sm font-semibold">Dúvidas frequentes</p>
            {FAQ.map(([q, a]) => (
              <details key={q} className="border-t border-border pt-2 text-sm">
                <summary className="cursor-pointer font-medium">{q}</summary>
                <p className="pt-1 text-muted-foreground">{a}</p>
              </details>
            ))}
          </Card>
        </div>
        <div className="space-y-4">
          <Card>
            <form className="space-y-2" onSubmit={async (e) => {
              e.preventDefault();
              if (await save("createTicket", f, "Chamado aberto")) setF({ subject: "", message: "" });
            }}>
              <p className="text-sm font-semibold">Abrir chamado</p>
              <input className={inputClass} placeholder="Assunto" value={f.subject} onChange={(e) => setF({ ...f, subject: e.target.value })} required />
              <textarea className={inputClass} rows={4} placeholder="Conte o que aconteceu" value={f.message} onChange={(e) => setF({ ...f, message: e.target.value })} required />
              <Btn type="submit" loading={busy}>Abrir chamado</Btn>
            </form>
          </Card>
          <QueryState q={tickets} />
          {tickets.data?.map((t) => (
            <Card key={t._id} className="space-y-1">
              <div className="flex justify-between gap-2">
                <p className="font-semibold">{t.subject}</p>
                <Pill>{t.status === "answered" ? "Respondido" : t.status === "closed" ? "Encerrado" : "Aberto"}</Pill>
              </div>
              <p className="text-xs text-muted-foreground">{dateTime(t.createdAt)}</p>
              <p className="text-sm">{t.message}</p>
              {t.adminReply && <p className="rounded-lg bg-muted p-2 text-sm">{t.adminReply}</p>}
            </Card>
          ))}
        </div>
      </div>
    </Page>
  );
}
