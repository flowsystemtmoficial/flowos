import { useRef, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { Camera, Loader2, Upload } from "lucide-react";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";

type InstructorPhotoUploadProps = {
  value: string;
  onChange: (storageId: string) => void;
  domain: string;
  isCustom?: boolean;
  className?: string;
};

export function InstructorPhotoUpload({
  value,
  onChange,
  domain,
  isCustom,
  className,
}: InstructorPhotoUploadProps) {
  const { toast } = useToast();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const [isUploading, setIsUploading] = useState(false);
  const [preview, setPreview] = useState<string | null>(null);

  const generateUploadUrl = useMutation(api.members.generatePublicUploadUrl);

  const handleFile = async (file: File) => {
    if (!file.type.startsWith("image/")) {
      toast({
        variant: "destructive",
        title: "Selecione uma imagem",
      });
      return;
    }

    setPreview(URL.createObjectURL(file));
    setIsUploading(true);
    try {
      const uploadUrl = await generateUploadUrl({ subdomain: domain, isCustom });
      const res = await fetch(uploadUrl, {
        method: "POST",
        headers: { "Content-Type": file.type },
        body: file,
      });
      if (!res.ok) throw new Error("Falha no upload");
      const { storageId } = await res.json();
      onChange(storageId);
    } catch (error: unknown) {
      setPreview(null);
      toast({
        variant: "destructive",
        title: "Erro no upload",
        description: error instanceof Error ? error.message : "Tente novamente.",
      });
    } finally {
      setIsUploading(false);
    }
  };

  return (
    <button
      type="button"
      onClick={() => fileInputRef.current?.click()}
      className={cn(
        "relative rounded-full border-2 border-dashed border-border bg-muted/20 flex flex-col items-center justify-center gap-2 overflow-hidden hover:border-primary/50 transition",
        className,
      )}
    >
      <input
        ref={fileInputRef}
        type="file"
        accept="image/*"
        className="hidden"
        onChange={(e) => {
          const file = e.target.files?.[0];
          if (file) void handleFile(file);
        }}
      />
      {isUploading ? (
        <Loader2 className="h-8 w-8 animate-spin text-primary" />
      ) : preview || value ? (
        value && !preview ? (
          <span className="px-2 text-center text-xs font-semibold text-emerald-400">
            Foto enviada
          </span>
        ) : (
          <img
            src={preview ?? undefined}
            alt="Foto de perfil"
            className="absolute inset-0 h-full w-full object-cover"
          />
        )
      ) : (
        <>
          <Upload className="h-8 w-8 text-muted-foreground" />
          <span className="flex items-center gap-1 px-2 text-center text-xs text-muted-foreground">
            <Camera className="h-3 w-3" />
            Enviar foto *
          </span>
        </>
      )}
    </button>
  );
}
