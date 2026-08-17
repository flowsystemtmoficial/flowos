import { useRef, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { ArrowDown, ArrowUp, Camera, Loader2, Plus, Upload, X } from "lucide-react";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";
import { isBundledOrPublicImageSrc } from "@/lib/modalityPresets";
import { compressImageForUpload } from "@/lib/compressImageForUpload";
import { Button } from "@/components/ui/button";

interface MultiImageUploadProps {
  value: string[];
  onChange: (ids: string[]) => void;
  className?: string;
}

function ImageThumb({
  storageId,
  alt,
  className,
}: {
  storageId: string;
  alt: string;
  className?: string;
}) {
  const { token } = useAuth();
  const [failed, setFailed] = useState(false);
  const isStorageId = storageId && !isBundledOrPublicImageSrc(storageId);
  const signedUrl = useQuery(
    api.auth.getFileUrl,
    isStorageId && token ? { token, storageId } : "skip",
  );
  const displayUrl = isStorageId ? signedUrl : storageId;

  if (!displayUrl || failed) {
    return (
      <div
        className={cn(
          "flex h-full w-full items-center justify-center bg-muted/30 text-muted-foreground",
          className,
        )}
      >
        <Upload className="h-5 w-5" />
      </div>
    );
  }

  return (
    <img
      src={displayUrl}
      alt={alt}
      className={cn("h-full w-full object-cover", className)}
      onError={() => setFailed(true)}
    />
  );
}

export function MultiImageUpload({ value, onChange, className }: MultiImageUploadProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const [isUploading, setIsUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);

  const uploadFile = async (file: File) => {
    if (!file || !token) return;

    if (!file.type.startsWith("image/")) {
      toast({
        variant: "destructive",
        title: "Arquivo inválido",
        description: "Por favor, selecione uma imagem.",
      });
      return;
    }

    setIsUploading(true);
    try {
      const uploadBlob = await compressImageForUpload(file);
      const postUrl = await generateUploadUrl({ token });
      const result = await fetch(postUrl, {
        method: "POST",
        headers: { "Content-Type": uploadBlob.type },
        body: uploadBlob,
      });
      if (!result.ok) throw new Error("Falha no upload");
      const { storageId } = await result.json();
      onChange([...value, storageId as string]);
      toast({
        title: "Foto adicionada",
        description: "A imagem foi enviada com sucesso.",
      });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível enviar a imagem.";
      toast({
        variant: "destructive",
        title: "Erro no upload",
        description: message,
      });
    } finally {
      setIsUploading(false);
      if (fileInputRef.current) fileInputRef.current.value = "";
    }
  };

  const removeAt = (index: number) => {
    onChange(value.filter((_, i) => i !== index));
  };

  const moveAt = (index: number, direction: -1 | 1) => {
    const next = index + direction;
    if (next < 0 || next >= value.length) return;
    const copy = [...value];
    [copy[index], copy[next]] = [copy[next], copy[index]];
    onChange(copy);
  };

  return (
    <div className={cn("space-y-3", className)}>
      <input
        type="file"
        ref={fileInputRef}
        className="hidden"
        accept="image/*"
        onChange={(e) => {
          const file = e.target.files?.[0];
          if (file) void uploadFile(file);
        }}
      />

      {value.length > 0 && (
        <div className="grid grid-cols-2 sm:grid-cols-3 gap-2">
          {value.map((id, index) => (
            <div
              key={`${id}-${index}`}
              className="group relative aspect-square overflow-hidden rounded-xl border border-card-border bg-muted/20"
            >
              <ImageThumb storageId={id} alt={`Foto ${index + 1}`} />
              {index === 0 && (
                <span className="absolute left-1.5 top-1.5 rounded-md bg-primary/90 px-1.5 py-0.5 text-[9px] font-bold uppercase text-white">
                  Capa
                </span>
              )}
              <div className="absolute inset-x-0 bottom-0 flex items-center justify-between gap-0.5 bg-black/55 p-1 opacity-0 transition-opacity group-hover:opacity-100">
                <div className="flex gap-0.5">
                  <Button
                    type="button"
                    variant="ghost"
                    size="icon"
                    className="h-7 w-7 text-white hover:bg-white/20"
                    disabled={index === 0}
                    onClick={() => moveAt(index, -1)}
                    title="Mover para cima"
                  >
                    <ArrowUp className="h-3.5 w-3.5" />
                  </Button>
                  <Button
                    type="button"
                    variant="ghost"
                    size="icon"
                    className="h-7 w-7 text-white hover:bg-white/20"
                    disabled={index === value.length - 1}
                    onClick={() => moveAt(index, 1)}
                    title="Mover para baixo"
                  >
                    <ArrowDown className="h-3.5 w-3.5" />
                  </Button>
                </div>
                <Button
                  type="button"
                  variant="ghost"
                  size="icon"
                  className="h-7 w-7 text-white hover:bg-destructive/80"
                  onClick={() => removeAt(index)}
                  title="Remover foto"
                >
                  <X className="h-3.5 w-3.5" />
                </Button>
              </div>
            </div>
          ))}
        </div>
      )}

      <button
        type="button"
        disabled={isUploading || !token}
        onClick={() => fileInputRef.current?.click()}
        className={cn(
          "flex w-full items-center justify-center gap-2 rounded-xl border-2 border-dashed border-border py-8 text-sm text-muted-foreground transition-colors",
          "hover:border-primary/50 hover:text-foreground disabled:opacity-50",
        )}
      >
        {isUploading ? (
          <>
            <Loader2 className="h-5 w-5 animate-spin" />
            Enviando...
          </>
        ) : value.length === 0 ? (
          <>
            <Upload className="h-5 w-5" />
            Arraste ou clique para adicionar a primeira foto
          </>
        ) : (
          <>
            <Plus className="h-5 w-5" />
            Adicionar foto
          </>
        )}
      </button>

      {value.length > 0 && (
        <p className="text-[11px] text-muted-foreground flex items-center gap-1.5">
          <Camera className="h-3 w-3 shrink-0" />A primeira foto é a capa na loja pública.
        </p>
      )}
    </div>
  );
}
