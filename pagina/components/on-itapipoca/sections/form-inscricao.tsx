"use client";

import { useState } from "react";
import { motion, AnimatePresence } from "motion/react";
import { z } from "zod";
import { toast } from "sonner";
import { Check, Loader2, MessageCircle, PartyPopper, Copy } from "lucide-react";

interface ConfirmadoData extends Campos {
  pixQrCode?: string;
  mercadopagoQrCode?: string;
  mercadopagoQrCodeBase64?: string;
  mercadopagoTicketUrl?: string;
  amount?: number;
}
import { Reveal, SpotlightArea } from "@/components/on-itapipoca/motion-ui";
import { contato, evento, modalidadesInscricao } from "@/app/on-itapipoca/data/event";

const schema = z.object({
  nome: z
    .string()
    .trim()
    .min(3, { message: "Informe seu nome completo" })
    .max(100, { message: "Nome muito longo" }),
  email: z
    .string()
    .trim()
    .email({ message: "E-mail inválido" })
    .max(255, { message: "E-mail muito longo" }),
  telefone: z
    .string()
    .trim()
    .regex(/^\(?\d{2}\)?\s?9?\d{4}-?\d{4}$/, { message: "Telefone inválido. Ex: (85) 99999-0000" }),
  academia: z
    .string()
    .trim()
    .min(2, { message: "Informe sua academia" })
    .max(100, { message: "Nome muito longo" }),
  faixa: z.string().min(1, { message: "Selecione sua faixa" }),
  modalidade: z.string().min(1, { message: "Selecione a modalidade" }),
  peso: z
    .string()
    .trim()
    .regex(/^\d{2,3}([.,]\d{1,2})?$/, { message: "Peso em kg. Ex: 76,5" }),
  observacoes: z.string().trim().max(500, { message: "Máximo de 500 caracteres" }).optional(),
});

type Campos = z.infer<typeof schema>;
type Erros = Partial<Record<keyof Campos, string>>;

const faixas = ["Branca", "Azul", "Roxa", "Marrom", "Preta"];

const vazio: Campos = {
  nome: "",
  email: "",
  telefone: "",
  academia: "",
  faixa: "",
  modalidade: "",
  peso: "",
  observacoes: "",
};

function linkWhatsApp(d: Campos) {
  const texto = [
    `Inscrição — ${evento.nome} ${evento.edicao}`,
    `Nome: ${d.nome}`,
    `E-mail: ${d.email}`,
    `Telefone: ${d.telefone}`,
    `Academia: ${d.academia}`,
    `Faixa: ${d.faixa}`,
    `Modalidade: ${d.modalidade}`,
    `Peso: ${d.peso} kg`,
    d.observacoes ? `Obs: ${d.observacoes}` : "",
  ]
    .filter(Boolean)
    .join("\n");
  return `https://wa.me/${contato.whatsapp}?text=${encodeURIComponent(texto)}`;
}

