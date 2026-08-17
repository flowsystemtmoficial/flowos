import { useEffect, useRef, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Camera, Loader2 } from "lucide-react";
import { useToast } from "@/hooks/use-toast";
import { StudentAvatar } from "./studentAvatar";

type Props = {
  studentId: Id<"members">;
  name: string;
  avatarUrl?: string;
  token: string;
  size?: "sm" | "lg";
};

export function StudentPhotoUpload({ studentId, name, avatarUrl, token, size = "lg" }: Props) {
  const { toast } = useToast();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const [isUploading, setIsUploading] = useState(false);
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);

  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);
  const updateAvatar = useMutation(api.members.updateStudentAvatarByStudentId);

  const displayUrl = previewUrl ?? avatarUrl;

  useEffect(() => {
    if (avatarUrl) {
      setPreviewUrl(null);
    }
  }, [avatarUrl]);

  const handleFileUpload = async (event: React.ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    if (!file) return;

    if (!file.type.startsWith("image/")) {
      toast({
        variant: "destructive",
        title: "Selecione uma imagem",
        description: "Use JPG, PNG ou outro formato de imagem.",
      });
      return;
    }

    setPreviewUrl(URL.createObjectURL(file));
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
      await updateAvatar({ token, studentId, storageId });

      toast({
        title: "Foto salva!",
        description: "A foto de perfil do aluno foi atualizada.",
      });
    } catch (error: unknown) {
      setPreviewUrl(null);
      const message = error instanceof Error ? error.message : "Não foi possível salvar a foto.";
      toast({ variant: "destructive", title: "Erro no upload", description: message });
    } finally {
      setIsUploading(false);
      event.target.value = "";
    }
  };

  const cameraButtonSize = size === "lg" ? "w-11 h-11" : "w-9 h-9";
  const cameraIconSize = size === "lg" ? "w-4 h-4" : "w-3.5 h-3.5";

  return (
    <div className="relative shrink-0">
      <StudentAvatar id={studentId} name={name} avatarUrl={displayUrl} size={size} />

      {isUploading && (
        <div className="absolute inset-0 rounded-full bg-background/80 backdrop-blur-sm flex items-center justify-center">
          <Loader2 className="w-7 h-7 animate-spin text-primary" />
        </div>
      )}

      <button
        type="button"
        onClick={() => fileInputRef.current?.click()}
        disabled={isUploading}
        className={`absolute -bottom-1 -right-1 ${cameraButtonSize} bg-primary hover:bg-primary/90 rounded-full shadow-lg flex items-center justify-center transition-all active:scale-95 border-4 border-card disabled:opacity-60`}
        aria-label={avatarUrl ? "Alterar foto do aluno" : "Adicionar foto do aluno"}
      >
        <Camera className={`${cameraIconSize} text-primary-foreground`} />
      </button>

      <input
        ref={fileInputRef}
        type="file"
        accept="image/*"
        className="hidden"
        onChange={(event) => void handleFileUpload(event)}
        disabled={isUploading}
      />
    </div>
  );
}
