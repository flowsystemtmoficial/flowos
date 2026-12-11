import { ImageUpload } from "@/components/admin/ImageUpload";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

type ChatPhotoUploadProps = {
  value: string;
  onChange: (storageId: string) => void;
  onConfirm: () => void;
  disabled?: boolean;
  isUploading?: boolean;
  hasCatalogPhoto?: boolean;
  className?: string;
};

export function ChatPhotoUpload({
  value,
  onChange,
  onConfirm,
  disabled,
  isUploading,
  hasCatalogPhoto,
  className,
}: ChatPhotoUploadProps) {
  const canContinue = Boolean(value) && !isUploading;

  return (
    <div
      className={cn(
        "flex shrink-0 flex-col gap-3 border-t border-border bg-background/95 px-4 py-3 backdrop-blur-md sm:px-6",
        className,
      )}
    >
      {hasCatalogPhoto ? (
        <p className="text-xs text-muted-foreground">
          Encontramos uma foto de referência. Envie a foto real do seu veículo ou continue.
        </p>
      ) : (
        <p className="text-xs text-muted-foreground">
          Arraste ou toque para selecionar uma imagem do veículo.
        </p>
      )}

      <ImageUpload
        value={value}
        onChange={onChange}
        aspectRatio="video"
        className="h-32 w-full"
      />

      <Button
        type="button"
        className="h-11 w-full rounded-xl bg-gradient-gold font-semibold hover:brightness-110"
        disabled={disabled || !canContinue}
        onClick={onConfirm}
      >
        Continuar
      </Button>
    </div>
  );
}
