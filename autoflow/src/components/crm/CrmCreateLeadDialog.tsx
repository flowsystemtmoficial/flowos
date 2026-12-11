import { useEffect, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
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
import { Loader2 } from "lucide-react";
import { toast } from "@/lib/notify";
import {
  AGENCY_SEGMENT_OPTIONS,
  LEAD_ORIGIN_OPTIONS,
  defaultCrmCreateLeadForm,
  type CrmCreateLeadFormState,
} from "@/lib/crm/createLeadForm";

type Props = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

export function CrmCreateLeadDialog({ open, onOpenChange }: Props) {
  const { adminPassword } = useAdminAuth();
  const createLead = useMutation(api.validation.createValidationLead);
  const [form, setForm] = useState<CrmCreateLeadFormState>(defaultCrmCreateLeadForm);
  const [submitting, setSubmitting] = useState(false);

  useEffect(() => {
    if (!open) {
      setForm(defaultCrmCreateLeadForm());
    }
  }, [open]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!adminPassword) return;
    setSubmitting(true);
    try {
      await createLead({
        adminPassword,
        name: form.name.trim(),
        ownerName: form.ownerName.trim() || undefined,
        whatsapp: form.whatsapp.trim(),
        city: form.city.trim(),
        mainModality: form.mainModality || undefined,
        leadOrigin: form.leadOrigin || undefined,
        generalNotes: form.generalNotes.trim() || undefined,
        status: "novo",
      });
      toast.success("Lead criado com sucesso!");
      onOpenChange(false);
    } catch {
      toast.error("Erro ao criar lead.");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent fullscreenMobile className="max-w-lg">
        <DialogHeader>
          <DialogTitle>Novo lead</DialogTitle>
        </DialogHeader>
        <form onSubmit={handleSubmit} className="space-y-4">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div className="space-y-2 sm:col-span-2">
              <Label htmlFor="crm-lead-name">Nome da imobiliária</Label>
              <Input
                id="crm-lead-name"
                required
                value={form.name}
                onChange={(e) => setForm({ ...form, name: e.target.value })}
              />
            </div>
            <div className="space-y-2 sm:col-span-2">
              <Label htmlFor="crm-lead-owner">Corretor / responsável</Label>
              <Input
                id="crm-lead-owner"
                value={form.ownerName}
                onChange={(e) => setForm({ ...form, ownerName: e.target.value })}
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="crm-lead-whatsapp">WhatsApp</Label>
              <Input
                id="crm-lead-whatsapp"
                required
                value={form.whatsapp}
                onChange={(e) => setForm({ ...form, whatsapp: e.target.value })}
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="crm-lead-city">Cidade</Label>
              <Input
                id="crm-lead-city"
                required
                value={form.city}
                onChange={(e) => setForm({ ...form, city: e.target.value })}
              />
            </div>
            <div className="space-y-2">
              <Label>Segmento</Label>
              <Select
                value={form.mainModality || undefined}
                onValueChange={(v) => setForm({ ...form, mainModality: v })}
              >
                <SelectTrigger>
                  <SelectValue placeholder="Selecione..." />
                </SelectTrigger>
                <SelectContent>
                  {AGENCY_SEGMENT_OPTIONS.map((option) => (
                    <SelectItem key={option} value={option}>
                      {option}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label>Origem</Label>
              <Select
                value={form.leadOrigin || undefined}
                onValueChange={(v) => setForm({ ...form, leadOrigin: v })}
              >
                <SelectTrigger>
                  <SelectValue placeholder="Selecione..." />
                </SelectTrigger>
                <SelectContent>
                  {LEAD_ORIGIN_OPTIONS.map((option) => (
                    <SelectItem key={option} value={option}>
                      {option}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2 sm:col-span-2">
              <Label htmlFor="crm-lead-notes">Observações</Label>
              <Textarea
                id="crm-lead-notes"
                value={form.generalNotes}
                onChange={(e) => setForm({ ...form, generalNotes: e.target.value })}
                rows={3}
              />
            </div>
          </div>
          <DialogFooter>
            <Button type="button" variant="outline" onClick={() => onOpenChange(false)}>
              Cancelar
            </Button>
            <Button type="submit" disabled={submitting}>
              {submitting && <Loader2 className="w-4 h-4 mr-2 animate-spin" />}
              Criar lead
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
