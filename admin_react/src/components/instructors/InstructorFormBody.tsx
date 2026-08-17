import { useEffect, useState, type ReactNode } from "react";
import { FormPageActions } from "@/components/layout/FormPageActions";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { Loader2, Upload, Image as ImageIcon } from "lucide-react";
import type { Id } from "@convex/_generated/dataModel";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { cn } from "@/lib/utils";

const fieldLabelClass = "text-xs font-semibold uppercase tracking-wide text-muted-foreground";

export type InstructorFormRecord = {
  _id: Id<"members">;
  name: string;
  email?: string;
  phone?: string;
  specialty?: string;
  bio?: string;
  instagram?: string;
  imageStorageId?: Id<"_storage">;
  imageUrl?: string | null;
  planId?: Id<"plans">;
  dueDay?: number;
};

function FormSection({
  title,
  children,
  className,
}: {
  title: string;
  children: ReactNode;
  className?: string;
}) {
  return (
    <section
      className={cn(
        "rounded-2xl border border-card-border bg-card/60 p-5 sm:p-6 shadow-card space-y-4",
        className,
      )}
    >
      <h2 className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
        {title}
      </h2>
      {children}
    </section>
  );
}

export type InstructorFormBodyProps = {
  instructor?: InstructorFormRecord | null;
  isNew: boolean;
  cancelHref: string;
  onSaved: (memberId: Id<"members">) => void;
};

