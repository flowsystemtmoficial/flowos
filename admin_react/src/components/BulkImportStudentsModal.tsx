import { useMemo, useState, useEffect } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { cn } from "@/lib/utils";
import { AlertCircle, CheckCircle2, Loader2, Upload, Users } from "lucide-react";

type ParsedRow = {
  index: number;
  raw: string;
  name: string;
  phone?: string;
  email?: string;
  error?: string;
};

const validateEmail = (email: string) =>
  String(email)
    .toLowerCase()
    .match(
      /^(([^<>()[\]\\.,;:\s@"]+(\.[^<>()[\]\\.,;:\s@"]+)*)|(".+"))@((\[[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\])|(([a-zA-Z\-0-9]+\.)+[a-zA-Z]{2,}))$/,
    );

function parseRow(raw: string, index: number): ParsedRow {
  const trimmed = raw.trim();
  if (!trimmed) {
    return { index, raw, name: "", error: "Linha vazia" };
  }

  const parts = trimmed.split(/[;,\t]/).map((p) => p.trim());
  const [name, phone, email] = parts;

  if (!name || name.length < 2) {
    return { index, raw, name: name || "", error: "Nome inválido" };
  }

  if (email && !validateEmail(email)) {
    return { index, raw, name, phone: phone || undefined, error: "E-mail inválido" };
  }

  return {
    index,
    raw,
    name,
    phone: phone || undefined,
    email: email || undefined,
  };
}

interface BulkImportStudentsModalProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
}

