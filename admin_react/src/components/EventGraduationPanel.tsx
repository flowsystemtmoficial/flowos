import { useMemo, useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { useToast } from "@/hooks/use-toast";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Badge } from "@/components/ui/badge";
import { GraduationCap, Plus, Trash2, Search, Download } from "lucide-react";
import { cn } from "@/lib/utils";
import type { Id } from "@convex/_generated/dataModel";
import { generateGraduationCertificate } from "@/lib/eventCertificates";

interface Props {
  eventId: Id<"events">;
}

export function EventGraduationPanel({ eventId }: Props) {
  const { token } = useAuth();
  const { toast } = useToast();

  const event = useQuery(api.events.getById, token ? { token, id: eventId } : "skip");
  const { myCT: unidade } = useCt();
  const graduations = useQuery(
    api.events.listGraduationsByEvent,
    token ? { token, eventId } : "skip",
  );
  const students = useQuery(
    api.events.listEligibleStudentsForGraduation,
    token ? { token, eventId } : "skip",
  );
  const addGraduation = useMutation(api.events.addGraduation);
  const removeGraduation = useMutation(api.events.removeGraduation);

  const [search, setSearch] = useState("");
  const [editing, setEditing] = useState<{
    studentId: Id<"members">;
    studentName: string;
    fromLevel: string;
    toLevel: string;
    notes: string;
  } | null>(null);

  const filteredStudents = useMemo(() => {
    if (!students) return [];
    const q = search.toLowerCase().trim();
    const alreadySet = new Set(
      (graduations ?? []).map((g: { studentId: Id<"members"> }) => String(g.studentId)),
    );
    return students
      .filter((s: { _id: Id<"members"> }) => !alreadySet.has(String(s._id)))
      .filter((s: { name: string; email?: string }) => {
        if (!q) return true;
        return s.name.toLowerCase().includes(q) || (s.email ?? "").toLowerCase().includes(q);
      });
  }, [students, graduations, search]);

  const handleAdd = async () => {
    if (!editing || !token) return;
    if (!editing.toLevel.trim()) {
      toast({
        variant: "destructive",
        title: "Informe a faixa/nível concedido.",
      });
      return;
    }
    try {
      await addGraduation({
        token,
        eventId,
        studentId: editing.studentId,
        fromLevel: editing.fromLevel.trim() || undefined,
        toLevel: editing.toLevel.trim(),
        notes: editing.notes.trim() || undefined,
      });
      toast({ title: "Graduação registrada" });
      setEditing(null);
    } catch (e: any) {
      toast({
        variant: "destructive",
        title: "Erro",
        description: e.message,
      });
    }
  };

  const handleRemove = async (id: Id<"eventGraduations">) => {
    if (!token) return;
    if (!confirm("Remover esta graduação?")) return;
    try {
      await removeGraduation({ token, id });
      toast({ title: "Graduação removida" });
    } catch (e: any) {
      toast({
        variant: "destructive",
        title: "Erro",
        description: e.message,
      });
    }
  };

  const handleCertificate = (g: any) => {
    if (!event || !unidade) return;
    try {
      generateGraduationCertificate({
        participantName: g.student?.name ?? "Aluno",
        ctName: unidade.name,
        ctLogoUrl: unidade.logoUrl,
        eventTitle: event.title,
        eventDate: event.startsAt,
        fromLevel: g.fromLevel,
        toLevel: g.toLevel,
      });
    } catch (e: any) {
      toast({
        variant: "destructive",
        title: "Erro ao gerar certificado",
        description: e.message,
      });
    }
  };

  return (
    <div className="grid lg:grid-cols-2 gap-4">
      <div className="rounded-2xl border border-card-border bg-card shadow-card p-4">
        <div className="flex items-center justify-between gap-3 mb-3">
          <h3 className="font-bold text-sm flex items-center gap-2">
            <GraduationCap className="w-4 h-4 text-orange-400" />
            Aprovados ({graduations?.length ?? 0})
          </h3>
        </div>

        {graduations === undefined && (
          <div className="p-8 flex items-center justify-center">
            <div className="animate-spin rounded-full h-6 w-6 border-b-2 border-orange-500" />
          </div>
        )}

        {graduations && graduations.length === 0 && (
          <p className="text-xs text-muted-foreground py-8 text-center">
            Nenhuma promoção registrada ainda.
          </p>
        )}

        <div className="space-y-2">
          {graduations?.map((g: any) => (
            <div
              key={g._id}
              className="flex items-center justify-between gap-3 p-3 rounded-xl border border-card-border bg-muted/20"
            >
              <div className="min-w-0">
                <p className="font-bold text-sm text-foreground truncate">
                  {g.student?.name ?? "Aluno"}
                </p>
                <p className="text-[11px] text-muted-foreground">
                  {g.fromLevel ? (
                    <>
                      <span>{g.fromLevel}</span> →{" "}
                      <strong className="text-orange-400">{g.toLevel}</strong>
                    </>
                  ) : (
                    <strong className="text-orange-400">{g.toLevel}</strong>
                  )}
                </p>
              </div>
              <div className="flex items-center gap-1">
                <Button
                  size="sm"
                  variant="ghost"
                  className="h-8 text-sky-400"
                  onClick={() => handleCertificate(g)}
                >
                  <Download className="w-3.5 h-3.5 mr-1" /> Certificado
                </Button>
                <Button
                  size="sm"
                  variant="ghost"
                  className="h-8 text-red-400"
                  onClick={() => handleRemove(g._id)}
                >
                  <Trash2 className="w-3.5 h-3.5" />
                </Button>
              </div>
            </div>
          ))}
        </div>
      </div>

      <div className="rounded-2xl border border-card-border bg-card shadow-card p-4">
        <h3 className="font-bold text-sm flex items-center gap-2 mb-3">
          <Plus className="w-4 h-4 text-orange-400" /> Adicionar aprovação
        </h3>

        <div className="relative mb-3">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
          <Input
            className="pl-9 h-9"
            placeholder="Buscar aluno..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
        </div>

        <div className="max-h-96 overflow-y-auto space-y-1.5">
          {filteredStudents.slice(0, 30).map((s: any) => (
            <button
              key={s._id}
              onClick={() =>
                setEditing({
                  studentId: s._id,
                  studentName: s.name,
                  fromLevel: "",
                  toLevel: event?.targetLevel ?? "",
                  notes: "",
                })
              }
              className={cn(
                "w-full text-left flex items-center justify-between gap-3 p-2.5 rounded-lg border transition-all",
                editing?.studentId === s._id
                  ? "bg-orange-500/10 border-orange-500/30"
                  : "bg-muted/20 border-card-border hover:border-primary/40",
              )}
            >
              <div className="min-w-0">
                <p className="text-sm font-semibold text-foreground truncate">{s.name}</p>
                {s.email && <p className="text-[11px] text-muted-foreground truncate">{s.email}</p>}
              </div>
            </button>
          ))}
          {filteredStudents.length === 0 && (
            <p className="text-xs text-muted-foreground text-center py-6">
              Todos os alunos elegíveis já foram graduados ou nenhum aluno corresponde à busca.
            </p>
          )}
        </div>

        {editing && (
          <div className="mt-4 space-y-3 border-t border-card-border pt-3">
            <p className="text-xs font-bold text-foreground">Promovendo: {editing.studentName}</p>
            <div className="grid grid-cols-2 gap-2">
              <div>
                <Label className="text-xs">Faixa atual</Label>
                <Input
                  value={editing.fromLevel}
                  onChange={(e) => setEditing({ ...editing, fromLevel: e.target.value })}
                  placeholder="Ex.: Branca"
                />
              </div>
              <div>
                <Label className="text-xs">Faixa concedida *</Label>
                <Input
                  value={editing.toLevel}
                  onChange={(e) => setEditing({ ...editing, toLevel: e.target.value })}
                  placeholder="Ex.: Azul"
                />
              </div>
            </div>
            <div>
              <Label className="text-xs">Observação</Label>
              <Input
                value={editing.notes}
                onChange={(e) => setEditing({ ...editing, notes: e.target.value })}
                placeholder="Comentário interno (opcional)"
              />
            </div>
            <div className="flex gap-2 justify-end">
              <Button size="sm" variant="ghost" onClick={() => setEditing(null)}>
                Cancelar
              </Button>
              <Button size="sm" onClick={handleAdd}>
                Confirmar
              </Button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
