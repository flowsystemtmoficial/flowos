export const GMAIL_DOMAIN_SUFFIX = "@gmail.com";

export function buildGmailEmail(localPart: string): string {
  const local = localPart.trim().toLowerCase().replace(/@/g, "");
  if (!local) return "";
  return `${local}${GMAIL_DOMAIN_SUFFIX}`;
}

export function getGmailLocalPart(email: string): string {
  const v = email.trim().toLowerCase();
  if (!v) return "";
  if (v.endsWith(GMAIL_DOMAIN_SUFFIX)) {
    return v.slice(0, -GMAIL_DOMAIN_SUFFIX.length);
  }
  return "";
}

export function isGmailRegistrationEmail(email: string): boolean {
  const v = email.trim().toLowerCase();
  return !v || v.endsWith(GMAIL_DOMAIN_SUFFIX);
}