export function FormInscricao() {
  const [dados, setDados] = useState<Campos>(vazio);
  const [erros, setErros] = useState<Erros>({});
  const [enviando, setEnviando] = useState(false);
  const [confirmado, setConfirmado] = useState<ConfirmadoData | null>(null);
  const [copiado, setCopiado] = useState(false);

  const set = (campo: keyof Campos, valor: string) => {
    setDados((d) => ({ ...d, [campo]: valor }));
    setErros((e) => ({ ...e, [campo]: undefined }));
  };

  const copiarPix = () => {
    if (confirmado?.pixQrCode) {
      navigator.clipboard.writeText(confirmado.pixQrCode);
      setCopiado(true);
      toast.success("Código Pix copiado!");
      setTimeout(() => setCopiado(false), 2000);
    }
  };

  const enviar = async (e: React.FormEvent) => {
    e.preventDefault();
    const parsed = schema.safeParse(dados);
    if (!parsed.success) {
      const novos: Erros = {};
      for (const issue of parsed.error.issues) {
        const key = issue.path[0] as keyof Campos;
        if (!novos[key]) novos[key] = issue.message;
      }
      setErros(novos);
      toast.error("Confira os campos destacados antes de enviar.");
      return;
    }

    setEnviando(true);
    try {
      const res = await fetch("/api/register-athlete", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
        },
        body: JSON.stringify(parsed.data),
      });

      const result = await res.json();

      if (!res.ok || !result.success) {
        throw new Error(result.error || "Ocorreu um erro ao processar sua inscrição.");
      }

      setConfirmado({
        ...parsed.data,
        pixQrCode: result.pixQrCode,
        mercadopagoQrCode: result.mercadopagoQrCode,
        mercadopagoQrCodeBase64: result.mercadopagoQrCodeBase64,
        mercadopagoTicketUrl: result.mercadopagoTicketUrl,
        amount: result.amount,
      });

      toast.success("Inscrição registrada!", {
        description: `Enviamos a confirmação para ${parsed.data.email}.`,
      });
    } catch (err: any) {
      console.error("[FormInscricao] Erro ao enviar:", err);
      toast.error(err.message || "Não foi possível enviar a inscrição. Tente novamente mais tarde.");
    } finally {
      setEnviando(false);
    }
  };

  return (
    <section id="formulario" className="relative bg-ink py-28 sm:py-36">
      <div className="mx-auto max-w-3xl px-6">
        <Reveal>
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">07 — Formulário</p>
          <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">Garanta sua chave</h2>
          <p className="mt-5 max-w-xl text-sm leading-relaxed text-muted-foreground">
            Preencha os dados do atleta. Você recebe a confirmação por e-mail e pode enviar a
            ficha direto no WhatsApp da organização.
          </p>
        </Reveal>

        <AnimatePresence mode="wait">
          {confirmado ? (
            <motion.div
              key="ok"
              initial={{ opacity: 0, y: 24, filter: "blur(10px)" }}
              animate={{ opacity: 1, y: 0, filter: "blur(0px)" }}
              exit={{ opacity: 0, y: -20 }}
              transition={{ duration: 0.7, ease: [0.16, 1, 0.3, 1] }}
              className="mt-14 border border-blood bg-card p-8 shadow-[var(--shadow-blood)] sm:p-10"
            >
              <PartyPopper className="size-8 text-gold" />
              <h3 className="font-display mt-5 text-4xl text-foreground">
                Inscrição confirmada, {confirmado.nome.split(" ")[0]}!
              </h3>
              <p className="mt-3 text-sm leading-relaxed text-muted-foreground">
                Enviamos a confirmação para <span className="text-foreground">{confirmado.email}</span>.
                Guarde este resumo e leve um documento com foto na pesagem.
              </p>

              {confirmado.pixQrCode && (
                <div className="mt-8 border border-blood bg-ink/50 p-6 flex flex-col items-center text-center rounded-lg shadow-inner">
                  <div className="mb-4 flex items-center gap-2 text-gold">
                    <span className="relative flex h-2 w-2">
                      <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-gold opacity-75"></span>
                      <span className="relative inline-flex rounded-full h-2 w-2 bg-gold"></span>
                    </span>
                    <span className="text-xs font-semibold tracking-[0.2em] uppercase">Aguardando Pagamento Pix</span>
                  </div>

                  <p className="text-sm text-muted-foreground mb-4">
                    Pague a taxa de inscrição de <span className="text-foreground font-bold">{confirmado.amount ? (confirmado.amount).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' }) : "R$ 40,00"}</span> via Pix:
                  </p>

                  {confirmado.mercadopagoQrCodeBase64 && (
                    <div className="relative p-3 bg-white rounded shadow-lg mb-4 hover:scale-[1.02] transition-transform duration-300">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img
                        src={`data:image/png;base64,${confirmado.mercadopagoQrCodeBase64}`}
                        alt="QR Code Pix"
                        className="w-48 h-48 sm:w-56 sm:h-56 object-contain"
                      />
                    </div>
                  )}

                  <div className="w-full max-w-md flex flex-col gap-2">
                    <button
                      type="button"
                      onClick={copiarPix}
                      className="w-full font-display py-3 bg-gold hover:bg-gold/80 text-black font-semibold text-sm tracking-widest uppercase transition-colors flex items-center justify-center gap-2 rounded"
                    >
                      {copiado ? (
                        <>
                          <Check className="size-4" /> Copiado!
                        </>
                      ) : (
                        <>
                          <Copy className="size-4" /> Copiar Código Pix
                        </>
                      )}
                    </button>

                    {confirmado.mercadopagoTicketUrl && (
                      <a
                        href={confirmado.mercadopagoTicketUrl}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="w-full text-center py-2 text-xs font-semibold tracking-widest text-muted-foreground hover:text-gold uppercase transition-colors underline"
                      >
                        Pagar com Cartão / Boleto
                      </a>
                    )}
                  </div>
                </div>
              )}

              <ul className="mt-8 grid gap-2 border-y border-border py-6 text-sm text-muted-foreground sm:grid-cols-2">
                <li>Academia: <span className="text-foreground">{confirmado.academia}</span></li>
                <li>Faixa: <span className="text-foreground">{confirmado.faixa}</span></li>
                <li>Modalidade: <span className="text-foreground">{confirmado.modalidade}</span></li>
                <li>Peso: <span className="text-foreground">{confirmado.peso} kg</span></li>
              </ul>
              <div className="mt-8 flex flex-col gap-3 sm:flex-row">
                <a
                  href={linkWhatsApp(confirmado)}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="font-display inline-flex items-center justify-center gap-2 bg-blood px-6 py-3 text-lg tracking-widest text-primary-foreground uppercase transition-colors hover:bg-blood-glow"
                >
                  <MessageCircle className="size-5" />
                  Enviar no WhatsApp
                </a>
                <button
                  type="button"
                  onClick={() => {
                    setConfirmado(null);
                    setDados(vazio);
                  }}
                  className="font-display inline-flex items-center justify-center border border-border px-6 py-3 text-lg tracking-widest text-foreground uppercase transition-colors hover:border-gold hover:text-gold"
                >
                  Nova inscrição
                </button>
              </div>
            </motion.div>
          ) : (
            <motion.form
              key="form"
              onSubmit={enviar}
              noValidate
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              exit={{ opacity: 0, y: -20 }}
              className="mt-14"
            >
              <SpotlightArea className="border border-border bg-card/40 p-6 sm:p-10" strength={14}>
                <div className="grid gap-6 sm:grid-cols-2">
                  <Campo
                    label="Nome completo"
                    value={dados.nome}
                    onChange={(v) => set("nome", v)}
                    erro={erros.nome}
                    maxLength={100}
                    autoComplete="name"
                  />
                  <Campo
                    label="E-mail"
                    type="email"
                    value={dados.email}
                    onChange={(v) => set("email", v)}
                    erro={erros.email}
                    maxLength={255}
                    autoComplete="email"
                  />
                  <Campo
                    label="WhatsApp"
                    value={dados.telefone}
                    onChange={(v) => set("telefone", v)}
                    erro={erros.telefone}
                    maxLength={20}
                    placeholder="(85) 99999-0000"
                    autoComplete="tel"
                  />
                  <Campo
                    label="Academia / equipe"
                    value={dados.academia}
                    onChange={(v) => set("academia", v)}
                    erro={erros.academia}
                    maxLength={100}
                  />
                  <Select
                    label="Faixa"
                    value={dados.faixa}
                    onChange={(v) => set("faixa", v)}
                    erro={erros.faixa}
                    options={faixas}
                  />
                  <Select
                    label="Modalidade"
                    value={dados.modalidade}
                    onChange={(v) => set("modalidade", v)}
                    erro={erros.modalidade}
                    options={[...modalidadesInscricao]}
                  />
                  <Campo
                    label="Peso (kg)"
                    value={dados.peso}
                    onChange={(v) => set("peso", v)}
                    erro={erros.peso}
                    maxLength={6}
                    placeholder="76,5"
                  />
                  <div className="sm:col-span-2">
                    <Campo
                      label="Observações (opcional)"
                      value={dados.observacoes ?? ""}
                      onChange={(v) => set("observacoes", v)}
                      erro={erros.observacoes}
                      maxLength={500}
                      textarea
                    />
                  </div>
                </div>

                <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
                  <button
                    type="submit"
                    disabled={enviando}
                    className="font-display inline-flex items-center justify-center gap-2 bg-blood px-8 py-4 text-xl tracking-widest text-primary-foreground uppercase shadow-[var(--shadow-blood)] transition-colors hover:bg-blood-glow disabled:opacity-60"
                  >
                    {enviando ? (
                      <>
                        <Loader2 className="size-5 animate-spin" /> Enviando
                      </>
                    ) : (
                      <>
                        <Check className="size-5" /> Confirmar inscrição
                      </>
                    )}
                  </button>
                  <a
                    href={`https://wa.me/${contato.whatsapp}?text=${encodeURIComponent(
                      `Olá! Tenho dúvidas sobre o ${evento.nome} ${evento.edicao}.`,
                    )}`}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="font-display inline-flex items-center justify-center gap-2 border border-border px-8 py-4 text-xl tracking-widest text-foreground uppercase transition-colors hover:border-gold hover:text-gold"
                  >
                    <MessageCircle className="size-5" /> Falar no WhatsApp
                  </a>
                </div>
              </SpotlightArea>
            </motion.form>
          )}
        </AnimatePresence>
      </div>
    </section>
  );
}

