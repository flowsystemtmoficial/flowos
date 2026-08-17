import { Scale } from "lucide-react";
import { LegalDocumentPage } from "@/components/legal/LegalDocumentPage";
import { termsSections, termsFooterNote } from "@/content/legal/terms";
import { LEGAL_LAST_UPDATED } from "@/content/legal/types";

export default function TermsOfUse() {
  return (
    <LegalDocumentPage
      title="Termos de Uso"
      icon={<Scale className="w-8 h-8 text-orange-500" />}
      lastUpdated={LEGAL_LAST_UPDATED}
      sections={termsSections}
      footerNote={termsFooterNote}
      relatedLink={{
        href: "/privacidade",
        label: "Ver também a Política de Privacidade",
      }}
    />
  );
}
