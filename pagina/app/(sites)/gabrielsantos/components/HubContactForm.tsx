"use client";

import { useState } from "react";
import { CheckCircle2, Loader2, Send } from "lucide-react";

import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";

type Product = {
  slug: string;
  name: string;
};

type HubContactFormProps = {
  products: Product[];
  variant?: "classic" | "gabrielsantos";
};

export function HubContactForm({ products, variant = "gabrielsantos" }: HubContactFormProps) {
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [whatsapp, setWhatsapp] = useState("");
  const [productSlug, setProductSlug] = useState("");
  const [message, setMessage] = useState("");
  const [website, setWebsite] = useState("");
  const [sending, setSending] = useState(false);
  const [sent, setSent] = useState(false);

  const isGabrielsantos = variant === "gabrielsantos";

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (website.trim() !== "") return;

    setSending(true);
    try {
      await new Promise((resolve) => setTimeout(resolve, 350));
      setSent(true);
      setName("");
      setEmail("");
      setWhatsapp("");
      setProductSlug("");
      setMessage("");
    } finally {
      setSending(false);
    }
  };

  const inputClass = isGabrielsantos
    ? "bg-neutral-900 border-neutral-800 text-neutral-100"
    : "bg-white/5 border-white/10 text-white";

  const labelClass = isGabrielsantos ? "text-neutral-400" : "text-zinc-400";

  return (
    <form onSubmit={handleSubmit} className="space-y-4 max-w-lg">
      <div className="hidden" aria-hidden="true">
        <Input
          tabIndex={-1}
          autoComplete="off"
          value={website}
          onChange={(e) => setWebsite(e.target.value)}
        />
      </div>

      <div className="space-y-2">
        <Label className={labelClass}>Nome *</Label>
        <Input
          required
          value={name}
          onChange={(e) => {
            setName(e.target.value);
            if (sent) setSent(false);
          }}
          className={inputClass}
          placeholder="Seu nome"
        />
      </div>

      <div className="grid gap-4 sm:grid-cols-2">
        <div className="space-y-2">
          <Label className={labelClass}>E-mail</Label>
          <Input
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            className={inputClass}
            placeholder="seu@email.com"
          />
        </div>
        <div className="space-y-2">
          <Label className={labelClass}>WhatsApp</Label>
          <Input
            value={whatsapp}
            onChange={(e) => setWhatsapp(e.target.value)}
            className={inputClass}
            placeholder="(11) 99999-9999"
          />
        </div>
      </div>

      {products.length > 0 && (
        <div className="space-y-2">
          <Label className={labelClass}>Produto de interesse</Label>
          <Select value={productSlug || "none"} onValueChange={(v) => setProductSlug(v === "none" ? "" : v)}>
            <SelectTrigger className={inputClass}>
              <SelectValue placeholder="Geral" />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="none">Geral</SelectItem>
              {products.map((p) => (
                <SelectItem key={p.slug} value={p.slug}>
                  {p.name}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        </div>
      )}

      <div className="space-y-2">
        <Label className={labelClass}>Mensagem *</Label>
        <Textarea
          required
          value={message}
          onChange={(e) => setMessage(e.target.value)}
          className={inputClass}
          rows={4}
          placeholder="Como posso ajudar?"
        />
      </div>

      <div className="flex flex-wrap items-center gap-4">
        <Button
          type="submit"
          disabled={sending}
          className={
            isGabrielsantos
              ? "bg-amber-500 hover:bg-amber-400 text-neutral-950"
              : "bg-indigo-600 hover:bg-indigo-500"
          }
        >
          {sending ? (
            <Loader2 className="h-4 w-4 animate-spin mr-2" />
          ) : (
            <Send className="h-4 w-4 mr-2" />
          )}
          Enviar mensagem
        </Button>

        {sent && (
          <span className="inline-flex items-center gap-1.5 text-sm text-amber-400">
            <CheckCircle2 className="h-4 w-4" />
            Mensagem recebida! Entrarei em contato em breve.
          </span>
        )}
      </div>
    </form>
  );
}
