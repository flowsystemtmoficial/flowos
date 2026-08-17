import { useRef, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { Loader2, Upload, Video } from "lucide-react";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";

const MAX_VIDEO_BYTES = 80 * 1024 * 1024;

interface VideoUploadProps {
  value: string;
  onChange: (storageId: string) => void;
  className?: string;
}

export function VideoUpload({ value, onChange, className }: VideoUploadProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const [isUploading, setIsUploading] = useState(false);
  const [isDragging, setIsDragging] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);

  const isStorageId = Boolean(value);
  const signedUrl = useQuery(
    api.auth.getFileUrl,
    isStorageId && token ? { token, storageId: value } : "skip",
  );

  const handleFile = async (file: File) => {
    if (!file || !token) return;

    if (!file.type.startsWith("video/")) {
      toast({
        variant: "destructive",
        title: "Arquivo inválido",
        description: "Selecione um vídeo (MP4, WebM ou MOV).",
      });
      return;
    }

    if (file.size > MAX_VIDEO_BYTES) {
      toast({
        variant: "destructive",
        title: "Arquivo muito grande",
        description: "O limite é 80 MB. Para vídeos longos, use um link do YouTube.",
      });
      return;
    }

    setIsUploading(true);
    try {
      const postUrl = await generateUploadUrl({ token });
      const result = await fetch(postUrl, {
        method: "POST",
        headers: { "Content-Type": file.type },
        body: file,
      });

      if (!result.ok) throw new Error("Falha no upload");

      const { storageId } = await result.json();
      onChange(storageId);
      toast({
        title: "Upload concluído",
        description: "O vídeo foi enviado com sucesso.",
      });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Não foi possível enviar o vídeo.";
      toast({
        variant: "destructive",
        title: "Erro no upload",
        description: message,
      });
    } finally {
      setIsUploading(false);
    }
  };

  return (
    <div
      className={cn(
        "group relative overflow-hidden rounded-xl border-2 border-dashed transition-all cursor-pointer",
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
      onClick={() => fileInputRef.current?.click()}
    >
      <input
        type="file"
        ref={fileInputRef}
        className="hidden"
        accept="video/mp4,video/webm,video/quicktime"
        onChange={(e) => {
          const file = e.target.files?.[0];
          if (file) void handleFile(file);
        }}
      />

      {signedUrl ? (
        <div className="p-3">
          <video
            src={signedUrl}
            controls
            playsInline
            className="w-full max-h-48 rounded-lg bg-black"
            onClick={(e) => e.stopPropagation()}
          />
          <p className="mt-2 text-center text-xs text-muted-foreground">
            Clique na área para trocar o vídeo
          </p>
        </div>
      ) : isStorageId && !signedUrl ? (
        <div className="flex flex-col items-center justify-center py-10 gap-2 text-muted-foreground">
          <Loader2 className="h-8 w-8 animate-spin" />
          <p className="text-sm">Carregando vídeo…</p>
        </div>
      ) : (
        <div className="flex flex-col items-center justify-center py-10 gap-2 text-muted-foreground px-4 text-center">
          {isUploading ? (
            <Loader2 className="h-8 w-8 animate-spin" />
          ) : (
            <>
              <Upload className="h-8 w-8" />
              <p className="text-sm font-medium">Arraste ou clique para enviar</p>
              <p className="text-xs flex items-center gap-1">
                <Video className="h-3.5 w-3.5" />
                MP4, WebM ou MOV — até 80 MB
              </p>
            </>
          )}
        </div>
      )}
    </div>
  );
}
