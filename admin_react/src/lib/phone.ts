/** Extrai até 11 dígitos nacionais (DDD + número), ignorando prefixo 55. */
export function extractBrazilianPhoneDigits(value: string): string {
  let digits = value.replace(/\D/g, "");
  if (digits.startsWith("55") && digits.length > 11) {
    digits = digits.slice(2);
  }
  return digits.slice(0, 11);
}

/** Máscara brasileira: (88) 99610-5846 (celular) ou (88) 3610-5846 (fixo). */
export function formatBrazilianPhoneInput(value: string): string {
  const digits = extractBrazilianPhoneDigits(value);
  if (digits.length === 0) return "";
  if (digits.length <= 2) {
    return digits.length === 2 ? `(${digits}) ` : `(${digits}`;
  }
  const ddd = digits.slice(0, 2);
  const rest = digits.slice(2);
  if (rest.length <= 4) {
    return `(${ddd}) ${rest}`;
  }
  if (digits.length <= 10) {
    return `(${ddd}) ${rest.slice(0, 4)}-${rest.slice(4)}`;
  }
  return `(${ddd}) ${rest.slice(0, 5)}-${rest.slice(5)}`;
}
