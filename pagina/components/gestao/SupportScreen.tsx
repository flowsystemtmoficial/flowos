"use client";

// Central de Atendimento: fila por tempo de espera e resposta na própria tela.
import { ArrowLeft, ExternalLink, MessageCircle } from "lucide-react";
import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { P, type ProductId } from "@/lib/gestao/product";
import { whatsappUrl } from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { FAQ } from "@/components/imobgrowth/app/SupportScreen";
import { Btn, Card, Empty, Page, Pill, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { Avatar } from "./parts";
import { age, HEAT, heatOf, idOf, isLate, openedAt, statusOf, SupportBar, waitOf, type Filter, type Ticket } from "./SupportBar";

const STATUS: Record<string, [string, string]> = { open: ["Aberto", "#F59E0B"], answered: ["Respondido", "#10B981"], closed: ["Encerrado", "#94A3B8"] };

/** Respostas prontas do ChefGrowth: as mesmas perguntas da tela de suporte do app. */
const GRILL_FAQ: [string, string][] = [
  ["Como abrir o caixa?", "Acesse Caixa & Balcão e toque em \"Abrir turno de caixa\". Mesas, comandas, balcão e delivery só funcionam com o caixa aberto."],
  ["Venda no balcão", "Abra a Comanda Rápida (pelo menu ou pelo atalho em Caixa & Balcão), selecione os itens, finalize o pagamento e confirme a venda."],
  ["Delivery não aparece", "Confira se o caixa está aberto e se o pedido tem itens válidos. Puxe a tela para baixo para atualizar."],
  ["Renovar assinatura", "Vá em Configurações → Planos e pague por PIX. O acesso é liberado automaticamente após a confirmação."],
];
/** No FightGrowth ainda não há respostas prontas. */
const REPLIES_BY_PRODUCT: Record<ProductId, readonly (readonly [string, string])[]> = { imobgrowth: FAQ, chefgrowth: GRILL_FAQ, fightgrowth: [] };
const REPLIES = REPLIES_BY_PRODUCT[P.id];

const plain = (text: string) => text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
const dateTime = (value?: string | null) =>
  value ? new Date(value).toLocaleString("pt-BR", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "";

export function SupportScreen() {
  const q = useQuery({ queryKey: ["adminListTickets", { status: "all" }], queryFn: () => query<Ticket[]>(`${P.ns}:adminListTickets`, { status: "all" }), refetchInterval: 20_000 });
  const [filter, setFilter] = useState<Filter>("open");
  const [search, setSearch] = useState("");
  const [selected, setSelected] = useState<string | null>(null);
  // No celular a lista e o chamado se alternam.
  const [detail, setDetail] = useState(false);
  const [drafts, setDrafts] = useState<Record<string, string>>({});
  const replyRef = useRef<HTMLTextAreaElement>(null);
  const { busy, run } = useAction();

  // O relógio anda a cada consulta (20s), o que basta para tempos em minutos e horas.
  const now = q.dataUpdatedAt;
  const all = q.data ?? [];
  const words = plain(search).split(/\s+/).filter(Boolean);
  const list = all
    .filter((t) => (filter === "all" ? true : filter === "late" ? isLate(t, now) : statusOf(t) === filter))
    .filter((t) => {
      const text = plain(`${t.subject ?? ""} ${t.tenantName ?? ""}`);
      return words.every((w) => text.includes(w));
    })
    // Na fila, quem espera há mais tempo vem primeiro; no resto, o mais recente.
    .sort((a, b) => (filter === "open" || filter === "late" ? openedAt(a) - openedAt(b) : openedAt(b) - openedAt(a)));

  const index = Math.max(0, list.findIndex((t) => idOf(t) === selected));
  const current: Ticket | undefined = list[index];
  const draft = current ? (drafts[idOf(current)] ?? current.adminReply ?? "") : "";
  const setDraft = (text: string) => current && setDrafts((d) => ({ ...d, [idOf(current)]: text }));

  const open = (t: Ticket) => {
    setSelected(idOf(t));
    setDetail(true);
  };
  /** Atalho da barra: tira busca e filtro do caminho e já deixa pronto para digitar. */
  const attend = (t: Ticket) => {
    setSearch("");
    setFilter("open");
    open(t);
    requestAnimationFrame(() => replyRef.current?.focus());
  };

  /** Grava e passa para o próximo da lista. */
  const resolve = async (changes: { reply?: string; status?: string }, message?: string) => {
    if (!current || busy) return;
    const id = idOf(current);
    const next = list[index + 1] ?? list[index - 1];
    const ok = await run(async () => {
      await mutate(`${P.ns}:adminReplyTicket`, { id, ...changes });
      return true;
    }, message);
    if (!ok) return;
    setDrafts((d) => Object.fromEntries(Object.entries(d).filter(([key]) => key !== id)));
    setSelected(next ? idOf(next) : null);
    if (!next) setDetail(false);
  };
  const send = (status?: string) => {
    if (draft.trim()) void resolve({ reply: draft.trim(), status }, status === "closed" ? "Resposta enviada e chamado encerrado." : "Resposta enviada.");
  };

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.ctrlKey || e.metaKey || e.altKey) return;
      const target = e.target as HTMLElement;
      if (target.closest("input, textarea, select, [contenteditable=true]") || document.querySelector('[role="dialog"]:not([hidden])')) return;
      const key = e.key?.toLowerCase();
      if (key === "r" && replyRef.current) {
        e.preventDefault();
        setDetail(true);
        replyRef.current.focus();
      }
      if (key === "j" || key === "k") {
        const next = list[index + (key === "j" ? 1 : -1)];
        if (!next) return;
        setSelected(idOf(next));
        document.getElementById(`chamado-${idOf(next)}`)?.scrollIntoView({ block: "nearest" });
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  });

  const others = current ? all.filter((t) => t.tenantId && t.tenantId === current.tenantId && idOf(t) !== idOf(current)) : [];
  const [statusLabel, statusColor] = STATUS[current ? statusOf(current) : "open"] ?? STATUS.open;
  const whats = whatsappUrl(current?.tenantWhatsapp);

  return (
    <Page>
      <SupportBar
        tickets={q.data}
        failed={q.isError}
        now={now}
        filter={filter}
        onFilter={(f) => { setFilter(f); setSelected(null); }}
        search={search}
        onSearch={setSearch}
        onOpen={attend}
        hidden={detail}
      />
      <QueryState q={q} />
      {q.data && !current && <Empty>{words.length ? "Nada encontrado nesta lista." : "Nenhum chamado aqui."}</Empty>}

      {current && (
        <div className="grid items-start gap-4 lg:grid-cols-[minmax(0,22rem)_minmax(0,1fr)]">
          <ul className={cn("space-y-2 lg:max-h-[65vh] lg:overflow-y-auto lg:pr-1", detail && "hidden lg:block")}>
            {list.map((t) => {
              const waiting = statusOf(t) === "open";
              const heat = HEAT[heatOf(waitOf(t, now))];
              const active = idOf(t) === idOf(current);
              return (
                <li key={idOf(t)} id={`chamado-${idOf(t)}`}>
                  <button
                    type="button"
                    onClick={() => open(t)}
                    aria-current={active}
                    className={cn(
                      "flex w-full cursor-pointer gap-3 overflow-hidden rounded-xl border bg-card p-3 text-left hover:bg-muted",
                      active ? "border-primary" : "border-border",
                    )}
                  >
                    <span aria-hidden className={cn("w-1 shrink-0 self-stretch rounded-full", waiting ? heat.bar : "bg-muted-foreground/40")} />
                    <span className="min-w-0 flex-1">
                      <span className="block truncate text-sm font-semibold">{t.subject || "Chamado"}</span>
                      <span className="block truncate text-xs text-muted-foreground">{t.tenantName || "Cliente"}</span>
                    </span>
                    <span className={cn("shrink-0 text-xs font-semibold tabular-nums", waiting ? heat.text : "text-muted-foreground")}>
                      {waiting ? age(waitOf(t, now)) : STATUS[statusOf(t)]?.[0]}
                    </span>
                  </button>
                </li>
              );
            })}
          </ul>

          <Card className={cn("space-y-4", !detail && "hidden lg:block")}>
            <button type="button" onClick={() => setDetail(false)} className="flex cursor-pointer items-center gap-1 text-sm text-muted-foreground lg:hidden">
              <ArrowLeft className="size-4" /> Voltar para a lista
            </button>

            <div className="flex flex-wrap items-center gap-3">
              <Avatar name={current.tenantName || "Cliente"} />
              <div className="min-w-0 flex-1">
                <p className="truncate font-bold">{current.tenantName || "Cliente"}</p>
                {current.tenantId && (
                  <Link href={`/gestao/clientes/${current.tenantId}`} className="inline-flex items-center gap-1 text-xs text-primary hover:underline">
                    Ver ficha <ExternalLink className="size-3" />
                  </Link>
                )}
              </div>
              {whats && (
                <Btn variant="ghost" onClick={() => window.open(draft.trim() ? `${whats}?text=${encodeURIComponent(draft.trim())}` : whats, "_blank", "noopener")}>
                  <MessageCircle className="size-4" /> WhatsApp
                </Btn>
              )}
              <Btn variant="ghost" disabled={busy} onClick={() => void resolve({ status: statusOf(current) === "closed" ? "open" : "closed" })}>
                {statusOf(current) === "closed" ? "Reabrir" : "Encerrar"}
              </Btn>
            </div>

            <div className="flex items-start justify-between gap-2 border-t border-border pt-3">
              <h2 className="text-lg font-bold">{current.subject}</h2>
              <Pill color={statusColor}>{statusLabel}</Pill>
            </div>

            <div className="space-y-2">
              <div className="max-w-[85%] rounded-2xl rounded-tl-sm bg-muted p-3">
                <p className="whitespace-pre-wrap text-sm">{current.message}</p>
                <p className="mt-1 text-[11px] text-muted-foreground">{dateTime(current.createdAt)}</p>
              </div>
              {current.adminReply && (
                <div className="ml-auto max-w-[85%] rounded-2xl rounded-tr-sm bg-primary/15 p-3">
                  <p className="whitespace-pre-wrap text-sm">{current.adminReply}</p>
                  <p className="mt-1 text-[11px] text-muted-foreground">Você {current.repliedAt && `· ${dateTime(current.repliedAt)}`}</p>
                </div>
              )}
            </div>

            <div className="space-y-2">
              <div className="flex gap-2 overflow-x-auto pb-1">
                {REPLIES.map(([question, answer]) => (
                  <button
                    key={question}
                    type="button"
                    title={answer}
                    onClick={() => { setDraft(draft.trim() ? `${draft.trim()}\n\n${answer}` : answer); replyRef.current?.focus(); }}
                    className="shrink-0 cursor-pointer rounded-full border border-border px-3 py-1 text-xs text-muted-foreground hover:bg-muted"
                  >
                    {question}
                  </button>
                ))}
              </div>
              <textarea
                ref={replyRef}
                className={inputClass}
                rows={5}
                aria-label="Resposta"
                placeholder="Escreva a resposta para o corretor (Ctrl+Enter envia)"
                value={draft}
                onChange={(e) => setDraft(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === "Enter" && (e.ctrlKey || e.metaKey)) {
                    e.preventDefault();
                    send();
                  }
                }}
              />
              <div className="flex flex-wrap items-center gap-2">
                <Btn loading={busy} disabled={!draft.trim()} onClick={() => send()}>{current.adminReply ? "Atualizar resposta" : "Enviar"}</Btn>
                <Btn variant="ghost" disabled={busy || !draft.trim()} onClick={() => send("closed")}>Enviar e encerrar</Btn>
                <span className="hidden text-xs text-muted-foreground lg:inline">J / K troca de chamado · R responde</span>
              </div>
            </div>

            {others.length > 0 && (
              <div className="space-y-1 border-t border-border pt-3">
                <p className="text-xs font-semibold text-muted-foreground">Outros chamados deste cliente</p>
                {others.map((t) => (
                  <button
                    key={idOf(t)}
                    type="button"
                    onClick={() => { setSearch(""); setFilter("all"); open(t); }}
                    className="flex w-full cursor-pointer justify-between gap-2 rounded-lg px-2 py-1 text-left text-sm hover:bg-muted"
                  >
                    <span className="truncate">{t.subject}</span>
                    <span className="shrink-0 text-xs text-muted-foreground">{STATUS[statusOf(t)]?.[0]} · {dateTime(t.createdAt)}</span>
                  </button>
                ))}
              </div>
            )}
          </Card>
        </div>
      )}
    </Page>
  );
}
