import { SponsorLogoUpload } from "@/components/SponsorLogoUpload";
import { Button } from "@/components/ui/button";
import { portalRegistrationPrimaryButtonStyle } from "@/components/portal/registrationPortalUi";

type ChatSponsorWidgetProps = {
  primaryColor: string;
  subdomain: string;
  isCustom: boolean;
  logoStorageId: string;
  onLogoChange: (storageId: string) => void;
  onConfirm: () => void;
  busy?: boolean;
};

export function ChatSponsorWidget({
  primaryColor,
  subdomain,
  isCustom,
  logoStorageId,
  onLogoChange,
  onConfirm,
  busy = false,
}: ChatSponsorWidgetProps) {
  return (
    <div className="space-y-4">
      <div className="mx-auto h-32 w-32">
        <SponsorLogoUpload
          value={logoStorageId}
          onChange={onLogoChange}
          domain={subdomain}
          isCustom={isCustom}
          className="h-full w-full"
        />
      </div>
      <Button
        type="button"
        size="lg"
        className="w-full rounded-xl border-0 font-bold text-white"
        style={portalRegistrationPrimaryButtonStyle(primaryColor)}
        disabled={!logoStorageId || busy}
        onClick={onConfirm}
      >
        {busy ? "Enviando..." : "Continuar"}
      </Button>
    </div>
  );
}