export function BulkImportStudentsModal({ open, onOpenChange }: BulkImportStudentsModalProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const bulkCreate = useMutation(api.members.bulkCreateStudents);

  const [textInput, setTextInput] = useState("");
  const [categoryId, setCategoryId] = useState("");
  const [planId, setPlanId] = useState("");
  const [dueDay, setDueDay] = useState(10);
  const [isImporting, setIsImporting] = useState(false);

  const categories = useQuery(api.categories.listActiveByCT, token && open ? { token } : "skip");
  const plans = useQuery(api.plans.getPlans, token && open ? { token, type: "monthly" } : "skip");

  useEffect(() => {
    if (!open) {
      setTextInput("");
      setIsImporting(false);
      return;
    }
    if (!categoryId && categories?.[0]) {
      setCategoryId(categories[0]._id);
    }
    if (!planId && plans?.[0]) {
      setPlanId(plans[0]._id);
    }
  }, [open, categories, plans, categoryId, planId]);

  const parsed = useMemo<ParsedRow[]>(() => {
    return textInput
      .split(/\r?\n/)
      .map((line, idx) => parseRow(line, idx + 1))
      .filter((row) => row.raw.trim().length > 0);
  }, [textInput]);

  const validRows = parsed.filter((r) => !r.error);
  const invalidRows = parsed.filter((r) => r.error);

  const selectedPlan = plans?.find((p: any) => p._id === planId);
  const monthlyAmount = selectedPlan?.amount ?? 0;

  const handleImport = async () => {
    if (!token) return;
    if (!categoryId || !planId) {
      toast({
        variant: "destructive",
        title: "Atenção",
        description: "Selecione turma e plano antes de importar.",
      });
      return;
    }
    if (validRows.length === 0) {
      toast({
        variant: "destructive",
        title: "Nenhum aluno válido",
        description: "Cole pelo menos uma linha válida (Nome; Telefone; Email).",
      });
      return;
    }

    setIsImporting(true);
    try {
      const result = await bulkCreate({
        token,
        students: validRows.map((row) => ({
          name: row.name,
          email: row.email,
          phone: row.phone,
          categoryId: categoryId as any,
          planId: planId as any,
          monthlyAmount,
          discountAmount: 0,
          dueDay,
          studentStatus: "active" as const,
          paymentStatus: "pending" as const,
        })),
      });

      const createdCount = result?.created?.length ?? 0;
      const skippedCount = result?.skipped?.length ?? 0;

      toast({
        title: "Importação concluída",
        description: `${createdCount} aluno(s) criado(s)${skippedCount > 0 ? `, ${skippedCount} ignorado(s).` : "."}`,
      });

      if (skippedCount > 0 && result?.skipped) {
        for (const item of result.skipped.slice(0, 3)) {
          toast({
            variant: "destructive",
            title: `Não importado: ${item.name}`,
            description: item.reason,
          });
        }
      }

      onOpenChange(false);
    } catch (error: any) {
      toast({
        variant: "destructive",
        title: "Erro ao importar",
        description: error.message || "Não foi possível importar os alunos.",
      });
    } finally {
      setIsImporting(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="bg-card border-card-border text-foreground w-[95%] sm:max-w-2xl max-h-[92vh] flex flex-col">
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2 text-xl">
            <div className="p-2 rounded-xl bg-orange-500/10 border border-orange-500/20 text-orange-500">
              <Upload className="w-5 h-5" />
            </div>
            Importar alunos em lote
          </DialogTitle>
          <DialogDescription className="text-muted-foreground">
            Cole uma lista de alunos (um por linha). Formato:{" "}
            <code className="text-foreground text-xs bg-muted/30 px-1.5 py-0.5 rounded">
              Nome; Telefone; Email
            </code>
            . Telefone e e-mail são opcionais. Use{" "}
            <code className="text-foreground text-xs bg-muted/30 px-1.5 py-0.5 rounded">;</code>,{" "}
            <code className="text-foreground text-xs bg-muted/30 px-1.5 py-0.5 rounded">,</code> ou
            tab como separador.
          </DialogDescription>
        </DialogHeader>

        <div className="flex-1 overflow-y-auto space-y-4 pr-1">
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div className="space-y-1.5">
              <Label className="text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
                Turma
              </Label>
              <Select value={categoryId} onValueChange={setCategoryId}>
                <SelectTrigger className="h-10 bg-muted/20 border-card-border text-xs">
                  <SelectValue placeholder="Escolha" />
                </SelectTrigger>
                <SelectContent>
                  {(categories || []).map((cat: any) => (
                    <SelectItem key={cat._id} value={cat._id}>
                      {cat.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label className="text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
                Plano mensal
              </Label>
              <Select value={planId} onValueChange={setPlanId}>
                <SelectTrigger className="h-10 bg-muted/20 border-card-border text-xs">
                  <SelectValue placeholder="Escolha" />
                </SelectTrigger>
                <SelectContent>
                  {(plans || []).map((plan: any) => (
                    <SelectItem key={plan._id} value={plan._id}>
                      {plan.name} — R$ {plan.amount}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label className="text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
                Dia de venc.
              </Label>
              <Input
                type="number"
                min={1}
                max={31}
                value={dueDay}
                onChange={(e) => setDueDay(Number(e.target.value))}
                className="h-10 bg-muted/20 border-card-border text-xs"
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label className="text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
              Lista de alunos
            </Label>
            <textarea
              value={textInput}
              onChange={(e) => setTextInput(e.target.value)}
              rows={8}
              spellCheck={false}
              placeholder={`João Silva; (11) 91234-5678; joao@email.com\nMaria Souza; (21) 99876-5432\nPedro Lima`}
              className="w-full rounded-lg border border-card-border bg-muted/20 px-3 py-2.5 text-xs font-mono focus:outline-none focus:ring-2 focus:ring-orange-500/30 resize-none"
            />
            <div className="flex gap-3 text-[10px] text-muted-foreground">
              <span className="inline-flex items-center gap-1">
                <CheckCircle2 className="w-3 h-3 text-emerald-500" />
                {validRows.length} válida(s)
              </span>
              {invalidRows.length > 0 && (
                <span className="inline-flex items-center gap-1">
                  <AlertCircle className="w-3 h-3 text-red-500" />
                  {invalidRows.length} com erro
                </span>
              )}
            </div>
          </div>

          {parsed.length > 0 && (
            <div className="rounded-lg border border-card-border overflow-hidden">
              <div className="bg-muted/20 px-3 py-2 flex items-center gap-2 text-[10px] font-bold uppercase tracking-wide text-muted-foreground">
                <Users className="w-3 h-3" />
                Preview ({parsed.length})
              </div>
              <div className="max-h-44 overflow-y-auto divide-y divide-card-border">
                {parsed.map((row) => (
                  <div
                    key={row.index}
                    className={cn(
                      "px-3 py-2 text-xs flex items-center gap-2",
                      row.error ? "bg-red-500/[0.04]" : "",
                    )}
                  >
                    {row.error ? (
                      <AlertCircle className="w-3.5 h-3.5 text-red-500 shrink-0" />
                    ) : (
                      <CheckCircle2 className="w-3.5 h-3.5 text-emerald-500 shrink-0" />
                    )}
                    <span className="font-medium truncate flex-1">
                      {row.name || <em className="text-muted-foreground">(sem nome)</em>}
                    </span>
                    {row.phone && (
                      <span className="text-muted-foreground text-xs">{row.phone}</span>
                    )}
                    {row.email && (
                      <span className="text-muted-foreground truncate hidden md:inline">
                        {row.email}
                      </span>
                    )}
                    {row.error && (
                      <span className="text-red-500 text-[10px] font-bold uppercase shrink-0">
                        {row.error}
                      </span>
                    )}
                  </div>
                ))}
              </div>
            </div>
          )}

          <p className="text-[10px] text-muted-foreground italic">
            Linhas com e-mail criarão acesso ao portal do aluno com senha padrão{" "}
            <code className="bg-muted/30 px-1 rounded">aluno123</code>. A importação em lote não
            cria pacotes diários.
          </p>
        </div>

        <DialogFooter className="gap-2 pt-3">
          <Button variant="ghost" onClick={() => onOpenChange(false)} disabled={isImporting}>
            Cancelar
          </Button>
          <Button
            onClick={handleImport}
            disabled={isImporting || validRows.length === 0 || !categoryId || !planId}
            className="bg-primary hover:bg-primary/90"
          >
            {isImporting ? (
              <>
                <Loader2 className="w-4 h-4 animate-spin mr-2" />
                Importando...
              </>
            ) : (
              <>
                <Upload className="w-4 h-4 mr-2" />
                Importar {validRows.length > 0 ? validRows.length : ""} aluno(s)
              </>
            )}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
