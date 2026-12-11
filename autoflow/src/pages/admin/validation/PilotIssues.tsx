import React, { useMemo, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { toast } from "@/lib/notify";
import {
  Bug,
  Plus,
  Loader2,
  AlertTriangle,
  CheckCircle2,
  Search,
} from "lucide-react";
import { cn } from "@/lib/utils";
import type { Doc, Id } from "@convex/_generated/dataModel";

type CtMinimal = {
  _id: Id<"cts">;
  name: string;
  subdomain?: string | undefined;
  pilotEnabled: boolean;
};

type PilotIssueDoc = Doc<"pilotIssues">;

const PRIORITY_OPTIONS = [
  { value: "P0", label: "P0", color: "bg-red-500/10 text-red-400 border-red-500/20" },
  { value: "P1", label: "P1", color: "bg-primary/10 text-primary border-primary/20" },
  { value: "P2", label: "P2", color: "bg-yellow-500/10 text-yellow-400 border-yellow-500/20" },
  { value: "P3", label: "P3", color: "bg-blue-500/10 text-blue-400 border-blue-500/20" },
] as const;

const STATUS_OPTIONS = [
  { value: "aberto", label: "Aberto" },
  { value: "investigando", label: "Investigando" },
  { value: "corrigindo", label: "Corrigindo" },
  { value: "aguardando_teste", label: "Aguardando teste" },
  { value: "resolvido", label: "Resolvido" },
  { value: "descartado", label: "Descartado" },
] as const;

const REPORTED_BY_OPTIONS = [
  { value: "professor", label: "Professor" },
  { value: "aluno", label: "Aluno" },
  { value: "admin", label: "Admin" },
  { value: "sistema", label: "Sistema" },
] as const;

const AREA_OPTIONS = [
  { value: "cadastro", label: "Cadastro" },
  { value: "pix", label: "Pix" },
  { value: "pagamentos", label: "Pagamentos" },
  { value: "dashboard", label: "Dashboard" },
  { value: "inadimplentes", label: "Inadimplentes" },
  { value: "cupom", label: "Cupom" },
  { value: "qr_code", label: "QR Code" },
  { value: "eventos", label: "Eventos" },
  { value: "loja", label: "Loja" },
  { value: "patrocinadores", label: "Patrocinadores" },
  { value: "onboarding", label: "Onboarding" },
  { value: "autenticacao", label: "Autenticação" },
  { value: "outro", label: "Outro" },
] as const;

export default function PilotIssues() {
  const { adminPassword } = useAdminAuth();

  const cts = useQuery(
    api.cts.listMinimalForAdmin,
    adminPassword ? { adminPassword } : "skip",
  ) as CtMinimal[] | undefined;

  const [ctId, setCtId] = useState<Id<"cts"> | "">("");
  const [search, setSearch] = useState("");
  const [filterStatus, setFilterStatus] = useState<(typeof STATUS_OPTIONS)[number]["value"] | "">("");
  const [filterPriority, setFilterPriority] = useState<(typeof PRIORITY_OPTIONS)[number]["value"] | "">("");

  const stats = useQuery(
    api.pilotIssues.getStatsByCt,
    adminPassword && ctId ? { adminPassword, ctId } : "skip",
  );

  const issues = useQuery(
    api.pilotIssues.listByCt,
    adminPassword && ctId
      ? {
          adminPassword,
          ctId,
          status: filterStatus || undefined,
          priority: filterPriority || undefined,
          limit: 300,
        }
      : "skip",
  ) as PilotIssueDoc[] | undefined;

  const createIssue = useMutation(api.pilotIssues.create);
  const updateIssue = useMutation(api.pilotIssues.update);

  const [isNewOpen, setIsNewOpen] = useState(false);
  const [newIssue, setNewIssue] = useState({
    title: "",
    description: "",
    reportedBy: "professor" as const,
    area: "outro" as const,
    priority: "P2" as const,
    reproductionSteps: "",
    expectedBehavior: "",
    actualBehavior: "",
    evidenceUrl: "",
    workaround: "",
    relatedFiles: "",
  });

  const filteredIssues = useMemo(() => {
    if (!issues) return [];
    const q = search.trim().toLowerCase();
    if (!q) return issues;
    return issues.filter(
      (i: PilotIssueDoc) =>
        i.title.toLowerCase().includes(q) ||
        i.description.toLowerCase().includes(q),
    );
  }, [issues, search]);

  if (!adminPassword) {
    return null;
  }

  if (cts === undefined) {
    return (
      <div className="flex items-center justify-center h-[400px]">
        <Loader2 className="w-8 h-8 animate-spin text-primary" />
      </div>
    );
  }

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!ctId) {
      toast.error("Selecione um CT.");
      return;
    }
    if (!newIssue.title.trim() || !newIssue.description.trim()) {
      toast.error("Título e descrição são obrigatórios.");
      return;
    }

    try {
      await createIssue({
        adminPassword,
        ctId,
        title: newIssue.title.trim(),
        description: newIssue.description.trim(),
        reportedBy: newIssue.reportedBy,
        area: newIssue.area,
        priority: newIssue.priority,
        reproductionSteps: newIssue.reproductionSteps.trim() || undefined,
        expectedBehavior: newIssue.expectedBehavior.trim() || undefined,
        actualBehavior: newIssue.actualBehavior.trim() || undefined,
        evidenceUrl: newIssue.evidenceUrl.trim() || undefined,
        workaround: newIssue.workaround.trim() || undefined,
        relatedFiles: newIssue.relatedFiles
          .split("\n")
          .map((s) => s.trim())
          .filter(Boolean),
      });
      toast.success("Bug registrado!");
      setIsNewOpen(false);
      setNewIssue({
        title: "",
        description: "",
        reportedBy: "professor",
        area: "outro",
        priority: "P2",
        reproductionSteps: "",
        expectedBehavior: "",
        actualBehavior: "",
        evidenceUrl: "",
        workaround: "",
        relatedFiles: "",
      });
    } catch (err: any) {
      toast.error(err?.message || "Erro ao registrar bug.");
    }
  };

  return (
    <div className="space-y-6 p-14">
      <div className="flex flex-col gap-2">
        <h1 className="text-3xl font-bold text-white tracking-tight flex items-center gap-3">
          <Bug className="w-8 h-8 text-primary" />
          Bugs do Piloto (produção)
        </h1>
        <p className="text-[#B8BDC7]">
          Registro operacional de bugs reais por CT — com prioridade, status e histórico.
        </p>
      </div>

      <Card className="bg-card border-card-border rounded-2xl shadow-card">
        <CardHeader className="pb-3">
          <CardTitle className="text-white text-base">Filtros</CardTitle>
        </CardHeader>
        <CardContent className="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div className="space-y-2">
            <Label className="text-xs font-bold uppercase text-[#6A7180]">CT</Label>
            <Select value={ctId} onValueChange={(v) => setCtId(v as any)}>
              <SelectTrigger className="bg-background border-card-border h-11">
                <SelectValue placeholder="Selecione um CT..." />
              </SelectTrigger>
              <SelectContent className="bg-card border-card-border text-white">
                {cts.map((ct: CtMinimal) => (
                  <SelectItem key={ct._id} value={ct._id} className="text-white">
                    {ct.name}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>

          <div className="space-y-2">
            <Label className="text-xs font-bold uppercase text-[#6A7180]">Status</Label>
            <Select value={filterStatus} onValueChange={(v) => setFilterStatus(v as any)}>
              <SelectTrigger className="bg-background border-card-border h-11">
                <SelectValue placeholder="Todos" />
              </SelectTrigger>
              <SelectContent className="bg-card border-card-border text-white">
                <SelectItem value="">Todos</SelectItem>
                {STATUS_OPTIONS.map((s) => (
                  <SelectItem key={s.value} value={s.value}>
                    {s.label}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>

          <div className="space-y-2">
            <Label className="text-xs font-bold uppercase text-[#6A7180]">Prioridade</Label>
            <Select value={filterPriority} onValueChange={(v) => setFilterPriority(v as any)}>
              <SelectTrigger className="bg-background border-card-border h-11">
                <SelectValue placeholder="Todas" />
              </SelectTrigger>
              <SelectContent className="bg-card border-card-border text-white">
                <SelectItem value="">Todas</SelectItem>
                {PRIORITY_OPTIONS.map((p) => (
                  <SelectItem key={p.value} value={p.value}>
                    {p.label}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>

          <div className="space-y-2">
            <Label className="text-xs font-bold uppercase text-[#6A7180]">Busca</Label>
            <div className="relative">
              <Search className="w-4 h-4 text-[#6A7180] absolute left-3 top-1/2 -translate-y-1/2" />
              <Input
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                className="bg-background border-card-border h-11 pl-9"
                placeholder="Título/descrição..."
                disabled={!ctId}
              />
            </div>
          </div>
        </CardContent>
      </Card>

      {ctId && stats && (
        <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
          <Card className="bg-card border-card-border rounded-2xl shadow-card">
            <CardContent className="pt-6">
              <div className="text-[10px] text-[#6A7180] uppercase font-bold mb-2">
                Abertos
              </div>
              <div className="text-2xl font-bold text-white">{stats.openTotal}</div>
            </CardContent>
          </Card>
          <Card className="bg-card border-card-border rounded-2xl shadow-card">
            <CardContent className="pt-6">
              <div className="text-[10px] text-[#6A7180] uppercase font-bold mb-2 flex items-center gap-2">
                <AlertTriangle className="w-4 h-4 text-red-400" />
                P0 abertos
              </div>
              <div className="text-2xl font-bold text-white">{stats.openP0}</div>
            </CardContent>
          </Card>
          <Card className="bg-card border-card-border rounded-2xl shadow-card">
            <CardContent className="pt-6">
              <div className="text-[10px] text-[#6A7180] uppercase font-bold mb-2 flex items-center gap-2">
                <AlertTriangle className="w-4 h-4 text-primary" />
                P1 abertos
              </div>
              <div className="text-2xl font-bold text-white">{stats.openP1}</div>
            </CardContent>
          </Card>
          <Card className="bg-card border-card-border rounded-2xl shadow-card">
            <CardContent className="pt-6">
              <div className="text-[10px] text-[#6A7180] uppercase font-bold mb-2 flex items-center gap-2">
                <CheckCircle2 className="w-4 h-4 text-green-400" />
                Resolvidos
              </div>
              <div className="text-2xl font-bold text-white">{stats.resolvedTotal}</div>
            </CardContent>
          </Card>
        </div>
      )}

      <div className="flex justify-between items-center">
        <div className="text-xs text-[#6A7180]">
          {ctId ? `${filteredIssues.length} itens` : "Selecione um CT para ver bugs."}
        </div>
        <Dialog open={isNewOpen} onOpenChange={setIsNewOpen}>
          <DialogTrigger asChild>
            <Button
              disabled={!ctId}
              className="bg-primary hover:brightness-110 text-white font-bold gap-2 shadow-lg shadow-primary/20"
            >
              <Plus className="w-4 h-4" />
              Registrar bug
            </Button>
          </DialogTrigger>
          <DialogContent fullscreenMobile className="bg-card border-card-border text-white max-w-3xl rounded-2xl shadow-card">
            <DialogHeader>
              <DialogTitle className="text-xl font-bold">Registrar bug do piloto</DialogTitle>
            </DialogHeader>
            <form onSubmit={handleCreate} className="space-y-4 py-2">
              <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Reportado por</Label>
                  <Select value={newIssue.reportedBy} onValueChange={(v) => setNewIssue((s) => ({ ...s, reportedBy: v as any }))}>
                    <SelectTrigger className="bg-background border-card-border h-11">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent className="bg-card border-card-border text-white">
                      {REPORTED_BY_OPTIONS.map((o) => (
                        <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Área</Label>
                  <Select value={newIssue.area} onValueChange={(v) => setNewIssue((s) => ({ ...s, area: v as any }))}>
                    <SelectTrigger className="bg-background border-card-border h-11">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent className="bg-card border-card-border text-white">
                      {AREA_OPTIONS.map((o) => (
                        <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Prioridade</Label>
                  <Select value={newIssue.priority} onValueChange={(v) => setNewIssue((s) => ({ ...s, priority: v as any }))}>
                    <SelectTrigger className="bg-background border-card-border h-11">
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent className="bg-card border-card-border text-white">
                      {PRIORITY_OPTIONS.map((o) => (
                        <SelectItem key={o.value} value={o.value}>{o.label}</SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                </div>
              </div>

              <div className="space-y-2">
                <Label className="text-xs font-bold uppercase text-[#6A7180]">Título</Label>
                <Input
                  value={newIssue.title}
                  onChange={(e) => setNewIssue((s) => ({ ...s, title: e.target.value }))}
                  className="bg-background border-card-border h-11"
                  placeholder="Resumo curto do problema"
                />
              </div>

              <div className="space-y-2">
                <Label className="text-xs font-bold uppercase text-[#6A7180]">Descrição</Label>
                <Textarea
                  value={newIssue.description}
                  onChange={(e) => setNewIssue((s) => ({ ...s, description: e.target.value }))}
                  className="bg-background border-card-border"
                  placeholder="O que aconteceu? Em que tela/fluxo?"
                />
              </div>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Passos para reproduzir (opcional)</Label>
                  <Textarea
                    value={newIssue.reproductionSteps}
                    onChange={(e) => setNewIssue((s) => ({ ...s, reproductionSteps: e.target.value }))}
                    className="bg-background border-card-border"
                  />
                </div>
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Workaround (opcional)</Label>
                  <Textarea
                    value={newIssue.workaround}
                    onChange={(e) => setNewIssue((s) => ({ ...s, workaround: e.target.value }))}
                    className="bg-background border-card-border"
                  />
                </div>
              </div>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Comportamento esperado (opcional)</Label>
                  <Textarea
                    value={newIssue.expectedBehavior}
                    onChange={(e) => setNewIssue((s) => ({ ...s, expectedBehavior: e.target.value }))}
                    className="bg-background border-card-border"
                  />
                </div>
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Comportamento atual (opcional)</Label>
                  <Textarea
                    value={newIssue.actualBehavior}
                    onChange={(e) => setNewIssue((s) => ({ ...s, actualBehavior: e.target.value }))}
                    className="bg-background border-card-border"
                  />
                </div>
              </div>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Evidence URL (opcional)</Label>
                  <Input
                    value={newIssue.evidenceUrl}
                    onChange={(e) => setNewIssue((s) => ({ ...s, evidenceUrl: e.target.value }))}
                    className="bg-background border-card-border h-11"
                    placeholder="Link de print, vídeo, etc."
                  />
                </div>
                <div className="space-y-2">
                  <Label className="text-xs font-bold uppercase text-[#6A7180]">Arquivos relacionados (um por linha)</Label>
                  <Textarea
                    value={newIssue.relatedFiles}
                    onChange={(e) => setNewIssue((s) => ({ ...s, relatedFiles: e.target.value }))}
                    className="bg-background border-card-border"
                    placeholder="src/pages/...\nconvex/..."
                  />
                </div>
              </div>

              <Button type="submit" className="w-full bg-primary hover:brightness-110 text-white font-bold py-6 shadow-lg shadow-primary/20">
                Registrar bug
              </Button>
            </form>
          </DialogContent>
        </Dialog>
      </div>

      {ctId && issues === undefined && (
        <div className="flex items-center justify-center h-[240px]">
          <Loader2 className="w-8 h-8 animate-spin text-primary" />
        </div>
      )}

      {ctId && issues && filteredIssues.length === 0 && (
        <div className="text-center py-16 bg-card rounded-3xl border-2 border-dashed border-card-border shadow-card">
          <Bug className="w-12 h-12 text-[#6A7180] mx-auto mb-4" />
          <h3 className="text-[#B8BDC7] font-bold">Nenhum bug registrado.</h3>
          <p className="text-[#6A7180] text-sm">Quando aparecer algo real, registre aqui com prioridade.</p>
        </div>
      )}

      {ctId && filteredIssues.length > 0 && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
          {filteredIssues.map((issue: PilotIssueDoc) => {
            const priority = PRIORITY_OPTIONS.find((p) => p.value === issue.priority);
            const isCriticalOpen =
              issue.status !== "resolvido" &&
              issue.status !== "descartado" &&
              (issue.priority === "P0" || issue.priority === "P1");
            return (
              <Card
                key={issue._id}
                className={cn(
                  "bg-card border-card-border rounded-2xl shadow-card transition-all hover:bg-white/5",
                  isCriticalOpen && "border-l-4 border-l-red-500",
                )}
              >
                <CardHeader className="pb-2">
                  <div className="flex justify-between gap-3 items-start">
                    <div className="min-w-0">
                      <CardTitle className="text-white text-base line-clamp-1">
                        {issue.title}
                      </CardTitle>
                      <div className="flex gap-2 flex-wrap mt-2">
                        <Badge variant="outline" className={cn("text-[10px]", priority?.color)}>
                          {issue.priority}
                        </Badge>
                        <Badge variant="outline" className="text-[10px] border-card-border text-[#B8BDC7]">
                          {issue.area}
                        </Badge>
                        <Badge
                          variant="outline"
                          className={cn(
                            "text-[10px] border-card-border",
                            issue.status === "resolvido"
                              ? "text-green-400"
                              : issue.status === "descartado"
                                ? "text-[#6A7180]"
                                : "text-primary",
                          )}
                        >
                          {issue.status}
                        </Badge>
                      </div>
                    </div>

                    <Select
                      value={issue.status}
                      onValueChange={(val) =>
                        void updateIssue({ adminPassword, id: issue._id, status: val as any })
                      }
                    >
                      <SelectTrigger className="h-8 text-[10px] bg-white/5 border-card-border w-fit min-w-[160px]">
                        <SelectValue />
                      </SelectTrigger>
                      <SelectContent className="bg-card border-card-border text-white">
                        {STATUS_OPTIONS.map((s) => (
                          <SelectItem key={s.value} value={s.value} className="text-[10px]">
                            {s.label}
                          </SelectItem>
                        ))}
                      </SelectContent>
                    </Select>
                  </div>
                </CardHeader>
                <CardContent className="space-y-3">
                  <p className="text-sm text-[#B8BDC7] whitespace-pre-wrap line-clamp-4">
                    {issue.description}
                  </p>
                  {issue.evidenceUrl && (
                    <a
                      href={issue.evidenceUrl}
                      target="_blank"
                      rel="noreferrer"
                      className="text-xs text-primary hover:text-gold-light underline"
                    >
                      Evidência
                    </a>
                  )}
                  <div className="text-[10px] text-[#6A7180] flex justify-between">
                    <span>Reportado por: {issue.reportedBy}</span>
                    <span>{new Date(issue.createdAt).toLocaleDateString("pt-BR")}</span>
                  </div>
                </CardContent>
              </Card>
            );
          })}
        </div>
      )}
    </div>
  );
}

