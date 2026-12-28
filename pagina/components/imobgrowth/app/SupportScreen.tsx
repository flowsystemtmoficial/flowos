"use client";

import { ChevronDown, CreditCard, Globe, Home, LifeBuoy, MessageCircle, Search, Wrench } from "lucide-react";
import { useRef, useState } from "react";
import { useAction, useImob, useMyScreens, useTenant, useTickets } from "@/lib/imob-app/queries";
import { dateTime, whatsappUrl, type Ticket } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { Btn, Card, Page, Pill, QueryState, inputClass } from "./ui";

// Também são as respostas prontas do Suporte no /gestao.
export const FAQ: [string, string][] = [
  ["Como cadastro um imóvel?", "Aperte I ou use “Novo imóvel”. Arraste as fotos (a primeira é a capa), preencha os dados e clique em “Publicar”. Ele aparece no seu site na hora."],
  ["Como destaco um imóvel no site?", "Na lista de imóveis, clique na estrela do card."],
  ["Como mudo a ordem dos imóveis?", "Na lista, sem filtros, arraste o card ou use as setas. A ordem é a mesma do site."],
  ["Onde pego o link do meu site?", "Em “Meu site” você copia o link e envia o catálogo pelo WhatsApp."],
  ["Como vejo quem se interessou?", "Em “Atendimentos”. Arraste o card para a etapa em que o cliente está."],
  ["Como troco a logo, a cor ou o WhatsApp do site?", "Em “Meu site”, com prévia ao vivo, ou em “Meu perfil”."],
];

/** Dúvidas sobre uma tela desligada para este usuário não aparecem. */
const FAQ_SCREEN: Record<string, string> = { "Como vejo quem se interessou?": "atendimentos" };

/** Atalhos do chamado: já preenchem o assunto para o suporte entender mais rápido. */
const TOPICS = [
  { label: "Meus imóveis", icon: Home, subject: "Ajuda com imóveis" },
  { label: "Meu site", icon: Globe, subject: "Ajuda com o site" },
  { label: "Plano e cobrança", icon: CreditCard, subject: "Dúvida sobre plano e cobrança" },
  { label: "Algo não funciona", icon: Wrench, subject: "Problema no sistema" },
];

const STATUS: Record<string, { label: string; color: string }> = {
  open: { label: "Aguardando resposta", color: "#F59E0B" },
  answered: { label: "Respondido", color: "#34A853" },
  closed: { label: "Encerrado", color: "#94A3B8" },
};

const plain = (text: string) => text.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();

