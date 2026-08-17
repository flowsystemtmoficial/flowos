import { Shield } from "lucide-react";
import { LegalDocumentPage } from "@/components/legal/LegalDocumentPage";
import { privacySections, privacyFooterNote } from "@/content/legal/privacy";
import { LEGAL_LAST_UPDATED } from "@/content/legal/types";

export default function PrivacyPolicy() {
  return (
    <LegalDocumentPage
      title="Política de Privacidade"
      icon={<Shield className="w-8 h-8 text-orange-500" />}
      lastUpdated={LEGAL_LAST_UPDATED}
      sections={privacySections}
      footerNote={privacyFooterNote}
      relatedLink={{
        href: "/termos",
        label: "Ver também os Termos de Uso",
      }}
    />
  );
}
