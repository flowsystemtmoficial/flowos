"use client";

import { useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { MessageCircle, RotateCcw, X } from "lucide-react";
import { sendImobSalesLead } from "@/lib/imobgrowth";
import { IMOB_PROPERTY_LIMIT, IMOB_WHATSAPP, whatsappLink } from "./config";
import { BrandMark } from "./shared";

const ASSISTANT = "Assistente ImobGrowth";
const TEASER_KEY = "imob-chat-teaser-fechado";
const TEASER_DELAY_MS = 5000;

type Topic = { id: string; label: string; reply: string; link?: { href: string; label: string } };

const TOPICS: Topic[] = [
  {
    id: "site",
    label: "Site com a minha marca",
    reply: "O ImobGrowth Sites publica seus imóveis com a sua marca, e cada interessado vira lead. Domínio próprio é um adicional.",
    link: { href: "/produtos/sites", label: "Conhecer o ImobGrowth Sites" },
  },
  {
    id: "app",
    label: "App com a minha marca",
    reply: "O ImobGrowth App leva imóveis e leads na mão. Com o nome, a logo e as cores da sua imobiliária, é um adicional.",
    link: { href: "/produtos/app", label: "Conhecer o ImobGrowth App" },
  },
  {
    id: "planos",
    label: "Planos e preços",
    reply: `O plano vale para até ${IMOB_PROPERTY_LIMIT} imóveis. Dá para ver os valores e o que está incluído. Carteira maior, fale com a gente.`,
    link: { href: "/planos", label: "Ver os planos" },
  },
  { id: "outro", label: "Outro assunto", reply: "Sem problema, um especialista te ajuda." },
];

const PROFILES = ["Corretor autônomo", "Imobiliária"];

function WhatsAppIcon({ className }: { className: string }) {
  return (
    <svg viewBox="0 0 24 24" fill="currentColor" className={className} aria-hidden="true">
      <path d="M17.47 14.38c-.3-.15-1.76-.87-2.03-.97-.27-.1-.47-.15-.67.15-.2.3-.77.97-.94 1.16-.17.2-.35.22-.64.08-.3-.15-1.26-.46-2.39-1.48-.88-.79-1.48-1.76-1.65-2.06-.17-.3-.02-.46.13-.6.13-.13.3-.35.45-.52.15-.17.2-.3.3-.5.1-.2.05-.37-.03-.52-.07-.15-.67-1.61-.91-2.2-.24-.58-.49-.5-.67-.51h-.57c-.2 0-.52.07-.8.37-.27.3-1.04 1.02-1.04 2.48s1.07 2.88 1.21 3.07c.15.2 2.1 3.2 5.08 4.49.71.3 1.26.49 1.7.63.71.22 1.36.19 1.87.12.57-.09 1.76-.72 2-1.41.25-.7.25-1.29.18-1.41-.08-.13-.27-.2-.57-.35M12.04 21.5h-.01a9.42 9.42 0 0 1-4.8-1.32l-.35-.2-3.57.93.95-3.48-.22-.36a9.4 9.4 0 0 1-1.44-5.02c0-5.2 4.24-9.44 9.45-9.44a9.38 9.38 0 0 1 6.68 2.77 9.38 9.38 0 0 1 2.76 6.68c0 5.2-4.24 9.44-9.45 9.44m8.04-17.48A11.3 11.3 0 0 0 12.04.69C5.77.69.68 5.78.68 12.04c0 2 .52 3.96 1.52 5.68L.59 23.6l6.02-1.58a11.35 11.35 0 0 0 5.43 1.38h.01c6.26 0 11.35-5.09 11.36-11.35a11.28 11.28 0 0 0-3.33-8.03" />
    </svg>
  );
}

function Avatar({ size }: { size: "sm" | "lg" }) {
  return (
    <span className={`grid shrink-0 place-items-center overflow-hidden rounded-full bg-[#16171F] ${size === "lg" ? "h-14 w-14" : "h-9 w-9"}`}>
      <BrandMark box={size === "lg" ? "h-14 w-14 rounded-full" : "h-9 w-9 rounded-full"} icon={size === "lg" ? "h-6 w-6" : "h-4 w-4"} />
    </span>
  );
}

function BotBubble({ children }: { children: ReactNode }) {
  return <div className="max-w-[85%] rounded-2xl rounded-tl-sm bg-white/[0.07] px-4 py-3 text-sm leading-relaxed text-white/85">{children}</div>;
}

function UserBubble({ children }: { children: ReactNode }) {
  return <div className="ml-auto max-w-[85%] rounded-2xl rounded-tr-sm bg-[#0EA5E9] px-4 py-2.5 text-sm text-white">{children}</div>;
}

function Option({ children, onClick }: { children: ReactNode; onClick: () => void }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="rounded-full border border-[#0EA5E9]/50 bg-[#0EA5E9]/10 px-4 py-2 text-sm font-semibold text-[#7DD3FC] transition-colors hover:bg-[#0EA5E9] hover:text-white"
    >
      {children}
    </button>
  );
}

