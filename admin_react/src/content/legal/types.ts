export type LegalSection = {
  id: string;
  title: string;
  paragraphs: string[];
  bullets?: string[];
};

export const LEGAL_LAST_UPDATED = "24 de junho de 2026";
export const LEGAL_SUPPORT_EMAIL = "suporte@fightflowtm.com.br";
export const LEGAL_DOMAIN = "fightflowtm.com.br";
export const LEGAL_PRIVACY_URL = `https://www.${LEGAL_DOMAIN}/privacidade`;
export const LEGAL_ACCOUNT_DELETION_URL = `${LEGAL_PRIVACY_URL}#exclusao`;
export const LEGAL_ACCOUNT_DELETION_EMAIL_SUBJECT = "Exclusão de conta / LGPD";
export const LEGAL_CONTENT_REPORT_EMAIL_SUBJECT = "Denúncia de conteúdo";