export default function SupportScreen() {
  const info = useImob<{ whatsapp: string | null; photoUrl: string | null; name: string | null }>("getSupportInfo");
  const tickets = useTickets();
  const tenant = useTenant().data!;
  const screens = useMyScreens();
  const { busy, save } = useAction();
  const [f, setF] = useState({ subject: "", message: "" });
  const [search, setSearch] = useState("");
  const message = useRef<HTMLTextAreaElement>(null);
  const agent = info.data?.name ?? "Suporte";
  const term = plain(search.trim());
  const faq = FAQ.filter(([q, a]) => screens.allowed(FAQ_SCREEN[q]) && plain(`${q} ${a}`).includes(term));
  const whatsapp = info.data?.whatsapp;
  const open = (subject: string) => {
    setF((old) => ({ ...old, subject }));
    message.current?.focus();
  };

  return (
    <Page>
      <Card className="flex flex-col items-center gap-3 bg-gradient-to-br from-primary/20 via-card to-card p-6 text-center">
        <h1 className="text-2xl font-bold tracking-tight">Como podemos ajudar?</h1>
        <div className="relative w-full max-w-xl">
          <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
          <input className={cn(inputClass, "py-3 pl-9")} aria-label="Buscar dúvida" placeholder="Busque sua dúvida: foto, destaque, link do site…" value={search} onChange={(e) => setSearch(e.target.value)} />
        </div>
        {whatsapp && (
          <div className="flex flex-wrap items-center justify-center gap-3 pt-1">
            {info.data?.photoUrl ? (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={info.data.photoUrl} alt="" className="size-10 rounded-full object-cover" />
            ) : (
              <LifeBuoy className="size-8 text-primary" />
            )}
            <p className="text-sm text-muted-foreground">Prefere conversar? <strong className="text-foreground">{agent}</strong> atende no WhatsApp.</p>
            <a href={whatsappUrl(whatsapp, `Olá! Sou da ${tenant.name} e preciso de ajuda.`)} target="_blank" rel="noreferrer">
              <Btn><MessageCircle className="size-4" /> Falar no WhatsApp</Btn>
            </a>
          </div>
        )}
      </Card>

      <div className="grid items-start gap-4 lg:grid-cols-2">
        <Card className="space-y-1">
          <h2 className="pb-1 font-bold">Dúvidas frequentes</h2>
          {faq.map(([q, a]) => (
            <details key={q} className="group border-t border-border text-sm">
              <summary className="flex cursor-pointer list-none items-center justify-between gap-2 py-3 font-medium hover:text-primary [&::-webkit-details-marker]:hidden">
                {q}
                <ChevronDown className="size-4 shrink-0 text-muted-foreground transition group-open:rotate-180" />
              </summary>
              <p className="pb-3 text-muted-foreground">{a}</p>
            </details>
          ))}
          {faq.length === 0 && (
            <div className="space-y-2 border-t border-border pt-3 text-sm">
              <p className="text-muted-foreground">Não achamos essa dúvida.</p>
              <Btn variant="ghost" onClick={() => open(search.trim())}>Perguntar em um chamado</Btn>
            </div>
          )}
        </Card>

        <Card>
          <form className="space-y-3" onSubmit={async (e) => {
            e.preventDefault();
            if (await save("createTicket", f, "Chamado aberto")) setF({ subject: "", message: "" });
          }}>
            <h2 className="font-bold">Abrir chamado</h2>
            <div className="grid grid-cols-2 gap-2">
              {TOPICS.map((t) => (
                <button key={t.label} type="button" onClick={() => open(t.subject)}
                  className={cn("flex cursor-pointer items-center gap-2 rounded-lg border border-border px-3 py-2 text-left text-sm hover:border-primary",
                    f.subject === t.subject && "border-primary bg-primary/10 font-semibold")}>
                  <t.icon className="size-4 shrink-0 text-primary" /> {t.label}
                </button>
              ))}
            </div>
            <input className={inputClass} placeholder="Assunto" value={f.subject} onChange={(e) => setF({ ...f, subject: e.target.value })} required />
            <textarea ref={message} className={inputClass} rows={4} placeholder="Conte o que aconteceu" value={f.message} onChange={(e) => setF({ ...f, message: e.target.value })} required />
            <Btn type="submit" loading={busy} className="w-full">Abrir chamado</Btn>
          </form>
        </Card>
      </div>

      <QueryState q={tickets} />
      {!!tickets.data?.length && <Tickets tickets={tickets.data} agent={agent} />}
    </Page>
  );
}

/** Histórico em formato de conversa: só o chamado mais recente começa aberto. */
function Tickets({ tickets, agent }: { tickets: Ticket[]; agent: string }) {
  return (
    <section className="space-y-2">
      <h2 className="font-bold">Seus chamados ({tickets.length})</h2>
      {tickets.map((t, i) => {
        const status = STATUS[t.status] ?? STATUS.open;
        return (
          <Card key={t._id} className="p-0">
            <details className="group" open={i === 0}>
              <summary className="flex cursor-pointer list-none items-center gap-3 p-4 [&::-webkit-details-marker]:hidden">
                <span className="size-2 shrink-0 rounded-full" style={{ background: status.color }} />
                <span className="min-w-0 flex-1">
                  <span className="block truncate font-semibold">{t.subject}</span>
                  <span className="text-xs text-muted-foreground">{dateTime(t.createdAt)}</span>
                </span>
                <Pill color={status.color}>{status.label}</Pill>
                <ChevronDown className="size-4 shrink-0 text-muted-foreground transition group-open:rotate-180" />
              </summary>
              <div className="space-y-2 border-t border-border p-4 text-sm">
                <p className="ml-auto w-fit max-w-[80%] whitespace-pre-wrap rounded-2xl rounded-br-sm bg-primary px-3 py-2 text-primary-foreground">{t.message}</p>
                {t.adminReply && (
                  <div className="w-fit max-w-[80%] rounded-2xl rounded-bl-sm bg-muted px-3 py-2">
                    <p className="text-xs font-semibold text-primary">{agent}</p>
                    <p className="whitespace-pre-wrap">{t.adminReply}</p>
                  </div>
                )}
              </div>
            </details>
          </Card>
        );
      })}
    </section>
  );
}
