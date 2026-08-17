import { useRef, useState, useEffect } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Camera, Loader2, Upload, X } from "lucide-react";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";
import { compressImageForUpload } from "@/lib/compressImageForUpload";

interface PublicStoreProofUploadProps {
  ctId: Id<"unidades">;
  orderId: Id<"storeOrders">;
  guestEmail: string;
  value: string;
  onChange: (storageId: string) => void;
  className?: string;
}

export function PublicStoreProofUpload({
  ctId,
  orderId,
  guestEmail,
  value,
  onChange,
  className,
}: PublicStoreProofUploadProps) {
  const { toast } = useToast();
  const [isUploading, setIsUploading] = useState(false);
  const [isDragging, setIsDragging] = useState(false);
  const [localPreview, setLocalPreview] = useState<string | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const generateUploadUrl = useMutation(api.store.generatePublicStoreProofUploadUrl);
  const signedUrl = useQuery(api.events.getPublicFileUrl, value ? { storageId: value } : "skip");

  const displayUrl = localPreview ?? signedUrl ?? null;

  useEffect(() => {
    if (value && signedUrl && localPreview) {
      URL.revokeObjectURL(localPreview);
      setLocalPreview(null);
    }
  }, [value, signedUrl, localPreview]);

  useEffect(() => {
    return () => {
      if (localPreview) URL.revokeObjectURL(localPreview);
    };
  }, [localPreview]);

  const handleFile = async (file: File) => {
    if (!file) return;

    if (!file.type.startsWith("image/")) {
      toast({
        variant: "destructive",
        title: "Arquivo inválido",
        description: "Por favor, selecione uma imagem.",
      });
      return;
    }

    const objectUrl = URL.createObjectURL(file);
    setLocalPreview(objectUrl);
    setIsUploading(true);

    try {
      const uploadFile = await compressImageForUpload(file);
      const postUrl = await generateUploadUrl({ ctId, orderId, guestEmail });

      const result = await fetch(postUrl, {
        method: "POST",
        headers: { "Content-Type": uploadFile.type },
        body: uploadFile,
      });

      if (!result.ok) throw new Error("Falha no upload");

      const { storageId } = await result.json();
      if (!storageId) throw new Error("Resposta de upload inválida");

      onChange(storageId);

      toast({
        title: "Foto adicionada",
        description: "Comprovante anexado. Toque em Enviar comprovante para concluir.",
      });
    } catch (error: unknown) {
      URL.revokeObjectURL(objectUrl);
      setLocalPreview(null);
      toast({
        variant: "destructive",
        title: "Erro no upload",
        description: error instanceof Error ? error.message : "Não foi possível enviar a imagem.",
      });
    } finally {
      setIsUploading(false);
    }
  };

  return (
    <div
      className={cn(
        "group relative overflow-hidden rounded-xl border-2 border-dashed transition-all cursor-pointer flex flex-col items-center justify-center min-h-[160px]",
        isDragging ? "border-primary bg-primary/10" : "border-border hover:border-primary/50",
        className,
      )}
      onDragOver={(e) => {
        e.preventDefault();
        setIsDragging(true);
      }}
      onDragLeave={() => setIsDragging(false)}
      onDrop={(e) => {
        e.preventDefault();
        setIsDragging(false);
        const file = e.dataTransfer.files?.[0];
        if (file) void handleFile(file);
      }}
      onClick={() => !isUploading && fileInputRef.current?.click()}
    >
      <input
        ref={fileInputRef}
        type="file"
        accept="image/*"
        className="hidden"
        onChange={(e) => {
          const file = e.target.files?.[0];
          if (file) void handleFile(file);
          e.target.value = "";
        }}
      />

      {isUploading && (
        <div className="absolute inset-0 z-10 flex items-center justify-center bg-background/80 backdrop-blur-sm">
          <Loader2 className="h-8 w-8 animate-spin text-primary" />
        </div>
      )}

      {displayUrl ? (
        <>
          <img
            src={displayUrl}
            alt="Comprovante"
            className="absolute inset-0 h-full w-full object-contain bg-muted/20 p-2"
          />
          <button
            type="button"
            className="absolute top-2 right-2 z-20 p-1.5 rounded-full bg-background/90 border border-border hover:bg-destructive/10 hover:text-destructive transition-colors"
            onClick={(e) => {
              e.stopPropagation();
              if (localPreview) URL.revokeObjectURL(localPreview);
              setLocalPreview(null);
              onChange("");
            }}
            aria-label="Remover comprovante"
          >
            <X className="h-4 w-4" />
          </button>
        </>
      ) : (
        <div className="flex flex-col items-center gap-2 py-8 px-4 text-center pointer-events-none">
          <div className="flex items-center gap-2 text-muted-foreground">
            <Upload className="h-5 w-5" />
            <Camera className="h-5 w-5" />
          </div>
          <p className="text-sm font-medium">Toque para adicionar o comprovante</p>
          <p className="text-xs text-muted-foreground">PNG, JPG ou WEBP</p>
        </div>
      )}
    </div>
  );
}
