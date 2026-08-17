import { useState, useEffect, useRef, useCallback } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useInstructorMe } from "@/hooks/use-instructor-me";
import { useToast } from "@/hooks/use-toast";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Loader2, ShieldCheck, Upload, Image as ImageIcon } from "lucide-react";
import type { Id } from "@convex/_generated/dataModel";

type SaveStatus = "idle" | "saving" | "saved" | "error";

export function InstructorPerfil({ embedded = false }: { embedded?: boolean }) {
  const { token, user } = useAuth();
  const { toast } = useToast();
  const instructor = useInstructorMe(token);

  const updateMyProfile = useMutation(api.members.updateMyProfile);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);

  const [name, setName] = useState("");
  const [phone, setPhone] = useState("");
  const [specialty, setSpecialty] = useState("");
  const [bio, setBio] = useState("");
  const [instagram, setInstagram] = useState("");
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [imageStorageId, setImageStorageId] = useState<Id<"_storage"> | undefined>();
  const [isUploading, setIsUploading] = useState(false);
  const [saveStatus, setSaveStatus] = useState<SaveStatus>("idle");
  const [isReadyForAutoSave, setIsReadyForAutoSave] = useState(false);
  const saveStatusTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const markSaved = useCallback(() => {
    setSaveStatus("saved");
    if (saveStatusTimerRef.current) clearTimeout(saveStatusTimerRef.current);
    saveStatusTimerRef.current = setTimeout(() => setSaveStatus("idle"), 2000);
  }, []);

  useEffect(() => {
    if (!instructor) return;

    setIsReadyForAutoSave(false);
    setName(instructor.name);
    setPhone(instructor.phone || "");
    setSpecialty(instructor.specialty || "");
    setBio(instructor.bio || "");
    setInstagram(instructor.instagram || "");
    setPreviewUrl(instructor.imageUrl || null);
    setImageStorageId(instructor.imageStorageId);

    const timer = setTimeout(() => setIsReadyForAutoSave(true), 0);
    return () => clearTimeout(timer);
  }, [instructor]);

  const hasChanges = useCallback(() => {
    if (!instructor) return false;
    return (
      name.trim() !== instructor.name ||
      (phone.trim() || "") !== (instructor.phone || "") ||
      (specialty.trim() || "") !== (instructor.specialty || "") ||
      (bio.trim() || "") !== (instructor.bio || "") ||
      (instagram.trim() || "") !== (instructor.instagram || "") ||
      imageStorageId !== instructor.imageStorageId
    );
  }, [instructor, name, phone, specialty, bio, instagram, imageStorageId]);

  const autoSave = useCallback(async () => {
    if (!token || !hasChanges()) return;

    setSaveStatus("saving");
    try {
      await updateMyProfile({
        token,
        name: name.trim(),
        phone: phone.trim() || undefined,
        specialty: specialty.trim() || undefined,
        bio: bio.trim() || undefined,
        instagram: instagram.trim() || undefined,
        imageStorageId,
      });
      markSaved();
    } catch (error: unknown) {
      setSaveStatus("error");
      const message = error instanceof Error ? error.message : "Erro ao salvar";
      toast({ variant: "destructive", title: "Erro", description: message });
    }
  }, [
    token,
    hasChanges,
    name,
    phone,
    specialty,
    bio,
    instagram,
    imageStorageId,
    updateMyProfile,
    markSaved,
    toast,
  ]);

  useEffect(() => {
    if (!isReadyForAutoSave || !token) return;

    const timer = setTimeout(() => {
      void autoSave();
    }, 800);

    return () => clearTimeout(timer);
  }, [isReadyForAutoSave, token, autoSave, name, phone, specialty, bio, instagram, imageStorageId]);

  useEffect(() => {
    return () => {
      if (saveStatusTimerRef.current) clearTimeout(saveStatusTimerRef.current);
    };
  }, []);

  const handlePhotoUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file || !token) return;
    setIsUploading(true);
    try {
      const postUrl = await generateUploadUrl({ token });
      const result = await fetch(postUrl, {
        method: "POST",
        headers: { "Content-Type": file.type },
        body: file,
      });
      const { storageId } = await result.json();
      setImageStorageId(storageId);
      setPreviewUrl(URL.createObjectURL(file));
    } catch {
      toast({ variant: "destructive", title: "Erro no upload da foto" });
    } finally {
      setIsUploading(false);
    }
  };

  if (!instructor) {
    return (
      <div className="p-6 text-center text-muted-foreground">Carregando perfil do instrutor...</div>
    );
  }

  return (
    <div className={embedded ? "w-full space-y-6" : "p-4 sm:p-6 max-w-2xl mx-auto space-y-6"}>
      <Card className="bg-card border-card-border">
        {!embedded && (
          <CardHeader>
            <CardTitle>Meu perfil</CardTitle>
            <CardDescription>{user?.email}</CardDescription>
          </CardHeader>
        )}
        <CardContent className="space-y-6">
          <div className="flex items-center justify-between gap-3">
            <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-orange-500/10 border border-orange-500/20 text-orange-500 text-xs font-bold uppercase">
              <ShieldCheck className="w-3 h-3" />
              Instrutor
            </div>
            {saveStatus === "saving" && (
              <span className="inline-flex items-center gap-1 text-xs text-orange-400">
                <Loader2 className="w-3 h-3 animate-spin" />
                Salvando...
              </span>
            )}
            {saveStatus === "saved" && <span className="text-xs text-emerald-400">Salvo</span>}
            {saveStatus === "error" && (
              <span className="text-xs text-destructive">Erro ao salvar</span>
            )}
          </div>

          <div className="flex flex-col items-center gap-3">
            <div className="w-24 h-24 rounded-full bg-muted overflow-hidden border border-card-border flex items-center justify-center">
              {previewUrl ? (
                <img src={previewUrl} alt="" className="w-full h-full object-cover" />
              ) : (
                <ImageIcon className="w-10 h-10 text-muted-foreground" />
              )}
            </div>
            <Label className="cursor-pointer text-sm text-primary">
              <span className="inline-flex items-center gap-2">
                {isUploading ? (
                  <Loader2 className="w-4 h-4 animate-spin" />
                ) : (
                  <Upload className="w-4 h-4" />
                )}
                Alterar foto
              </span>
              <input type="file" accept="image/*" className="hidden" onChange={handlePhotoUpload} />
            </Label>
          </div>

          <div className="space-y-2">
            <Label>Nome</Label>
            <Input value={name} onChange={(e) => setName(e.target.value)} />
          </div>
          <div className="space-y-2">
            <Label>Telefone</Label>
            <Input value={phone} onChange={(e) => setPhone(e.target.value)} />
          </div>
          <div className="space-y-2">
            <Label>Especialidade</Label>
            <Input value={specialty} onChange={(e) => setSpecialty(e.target.value)} />
          </div>
          <div className="space-y-2">
            <Label>Instagram</Label>
            <Input value={instagram} onChange={(e) => setInstagram(e.target.value)} />
          </div>
          <div className="space-y-2">
            <Label>Bio</Label>
            <Textarea value={bio} onChange={(e) => setBio(e.target.value)} rows={4} />
          </div>
        </CardContent>
      </Card>
    </div>
  );
}