function Chat({ onClose }: { onClose: () => void }) {
  const [topic, setTopic] = useState<Topic | null>(null);
  const [profile, setProfile] = useState<string | null>(null);
  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [error, setError] = useState("");
  const [sent, setSent] = useState(false);
  const scrollRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const el = scrollRef.current;
    el?.scrollTo({ top: el.scrollHeight, behavior: "smooth" });
  }, [topic, profile, sent]);

  const summary = () =>
    `Olá! Sou ${name.trim()} (${profile}) e quero saber sobre: ${topic?.label}.`;

  function submit(event: FormEvent) {
    event.preventDefault();
    const digits = phone.replace(/\D/g, "");
    if (!name.trim()) return setError("Informe seu nome.");
    if (digits.length < 10 || digits.length > 13) return setError("Informe um WhatsApp com DDD.");
    setError("");
    setSent(true);
    // Não espera a API: o botão do WhatsApp aparece mesmo se a gravação falhar.
    void sendImobSalesLead({
      name: name.trim(),
      phone: phone.trim(),
      message: `Perfil: ${profile}. Assunto: ${topic?.label}.`,
    });
  }

  function restart() {
    setTopic(null);
    setProfile(null);
    setSent(false);
  }

  const inputClass =
    "w-full rounded-xl border border-white/15 bg-white/[0.04] px-3 py-2.5 text-base text-white placeholder:text-white/35 focus:border-[#0EA5E9] focus:outline-none sm:text-sm";

  return (
    <motion.div
      role="dialog"
      aria-label={ASSISTANT}
      initial={{ opacity: 0, y: 16, scale: 0.97 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      exit={{ opacity: 0, y: 12, scale: 0.97 }}
      transition={{ duration: 0.18, ease: "easeOut" }}
      className="fixed inset-x-3 bottom-3 z-[60] flex h-[min(560px,calc(100dvh-1.5rem))] flex-col overflow-hidden rounded-2xl border border-white/10 bg-[#0F1117] shadow-[0_24px_60px_-12px_rgba(0,0,0,0.8)] sm:inset-x-auto sm:bottom-5 sm:right-5 sm:w-[360px]"
    >
      <div className="flex items-center gap-3 bg-[#0EA5E9] px-4 py-3">
        <Avatar size="sm" />
        <div className="flex-1">
          <p className="text-sm font-bold text-white">{ASSISTANT}</p>
          <p className="text-xs text-white/80">Atendimento automático</p>
        </div>
        <button type="button" onClick={onClose} aria-label="Fechar chat" className="grid h-8 w-8 place-items-center rounded-full text-white hover:bg-white/15">
          <X className="h-5 w-5" />
        </button>
      </div>

      <div ref={scrollRef} aria-live="polite" className="flex-1 space-y-3 overflow-y-auto p-4">
        <BotBubble>Oi! Sou o assistente automático do ImobGrowth. Sobre qual solução você quer saber?</BotBubble>
        {!topic && (
          <div className="flex flex-col items-end gap-2">
            {TOPICS.map((t) => (
              <Option key={t.id} onClick={() => setTopic(t)}>
                {t.label}
              </Option>
            ))}
          </div>
        )}

        {topic && (
          <>
            <UserBubble>{topic.label}</UserBubble>
            <BotBubble>
              {topic.reply}
              {topic.link && (
                <a href={topic.link.href} className="mt-2 block font-semibold text-[#38BDF8] hover:underline">
                  {topic.link.label}
                </a>
              )}
            </BotBubble>
            <BotBubble>Você é corretor autônomo ou imobiliária?</BotBubble>
          </>
        )}
        {topic && !profile && (
          <div className="flex flex-col items-end gap-2">
            {PROFILES.map((p) => (
              <Option key={p} onClick={() => setProfile(p)}>
                {p}
              </Option>
            ))}
          </div>
        )}

        {topic && profile && (
          <>
            <UserBubble>{profile}</UserBubble>
            <BotBubble>Deixe seu nome e WhatsApp para continuarmos.</BotBubble>
          </>
        )}
        {topic && profile && !sent && (
          <form onSubmit={submit} noValidate className="space-y-2">
            <input value={name} onChange={(e) => setName(e.target.value)} placeholder="Seu nome" aria-label="Seu nome" autoComplete="name" maxLength={160} className={inputClass} />
            <input value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="WhatsApp com DDD" aria-label="WhatsApp com DDD" type="tel" inputMode="tel" autoComplete="tel" maxLength={20} className={inputClass} />
            {error && <p className="text-xs text-red-400">{error}</p>}
            <button type="submit" className="w-full rounded-full bg-[#0EA5E9] px-4 py-2.5 text-sm font-semibold text-white hover:bg-[#38BDF8]">
              Enviar
            </button>
            <p className="text-center text-[11px] text-white/40">Ao enviar, você concorda que o ImobGrowth entre em contato.</p>
          </form>
        )}

        {sent && (
          <>
            <UserBubble>
              {name.trim()} · {phone.trim()}
            </UserBubble>
            <BotBubble>{IMOB_WHATSAPP
                ? `Prontinho, ${name.trim().split(" ")[0]}! Toque abaixo para falar com um especialista agora.`
                : `Prontinho, ${name.trim().split(" ")[0]}! Vamos chamar você no WhatsApp.`}</BotBubble>
            {IMOB_WHATSAPP && (
              <a
                href={whatsappLink(summary())}
                target="_blank"
                rel="noopener noreferrer"
                className="flex items-center justify-center gap-2 rounded-full bg-[#25D366] px-4 py-3 text-sm font-semibold text-white hover:bg-[#1FBE5A]"
              >
                <WhatsAppIcon className="h-4 w-4" />
                Continuar no WhatsApp
              </a>
            )}
            <button type="button" onClick={restart} className="mx-auto flex items-center gap-1.5 py-1 text-xs text-white/50 hover:text-white">
              <RotateCcw className="h-3 w-3" />
              Ver outro assunto
            </button>
          </>
        )}
      </div>
    </motion.div>
  );
}

/** Botão flutuante de WhatsApp e assistente de roteiro do site comercial. */
export function ImobChatWidget() {
  const [open, setOpen] = useState(false);
  const [teaser, setTeaser] = useState(false);

  useEffect(() => {
    const timer = setTimeout(() => {
      try {
        if (sessionStorage.getItem(TEASER_KEY)) return;
      } catch {
        // navegação privada sem storage: mostra o balão assim mesmo
      }
      setTeaser(true);
    }, TEASER_DELAY_MS);
    return () => clearTimeout(timer);
  }, []);

  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    document.addEventListener("keydown", onKey);
    return () => document.removeEventListener("keydown", onKey);
  }, [open]);

  function dismissTeaser() {
    setTeaser(false);
    try {
      sessionStorage.setItem(TEASER_KEY, "1");
    } catch {
      // sem storage: o balão só some nesta página
    }
  }

  function openChat() {
    dismissTeaser();
    setOpen(true);
  }

  return (
    <>
      {IMOB_WHATSAPP && (
        <a
          href={whatsappLink()}
          target="_blank"
          rel="noopener noreferrer"
          aria-label="Falar no WhatsApp"
          className="fixed bottom-5 left-5 z-[55] grid h-14 w-14 place-items-center rounded-full bg-[#25D366] text-white shadow-lg transition-transform hover:scale-105"
        >
          <WhatsAppIcon className="h-7 w-7" />
        </a>
      )}

      {!open && (
        <div className="fixed bottom-5 right-5 z-[55] flex flex-col items-end gap-3">
          <AnimatePresence>
            {teaser && (
              <motion.div
                initial={{ opacity: 0, y: 8 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: 8 }}
                className="relative w-60 rounded-2xl rounded-br-sm bg-white text-[#0B1020] shadow-xl"
              >
                <button type="button" onClick={openChat} className="block w-full py-3 pl-4 pr-9 text-left text-sm">
                  Posso ajudar a escolher a <strong>solução ideal</strong> para a sua imobiliária?
                </button>
                <button type="button" onClick={dismissTeaser} aria-label="Fechar aviso" className="absolute right-2 top-2 grid h-6 w-6 place-items-center rounded-full text-[#0B1020]/50 hover:bg-black/5">
                  <X className="h-3.5 w-3.5" />
                </button>
              </motion.div>
            )}
          </AnimatePresence>
          <button type="button" onClick={openChat} aria-label={`Abrir ${ASSISTANT}`} className="relative rounded-full border-2 border-[#0EA5E9] shadow-lg transition-transform hover:scale-105">
            <Avatar size="lg" />
            <span className="absolute -bottom-0.5 -right-0.5 grid h-6 w-6 place-items-center rounded-full bg-[#0EA5E9] text-white">
              <MessageCircle className="h-3.5 w-3.5" />
            </span>
          </button>
        </div>
      )}

      <AnimatePresence>{open && <Chat onClose={() => setOpen(false)} />}</AnimatePresence>
    </>
  );
}
