import { WhatsAppIcon } from "@/components/icons/WhatsAppIcon";
import { buildWaMeUrl } from "@/lib/whatsappLink";

interface WhatsappFloatProps {
  phone?: string;
  ctName?: string;
  message?: string;
  /** When true, renders nothing if phone is missing or invalid. */
  hideIfNoPhone?: boolean;
}

const CT_FALLBACK_PHONE = "5511999991234";

export function WhatsappFloat({
  phone,
  ctName,
  message,
  hideIfNoPhone = false,
}: WhatsappFloatProps) {
  const resolvedPhone = phone?.trim() || (hideIfNoPhone ? "" : CT_FALLBACK_PHONE);
  if (!resolvedPhone) return null;

  const defaultMessage = `Olá! Gostaria de mais informações sobre o ${ctName || "Unidade"}.`;
  const href = buildWaMeUrl(resolvedPhone, message ?? defaultMessage);

  return (
    <a
      href={href}
      target="_blank"
      rel="noopener noreferrer"
      aria-label="Falar no WhatsApp"
      className="fixed bottom-6 right-6 z-40 grid place-items-center w-14 h-14 rounded-full bg-[#25D366] text-white shadow-lg hover:bg-[#20BD5A] hover:scale-110 transition-transform"
    >
      <WhatsAppIcon className="w-7 h-7" />
    </a>
  );
}
