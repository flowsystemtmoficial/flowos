import { InstructorPhotoUpload } from "@/components/InstructorPhotoUpload";
import { LegalRegistrationConsent } from "@/components/legal/LegalRegistrationConsent";
import { Button } from "@/components/ui/button";
import { portalRegistrationPrimaryButtonStyle } from "@/components/portal/registrationPortalUi";
import { Lock } from "lucide-react";

type ChatInstructorWidgetProps = {
  primaryColor: string;
  subdomain: string;
  isCustom: boolean;
  imageStorageId: string;
  onPhotoChange: (storageId: string) => void;
  onConfirm: () => void;
  busy?: boolean;
};

export function ChatInstructorWidget({
  primaryColor,
  subdomain,
  isCustom,
  imageStorageId,
  onPhotoChange,
  onConfirm,
  busy = false,
}: ChatInstructorWidgetProps) {
  return (
    <div className="space-y-4">
      <div className="mx-auto h-32 w-32">
        <InstructorPhotoUpload
          value={imageStorageId}
          onChange={onPhotoChange}
          domain={subdomain}
          isCustom={isCustom}
          className="h-full w-full"
        />
      </div>

      <div className="flex items-start gap-2 rounded-xl border border-blue-500/20 bg-blue-500/5 p-3 text-xs leading-relaxed text-muted-foreground">
        <Lock className="mt-0.5 h-4 w-4 shrink-0 text-blue-500" />
        <span>
          Após a aprovação da academia, você criará sua senha no <strong>primeiro acesso</strong>{" "}
          pelo login informando seu e-mail.
        </span>
      </div>

      <LegalRegistrationConsent
        submitLabel="Enviar cadastro"
        purposeText="cadastro de instrutor e gestão na plataforma"
      />

      <Button
        type="button"
        size="lg"
        className="w-full rounded-xl border-0 font-bold text-white"
        style={portalRegistrationPrimaryButtonStyle(primaryColor)}
        disabled={!imageStorageId || busy}
        onClick={onConfirm}
      >
        {busy ? "Enviando..." : "Enviar cadastro"}
      </Button>
    </div>
  );
}
