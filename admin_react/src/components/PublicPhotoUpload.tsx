import { useRef, useState, useEffect } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { Camera, Loader2, X, Upload } from "lucide-react";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";

interface PublicPhotoUploadProps {
  value: string;
  onChange: (storageId: string) => void;
  /** Resolve o Unidade no backend para autorizar o upload. */
  subdomain?: string;
  customDomain?: string;
  className?: string;
}

/**
 * Versão "sem token" do upload de imagem — usada no formulário público de
 * inscrição em evento. Resolve o Unidade pelo `subdomain`/`customDomain`, pede o
 * upload URL e devolve o `storageId` no `onChange`.
 */
export function PublicPhotoUpload({
  value,
  onChange,
  subdomain,
  customDomain,
  className,
}: PublicPhotoUploadProps) {
  const { toast } = useToast();
  const [isUploading, setIsUploading] = useState(false);
  const [isDragging, setIsDragging] = useState(false);
  const [localPreview, setLocalPreview] = useState<string | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const generateUploadUrl = useMutation(api.events.generatePublicUploadUrl);
  const signedUrl = useQuery(api.events.getPublicFileUrl, value ? { storageId: value } : "skip");

  const displayUrl = localPreview ?? signedUrl ?? null;

  useEffect(() => {
    if (value && localPreview && value !== localPreview) {
      setLocalPreview(null);
    }
  }, [value, localPreview]);

  const handleFile = async (file: File) => {
    if (!file) return;
    if (!file.type.startsWith("image/")) {
      toast({
        variant: "destructive",
        title: "Arquivo inválido",
        description: "Selecione uma imagem.",
      });
      return;
    }

    const objectUrl = URL.createObjectURL(file);
    setLocalPreview(objectUrl);
    setIsUploading(true);
    try {
      const postUrl = await generateUploadUrl({ subdomain, customDomain });
      const result = await fetch(postUrl, {
        method: "POST",
        headers: { "Content-Type": file.type },
        body: file,
      });
      if (!result.ok) throw new Error("Falha no upload.");
      const { storageId } = await result.json();
      onChange(storageId);
    } catch (err) {
      const e = err as { message?: string };
      toast({
        variant: "destructive",
        title: "Erro no upload",
        description: e?.message ?? "Não foi possível enviar a imagem.",
      });
      setLocalPreview(null);
    } finally {
      setIsUploading(false);
    }
  };

  return (
    <div
      className={cn(
        "group relative overflow-hidden rounded-xl border-2 border-dashed transition-all cursor-pointer flex flex-col items-center justify-center",
        isDragging
          ? "border-orange-500 bg-orange-500/10"
          : "border-card-border hover:border-orange-500/40",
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
      onClick={() => fileInputRef.current?.click()}
    >
      <input
        type="file"
        ref={fileInputRef}
        className="hidden"
        accept="image/*"
        onChange={(e) => {
          const file = e.target.files?.[0];
          if (file) void handleFile(file);
        }}
      />

      {isUploading && (
        <div className="absolute inset-0 z-10 flex items-center justify-center bg-black/50 backdrop-blur-sm">
          <Loader2 className="w-6 h-6 animate-spin text-orange-300" />
        </div>
      )}

      {displayUrl ? (
        <>
          <img
            src={displayUrl}
            alt="Pré-visualização"
            className="absolute inset-0 h-full w-full object-cover"
          />
          <button
            type="button"
            className="absolute top-2 right-2 z-20 p-1 rounded-full bg-black/60 hover:bg-black/80 text-white"
            onClick={(e) => {
              e.stopPropagation();
              setLocalPreview(null);
              onChange("");
            }}
            aria-label="Remover foto"
          >
            <X className="w-3.5 h-3.5" />
          </button>
        </>
      ) : (
        <div className="flex flex-col items-center text-center px-3 py-6 text-muted-foreground">
          <div className="w-10 h-10 rounded-full bg-muted/40 flex items-center justify-center mb-2">
            <Camera className="w-4 h-4" />
          </div>
          <p className="text-xs font-semibold">Toque para enviar foto</p>
          <p className="text-[10px] mt-0.5 inline-flex items-center gap-1">
            <Upload className="w-3 h-3" /> ou arraste aqui
          </p>
        </div>
      )}
    </div>
  );
}
