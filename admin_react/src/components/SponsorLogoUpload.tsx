import { useRef, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { Camera, Loader2, Upload } from "lucide-react";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";

interface SponsorLogoUploadProps {
  value: string;
  onChange: (storageId: string) => void;
  domain: string;
  isCustom?: boolean;
  className?: string;
}

export function SponsorLogoUpload({
  value,
  onChange,
  domain,
  isCustom,
  className,
}: SponsorLogoUploadProps) {
  const { toast } = useToast();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const [isUploading, setIsUploading] = useState(false);
  const [preview, setPreview] = useState<string | null>(null);

  const generateUploadUrl = useMutation(api.sponsorPublic.generatePublicSponsorUploadUrl);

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
      const uploadUrl = await generateUploadUrl({ domain, isCustom });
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
        "relative rounded-xl border-2 border-dashed border-border bg-muted/20 flex flex-col items-center justify-center gap-2 overflow-hidden hover:border-primary/50 transition",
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
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      ) : preview || value ? (
        value && !preview ? (
          <span className="text-xs text-emerald-400 font-semibold">Logo enviada</span>
        ) : (
          <img
            src={preview ?? undefined}
            alt="Logo"
            className="absolute inset-0 w-full h-full object-contain p-2"
          />
        )
      ) : (
        <>
          <Upload className="w-8 h-8 text-muted-foreground" />
          <span className="text-xs text-muted-foreground flex items-center gap-1">
            <Camera className="w-3 h-3" />
            Enviar logo *
          </span>
        </>
      )}
    </button>
  );
}