function Campo({
  label,
  value,
  onChange,
  erro,
  type = "text",
  maxLength,
  placeholder,
  autoComplete,
  textarea,
}: {
  label: string;
  value: string;
  onChange: (v: string) => void;
  erro?: string | undefined;
  type?: string;
  maxLength?: number;
  placeholder?: string;
  autoComplete?: string;
  textarea?: boolean;
}) {
  const base =
    "w-full border bg-background/60 px-4 py-3 text-sm text-foreground outline-none transition-colors placeholder:text-muted-foreground focus:border-gold";
  return (
    <label className="block">
      <span className="mb-2 block text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">
        {label}
      </span>
      {textarea ? (
        <textarea
          rows={3}
          value={value}
          maxLength={maxLength}
          placeholder={placeholder}
          onChange={(e) => onChange(e.target.value)}
          className={`${base} resize-none ${erro ? "border-blood" : "border-border"}`}
        />
      ) : (
        <input
          type={type}
          value={value}
          maxLength={maxLength}
          placeholder={placeholder}
          autoComplete={autoComplete}
          onChange={(e) => onChange(e.target.value)}
          className={`${base} ${erro ? "border-blood" : "border-border"}`}
        />
      )}
      <AnimatePresence>
        {erro && (
          <motion.span
            initial={{ opacity: 0, y: -6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0 }}
            className="mt-1 block text-xs text-blood"
          >
            {erro}
          </motion.span>
        )}
      </AnimatePresence>
    </label>
  );
}

function Select({
  label,
  value,
  onChange,
  erro,
  options,
}: {
  label: string;
  value: string;
  onChange: (v: string) => void;
  erro?: string | undefined;
  options: string[];
}) {
  return (
    <label className="block">
      <span className="mb-2 block text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">
        {label}
      </span>
      <select
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className={`w-full border bg-background/60 px-4 py-3 text-sm text-foreground outline-none transition-colors focus:border-gold ${
          erro ? "border-blood" : "border-border"
        }`}
      >
        <option value="">Selecione…</option>
        {options.map((o) => (
          <option key={o} value={o}>
            {o}
          </option>
        ))}
      </select>
      <AnimatePresence>
        {erro && (
          <motion.span
            initial={{ opacity: 0, y: -6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0 }}
            className="mt-1 block text-xs text-blood"
          >
            {erro}
          </motion.span>
        )}
      </AnimatePresence>
    </label>
  );
}
