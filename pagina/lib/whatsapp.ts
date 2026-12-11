import { z } from "zod";

/**
 * Número da academia no formato internacional (só dígitos).
 * Troque aqui para o WhatsApp real do atendimento.
 */
export const WHATSAPP_NUMBER =
  process.env["NEXT_PUBLIC_WHATSAPP_NUMBER"] ?? "5511940028922";

export const leadSchema = z.object({
  name: z
    .string()
    .trim()
    .min(2, { message: "Informe seu nome completo" })
    .max(80, { message: "Nome muito longo" }),
  phone: z
    .string()
    .trim()
    .min(10, { message: "Informe um WhatsApp com DDD" })
    .max(20, { message: "Telefone inválido" })
    .regex(/^[0-9()+\-\s]+$/, { message: "Use apenas números e DDD" }),
  interest: z.string().trim().max(120).optional(),
  message: z.string().trim().max(500).optional(),
});

export type Lead = z.infer<typeof leadSchema>;

export function buildLeadMessage(lead: Lead) {
  const lines = [
    "Olá, Academia Forja! Quero garantir minha aula experimental.",
    "",
    `Nome: ${lead.name}`,
    `WhatsApp: ${lead.phone}`,
  ];
  if (lead.interest) lines.push(`Interesse: ${lead.interest}`);
  if (lead.message) lines.push(`Observação: ${lead.message}`);
  lines.push("", "Enviado pelo site da Forja.");
  return lines.join("\n");
}

export function whatsappUrl(text: string) {
  return `https://wa.me/${WHATSAPP_NUMBER}?text=${encodeURIComponent(text.slice(0, 1500))}`;
}

export function openWhatsapp(text: string) {
  if (typeof window === "undefined") return;
  window.open(whatsappUrl(text), "_blank", "noopener,noreferrer");
}

export function getWhatsAppLink(): string {
  const num = process.env["NEXT_PUBLIC_VORTEX_WHATSAPP_NUMBER"] ?? process.env["NEXT_PUBLIC_WHATSAPP_NUMBER"] ?? "5511999999999";
  const msg = "Olá! Gostaria de saber mais sobre os planos da Vortex Lab e agendar uma aula experimental.";
  return `https://wa.me/${num}?text=${encodeURIComponent(msg)}`;
}
