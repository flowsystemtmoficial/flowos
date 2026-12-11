export const AGENCY_SEGMENT_OPTIONS = [
  "Venda",
  "Aluguel",
  "Misto",
  "Corporativo",
] as const;

export const LEAD_ORIGIN_OPTIONS = [
  "indicação",
  "Instagram",
  "WhatsApp",
  "presencial",
  "Google Maps",
  "outro",
] as const;

export type CrmCreateLeadFormState = {
  name: string;
  ownerName: string;
  whatsapp: string;
  city: string;
  mainModality: string;
  leadOrigin: string;
  generalNotes: string;
};

export const defaultCrmCreateLeadForm = (): CrmCreateLeadFormState => ({
  name: "",
  ownerName: "",
  whatsapp: "",
  city: "",
  mainModality: "",
  leadOrigin: "",
  generalNotes: "",
});
