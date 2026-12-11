import { useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { useToast } from "@/hooks/use-toast";
import {
  Sheet,
  SheetContent,
  SheetHeader,
  SheetTitle,
} from "@/components/ui/sheet";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Checkbox } from "@/components/ui/checkbox";

type Props = {
  leadId: Id<"crmLeads"> | null;
  open: boolean;
  onOpenChange: (open: boolean) => void;
};

export function RegisterConversationSheet({
  leadId,
  open,
  onOpenChange,
}: Props) {
  const { adminPassword } = useAdminAuth();
  const { toast } = useToast();
  const createConversation = useMutation(api.validation.createConversation);

  const [notes, setNotes] = useState("");
  const [talkedRealFacts, setTalkedRealFacts] = useState(false);
  const [askedToSeeSystem, setAskedToSeeSystem] = useState(false);
  const [acceptedPilot, setAcceptedPilot] = useState(false);
  const [hadRealPix, setHadRealPix] = useState(false);
  const [loading, setLoading] = useState(false);

  const submit = async () => {
    if (!leadId || !adminPassword || !notes.trim()) return;
    setLoading(true);
    try {
      await createConversation({
        adminPassword,
        leadId,
        notes,
        painsIdentified: [],
        avoidedCompliments: true,
        askedGoodQuestions: true,
        talkedRealFacts,
        askedToSeeSystem,
        acceptedPilot,
        hadRealPix,
      });
      toast({ title: "Conversa registrada" });
      setNotes("");
      onOpenChange(false);
    } catch (e) {
      toast({
        title: "Erro",
        description: e instanceof Error ? e.message : "Falha ao salvar",
        variant: "destructive",
      });
    } finally {
      setLoading(false);
    }
  };

  return (
    <Sheet open={open} onOpenChange={onOpenChange}>
      <SheetContent className="overflow-y-auto">
        <SheetHeader>
          <SheetTitle>Registrar conversa</SheetTitle>
        </SheetHeader>
        <div className="space-y-4 mt-4">
          <div>
            <Label>Notas</Label>
            <Textarea
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              rows={6}
            />
          </div>
          <label className="flex items-center gap-2 text-sm">
            <Checkbox
              checked={talkedRealFacts}
              onCheckedChange={(c) => setTalkedRealFacts(!!c)}
            />
            Falou fatos reais / dor
          </label>
          <label className="flex items-center gap-2 text-sm">
            <Checkbox
              checked={askedToSeeSystem}
              onCheckedChange={(c) => setAskedToSeeSystem(!!c)}
            />
            Pediu para ver o sistema
          </label>
          <label className="flex items-center gap-2 text-sm">
            <Checkbox
              checked={acceptedPilot}
              onCheckedChange={(c) => setAcceptedPilot(!!c)}
            />
            Aceitou piloto
          </label>
          <label className="flex items-center gap-2 text-sm">
            <Checkbox
              checked={hadRealPix}
              onCheckedChange={(c) => setHadRealPix(!!c)}
            />
            Pix real
          </label>
          <Button onClick={submit} disabled={loading || !notes.trim()}>
            Salvar
          </Button>
        </div>
      </SheetContent>
    </Sheet>
  );
}

