import { useState, useRef, useEffect } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { Camera, Loader2, Upload, X } from "lucide-react";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";
import { isBundledOrPublicImageSrc } from "@/lib/imageSrc";
import { compressImageForUpload } from "@/lib/compressImageForUpload";

interface ImageUploadProps {
  value: string;
  onChange: (url: string) => void;
  className?: string;
  aspectRatio?: "square" | "video" | "portrait" | "any";
}

export function ImageUpload({
  value,
  onChange,
  className,
  aspectRatio = "any",
}: ImageUploadProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const [isUploading, setIsUploading] = useState(false);
  const [isDragging, setIsDragging] = useState(false);
  const [localPreview, setLocalPreview] = useState<string | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);

  const isStorageId = value && !isBundledOrPublicImageSrc(value);
  const signedUrl = useQuery(api.auth.getFileUrl, 
    isStorageId && token ? { token, storageId: value } : "skip"
  );

  const displayUrl = localPreview || (isStorageId ? signedUrl : value);

  useEffect(() => {
    // Reset local preview when value changes and it's not the one we just uploaded
    if (value && localPreview && value !== localPreview) {
      setLocalPreview(null);
    }
  }, [value]);

  const handleFile = async (file: File) => {
    if (!file || !token) return;

    if (!file.type.startsWith("image/")) {
      toast({
        variant: "destructive",
        title: "Arquivo inválido",
        description: "Por favor, selecione uma imagem.",
      });
      return;
    }

    // Preview local imediato
    const objectUrl = URL.createObjectURL(file);
    setLocalPreview(objectUrl);

    setIsUploading(true);
    try {
      const uploadFile = await compressImageForUpload(file);

      // 1. Get upload URL
      const postUrl = await generateUploadUrl({ token });

      // 2. Post the file
      const result = await fetch(postUrl, {
        method: "POST",
        headers: { "Content-Type": uploadFile.type },
        body: uploadFile,
      });

      if (!result.ok) throw new Error("Falha no upload");

      const { storageId } = await result.json();
      
      // We pass the storageId to the parent. The parent will store it in the DB.
      onChange(storageId);

      toast({
        title: "Upload concluído!",
        description: "A imagem foi atualizada com sucesso.",
      });
    } catch (error: any) {
      toast({
        variant: "destructive",
        title: "Erro no upload",
        description: error.message || "Não foi possível enviar a imagem.",
      });
      setLocalPreview(null);
    } finally {
      setIsUploading(false);
    }
  };

  const onDragOver = (e: React.DragEvent) => {
    e.preventDefault();
    setIsDragging(true);
  };

  const onDragLeave = () => {
    setIsDragging(false);
  };

  const onDrop = (e: React.DragEvent) => {
    e.preventDefault();
    setIsDragging(false);
    const file = e.dataTransfer.files?.[0];
    if (file) handleFile(file);
  };

  return (
    <div
      className={cn(
        "group relative overflow-hidden rounded-xl border-2 border-dashed transition-all cursor-pointer flex flex-col items-center justify-center",
        isDragging ? "border-primary bg-primary/10" : "border-border hover:border-primary/50",
        className
      )}
      onDragOver={onDragOver}
      onDragLeave={onDragLeave}
      onDrop={onDrop}
      onClick={() => fileInputRef.current?.click()}
    >
      <input
        type="file"
        ref={fileInputRef}
        className="hidden"
        accept="image/*"
        onChange={(e) => {
          const file = e.target.files?.[0];
          if (file) handleFile(file);
        }}
      />

      {displayUrl ? (
        <>
          <img
            src={displayUrl}
            alt="Upload"
            className={cn(
              "absolute inset-0 h-full w-full object-contain transition-transform duration-500 group-hover:scale-105",
              aspectRatio === "square" && "aspect-square",
              aspectRatio === "video" && "aspect-video",
              aspectRatio === "portrait" && "aspect-[3/4]",
            )}
          />
          <div className="absolute inset-0 flex items-center justify-center bg-black/40 opacity-0 group-hover:opacity-100 transition-opacity">
            {isUploading ? (
              <Loader2 className="h-8 w-8 animate-spin text-white" />
            ) : (
              <div className="flex flex-col items-center gap-2 text-white">
                <Camera className="h-8 w-8" />
                <span className="text-xs font-medium">Trocar imagem</span>
              </div>
            )}
          </div>
        </>
      ) : isStorageId && !signedUrl ? (
        <div className="flex flex-col items-center justify-center py-10 gap-2 text-muted-foreground">
          <Loader2 className="h-8 w-8 animate-spin" />
          <p className="text-sm">Carregando imagem...</p>
        </div>
      ) : (
        <div className="flex flex-col items-center justify-center py-10 gap-2 text-muted-foreground">
          {isUploading ? (
            <Loader2 className="h-8 w-8 animate-spin" />
          ) : (
            <>
              <Upload className="h-8 w-8" />
              <p className="text-sm">Arraste ou clique para upload</p>
            </>
          )}
        </div>
      )}
    </div>
  );
}