export function InstructorFormBody({
  instructor = null,
  isNew,
  cancelHref,
  onSaved,
}: InstructorFormBodyProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const [isSaving, setIsSaving] = useState(false);
  const [isUploading, setIsUploading] = useState(false);

  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [specialty, setSpecialty] = useState("");
  const [bio, setBio] = useState("");
  const [instagram, setInstagram] = useState("");
  const [planId, setPlanId] = useState("");
  const [dueDay, setDueDay] = useState(new Date().getDate());
  const [imageStorageId, setImageStorageId] = useState<Id<"_storage"> | undefined>();
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [hydratedKey, setHydratedKey] = useState<string | null>(null);

  const plans = useQuery(api.plans.getPlans, token ? { token } : "skip");
  const monthlyPlans = plans?.filter((p) => p.type === "monthly") ?? [];

  const createInstructor = useMutation(api.members.createInstructor);
  const updateInstructor = useMutation(api.members.updateInstructor);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);

  useEffect(() => {
    const key = instructor?._id ?? "new";
    if (hydratedKey === key) return;

    if (instructor) {
      setName(instructor.name);
      setEmail(instructor.email || "");
      setPhone(instructor.phone || "");
      setSpecialty(instructor.specialty || "");
      setBio(instructor.bio || "");
      setInstagram(instructor.instagram || "");
      setPlanId(instructor.planId || "");
      setDueDay(instructor.dueDay ?? new Date().getDate());
      setImageStorageId(instructor.imageStorageId);
      setPreviewUrl(instructor.imageUrl || null);
      setHydratedKey(key);
      return;
    }

    setName("");
    setEmail("");
    setPhone("");
    setSpecialty("");
    setBio("");
    setInstagram("");
    const fallbackPlan = monthlyPlans[0];
    setPlanId(fallbackPlan?._id || "");
    setDueDay(new Date().getDate());
    setImageStorageId(undefined);
    setPreviewUrl(null);
    setHydratedKey(key);
  }, [instructor, monthlyPlans, hydratedKey]);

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
      toast({
        variant: "destructive",
        title: "Erro no upload",
        description: "Não foi possível enviar a foto.",
      });
    } finally {
      setIsUploading(false);
    }
  };

  const handleSave = async () => {
    if (!token || !name.trim()) {
      toast({
        variant: "destructive",
        title: "Nome obrigatório",
        description: "Informe o nome do instrutor.",
      });
      return;
    }

    if (isNew && !planId) {
      toast({
        variant: "destructive",
        title: "Plano obrigatório",
        description: "Selecione um plano mensal para o instrutor.",
      });
      return;
    }

    setIsSaving(true);
    try {
      const payload = {
        token,
        name: name.trim(),
        email: email.trim() || undefined,
        phone: phone.trim() || undefined,
        specialty: specialty.trim() || undefined,
        bio: bio.trim() || undefined,
        instagram: instagram.trim() || undefined,
        imageStorageId,
      };

      if (instructor) {
        await updateInstructor({ ...payload, id: instructor._id });
        toast({ title: "Instrutor atualizado" });
        onSaved(instructor._id);
      } else {
        const newId = await createInstructor({
          ...payload,
          planId: planId as Id<"plans">,
          dueDay,
        });
        toast({ title: "Instrutor cadastrado" });
        onSaved(newId);
      }
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Erro ao salvar.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsSaving(false);
    }
  };

  const selectedPlan = monthlyPlans.find((p) => p._id === planId);

  return (
    <>
      <div className="space-y-4">
        <FormSection title="Mídia">
          <div className="flex flex-col sm:flex-row items-center gap-4">
            <div className="w-24 h-24 rounded-full bg-muted flex items-center justify-center overflow-hidden border border-card-border shrink-0">
              {previewUrl ? (
                <img src={previewUrl} alt="" className="w-full h-full object-cover" />
              ) : (
                <ImageIcon className="w-8 h-8 text-muted-foreground" />
              )}
            </div>
            <Label className="cursor-pointer">
              <span className="inline-flex items-center gap-2 text-sm text-primary hover:underline">
                {isUploading ? (
                  <Loader2 className="w-4 h-4 animate-spin" />
                ) : (
                  <Upload className="w-4 h-4" />
                )}
                {isUploading ? "Enviando..." : "Foto (opcional)"}
              </span>
              <input
                type="file"
                accept="image/*"
                className="hidden"
                onChange={handlePhotoUpload}
                disabled={isUploading}
              />
            </Label>
          </div>
        </FormSection>

        <FormSection title="Identificação">
          <div className="space-y-2">
            <Label htmlFor="instructor-name" className={fieldLabelClass}>
              Nome *
            </Label>
            <Input
              id="instructor-name"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="Nome completo"
              className="h-11 bg-card border-card-border"
            />
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div className="space-y-2">
              <Label htmlFor="instructor-email" className={fieldLabelClass}>
                E-mail
              </Label>
              <Input
                id="instructor-email"
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="email@exemplo.com"
                className="h-11 bg-card border-card-border"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="instructor-phone" className={fieldLabelClass}>
                Telefone
              </Label>
              <Input
                id="instructor-phone"
                value={phone}
                onChange={(e) => setPhone(e.target.value)}
                placeholder="(00) 00000-0000"
                className="h-11 bg-card border-card-border"
              />
            </div>
          </div>
        </FormSection>

        {isNew && (
          <FormSection title="Plano mensal">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div className="space-y-2">
                <Label className={fieldLabelClass}>Plano mensal *</Label>
                <Select value={planId} onValueChange={setPlanId}>
                  <SelectTrigger className="h-11 bg-card border-card-border">
                    <SelectValue placeholder="Selecione o plano" />
                  </SelectTrigger>
                  <SelectContent>
                    {monthlyPlans.map((plan) => (
                      <SelectItem key={plan._id} value={plan._id}>
                        {plan.name} — R$ {plan.amount.toFixed(2)}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="space-y-2">
                <Label htmlFor="instructor-due-day" className={fieldLabelClass}>
                  Dia de vencimento
                </Label>
                <Input
                  id="instructor-due-day"
                  type="number"
                  min={1}
                  max={31}
                  value={dueDay}
                  onChange={(e) => setDueDay(Number(e.target.value))}
                  className="h-11 bg-card border-card-border"
                />
              </div>
            </div>
            {selectedPlan && (
              <p className="text-sm text-muted-foreground">
                Mensalidade: R$ {selectedPlan.amount.toFixed(2)}/mês
              </p>
            )}
          </FormSection>
        )}

        <FormSection title="Perfil">
          <div className="space-y-2">
            <Label htmlFor="instructor-specialty" className={fieldLabelClass}>
              Especialidade
            </Label>
            <Input
              id="instructor-specialty"
              value={specialty}
              onChange={(e) => setSpecialty(e.target.value)}
              placeholder="Ex: Muay Thai, BJJ..."
              className="h-11 bg-card border-card-border"
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="instructor-instagram" className={fieldLabelClass}>
              Instagram
            </Label>
            <Input
              id="instructor-instagram"
              value={instagram}
              onChange={(e) => setInstagram(e.target.value)}
              placeholder="@usuario"
              className="h-11 bg-card border-card-border"
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="instructor-bio" className={fieldLabelClass}>
              Bio
            </Label>
            <Textarea
              id="instructor-bio"
              value={bio}
              onChange={(e) => setBio(e.target.value)}
              placeholder="Breve apresentação..."
              rows={4}
              className="bg-card border-card-border resize-none"
            />
          </div>
        </FormSection>

        <FormPageActions
          cancelHref={cancelHref}
          onSubmit={() => void handleSave()}
          isSaving={isSaving}
          submitLabel={isNew ? "Criar instrutor" : "Salvar alterações"}
        />
      </div>
    </>
  );
}
