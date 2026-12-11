import React, { useCallback, useEffect, useMemo, useState } from "react";
import { useMutation, usePaginatedQuery, useQuery, useConvex } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { Badge } from "@/components/ui/badge";
import { cn } from "@/lib/utils";
import { useToast } from "@/hooks/use-toast";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import {
  Sheet,
  SheetContent,
  SheetDescription,
  SheetHeader,
  SheetTitle,
} from "@/components/ui/sheet";
import { ScrollArea } from "@/components/ui/scroll-area";
import { Skeleton } from "@/components/ui/skeleton";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { Switch } from "@/components/ui/switch";
import {
  CheckSquare,
  History,
  Pencil,
  Plus,
  Search,
  Trash2,
  FileDown,
  Paperclip,
  Download,
  Loader2,
  Repeat,
  CircleCheck,
  Filter,
  ChevronDown,
  ChevronUp,
} from "lucide-react";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import {
  downloadTasksPdf,
  downloadTasksXlsx,
  type PlatformTaskExportRow,
} from "@/lib/platformTaskExport";

import { useAdminAuth } from "@/hooks/use-admin-auth";
const MAX_EXPORT = 5000;
const NO_ASSIGNEE = "__none__";

const STATUS_OPTIONS = ["todo", "in_progress", "done", "cancelled"] as const;
const PRIORITY_OPTIONS = ["low", "medium", "high", "urgent"] as const;

type TaskStatus = (typeof STATUS_OPTIONS)[number];
type TaskPriority = (typeof PRIORITY_OPTIONS)[number];

const STATUS_LABEL: Record<TaskStatus, string> = {
  todo: "A fazer",
  in_progress: "Em andamento",
  done: "Concluída",
  cancelled: "Cancelada",
};

const PRIORITY_LABEL: Record<TaskPriority, string> = {
  low: "Baixa",
  medium: "Média",
  high: "Alta",
  urgent: "Urgente",
};

const REVISION_FIELD_LABEL: Record<string, string> = {
  title: "Título",
  description: "Descrição",
  priority: "Prioridade",
  status: "Status",
  assigneeId: "Responsável",
  dueAt: "Vencimento",
};

function parseDateStart(s: string): number | undefined {
  if (!s) return undefined;
  const d = new Date(`${s}T00:00:00`);
  return Number.isNaN(d.getTime()) ? undefined : d.getTime();
}

function parseDateEnd(s: string): number | undefined {
  if (!s) return undefined;
  const d = new Date(`${s}T23:59:59.999`);
  return Number.isNaN(d.getTime()) ? undefined : d.getTime();
}

function dueDateToTimestamp(dateStr: string): number | undefined {
  if (!dateStr) return undefined;
  const d = new Date(`${dateStr}T23:59:59.999`);
  return Number.isNaN(d.getTime()) ? undefined : d.getTime();
}

function timestampToDateInput(ts: number | undefined): string {
  if (ts === undefined) return "";
  return format(new Date(ts), "yyyy-MM-dd");
}

/** YYYY-MM-DD do instante em UTC (coerente com geração diária do backend). */
function utcYmd(ts: number): string {
  const d = new Date(ts);
  return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, "0")}-${String(d.getUTCDate()).padStart(2, "0")}`;
}

export default function AdminTasks() {
  const { toast } = useToast();
  const convex = useConvex();
  const { adminPassword } = useAdminAuth();

  const [searchInput, setSearchInput] = useState("");
  const [debouncedSearch, setDebouncedSearch] = useState("");
  useEffect(() => {
    const t = window.setTimeout(() => setDebouncedSearch(searchInput.trim()), 350);
    return () => window.clearTimeout(t);
  }, [searchInput]);

  const [statusKey, setStatusKey] = useState<string>("all");
  const [priorityKey, setPriorityKey] = useState<string>("all");
  const [assigneeKey, setAssigneeKey] = useState<string>("all");
  const [createdFromStr, setCreatedFromStr] = useState("");
  const [createdToStr, setCreatedToStr] = useState("");
  const [dueFromStr, setDueFromStr] = useState("");
  const [dueToStr, setDueToStr] = useState("");

  const listArgs = useMemo(() => {
    const assigneeFilter =
      assigneeKey === "all"
        ? undefined
        : assigneeKey === "unassigned"
          ? ("unassigned" as const)
          : (assigneeKey as Id<"users">);
    return {
      adminPassword: adminPassword!,
      search: debouncedSearch || undefined,
      status:
        statusKey !== "all" ? (statusKey as TaskStatus) : undefined,
      priority:
        priorityKey !== "all" ? (priorityKey as TaskPriority) : undefined,
      assigneeFilter,
      createdFrom: parseDateStart(createdFromStr),
      createdTo: parseDateEnd(createdToStr),
      dueFrom: parseDateStart(dueFromStr),
      dueTo: parseDateEnd(dueToStr),
    };
  }, [
    debouncedSearch,
    statusKey,
    priorityKey,
    assigneeKey,
    createdFromStr,
    createdToStr,
    dueFromStr,
    dueToStr,
  ]);

  const { results, status, loadMore, isLoading } = usePaginatedQuery(
    api.platformTasks.listPaginated,
    listArgs,
    { initialNumItems: 25 },
  );

  const users = useQuery(api.invitations.listUsers, { adminPassword: adminPassword! });

  const [mainTab, setMainTab] = useState<"tasks" | "recurring">("tasks");
  const [showFilters, setShowFilters] = useState(false);
  const recurringList = useQuery(api.platformRecurringTasks.list, {
    adminPassword: adminPassword!,
  });
  const createRecurring = useMutation(api.platformRecurringTasks.create);
  const updateRecurring = useMutation(api.platformRecurringTasks.update);
  const removeRecurring = useMutation(api.platformRecurringTasks.remove);

  const [recurringDialogOpen, setRecurringDialogOpen] = useState(false);
  const [editingRecurringId, setEditingRecurringId] = useState<
    Id<"platformRecurringTasks"> | null
  >(null);
  const [recTitle, setRecTitle] = useState("");
  const [recDescription, setRecDescription] = useState("");
  const [recPriority, setRecPriority] = useState<TaskPriority>("medium");
  const [recAssignee, setRecAssignee] = useState<string>("");
  const [recStartDate, setRecStartDate] = useState(() =>
    format(new Date(), "yyyy-MM-dd"),
  );
  const [recEndDate, setRecEndDate] = useState("");
  const [recNotify, setRecNotify] = useState(false);
  const [recActive, setRecActive] = useState(true);
  const [recSaving, setRecSaving] = useState(false);
  const [deleteRecurringId, setDeleteRecurringId] = useState<
    Id<"platformRecurringTasks"> | null
  >(null);

  const userById = useMemo(() => {
    const m = new Map<string, { name: string; email: string }>();
    for (const u of users ?? []) {
      m.set(u._id, { name: u.name, email: u.email });
    }
    return m;
  }, [users]);

  const createTask = useMutation(api.platformTasks.create);
  const updateTask = useMutation(api.platformTasks.update);
  const removeTask = useMutation(api.platformTasks.remove);
  const genUpload = useMutation(api.platformTasks.generateAttachmentUploadUrl);
  const addAttachment = useMutation(api.platformTasks.addAttachment);
  const removeAttachment = useMutation(api.platformTasks.removeAttachment);

  const [dialogOpen, setDialogOpen] = useState(false);
  const [editingId, setEditingId] = useState<Id<"platformTasks"> | null>(null);
  const [formTitle, setFormTitle] = useState("");
  const [formDescription, setFormDescription] = useState("");
  const [formStatus, setFormStatus] = useState<TaskStatus>("todo");
  const [formPriority, setFormPriority] = useState<TaskPriority>("medium");
  const [formAssignee, setFormAssignee] = useState<string>("");
  const [formDue, setFormDue] = useState("");
  const [saving, setSaving] = useState(false);

  const [historyTaskId, setHistoryTaskId] = useState<Id<"platformTasks"> | null>(null);
  const revisions = useQuery(
    api.platformTasks.listRevisions,
    historyTaskId
      ? { adminPassword: adminPassword!, taskId: historyTaskId }
      : "skip",
  );

  const [deleteId, setDeleteId] = useState<Id<"platformTasks"> | null>(null);
  const [uploading, setUploading] = useState(false);
  const [completingTaskId, setCompletingTaskId] = useState<Id<"platformTasks"> | null>(
    null,
  );

  const openCreate = () => {
    setEditingId(null);
    setFormTitle("");
    setFormDescription("");
    setFormStatus("todo");
    setFormPriority("medium");
    setFormAssignee("");
    setFormDue("");
    setDialogOpen(true);
  };

  const openEdit = (row: (typeof results)[number]) => {
    setEditingId(row._id);
    setFormTitle(row.title);
    setFormDescription(row.description ?? "");
    setFormStatus(row.status);
    setFormPriority(row.priority);
    setFormAssignee(row.assigneeId ?? "");
    setFormDue(timestampToDateInput(row.dueAt));
    setDialogOpen(true);
  };

  const handleSave = async () => {
    const title = formTitle.trim();
    if (!title) {
      toast({
        variant: "destructive",
        title: "Validação",
        description: "Informe o título da tarefa.",
      });
      return;
    }
    setSaving(true);
    try {
      const dueAt = dueDateToTimestamp(formDue);
      const assigneeId =
        formAssignee === "" ? undefined : (formAssignee as Id<"users">);
      if (editingId) {
        await updateTask({
          adminPassword: adminPassword!,
          taskId: editingId,
          title,
          description: formDescription.trim() || undefined,
          status: formStatus,
          priority: formPriority,
          assigneeId: formAssignee === "" ? null : assigneeId,
          dueAt: formDue === "" ? null : dueAt,
        });
        toast({ title: "Tarefa atualizada", description: "Alterações salvas com sucesso." });
      } else {
        await createTask({
          adminPassword: adminPassword!,
          title,
          description: formDescription.trim() || undefined,
          status: formStatus,
          priority: formPriority,
          assigneeId,
          dueAt,
        });
        toast({ title: "Tarefa criada", description: "Nova tarefa registrada." });
      }
      setDialogOpen(false);
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : "Não foi possível salvar.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async () => {
    if (!deleteId) return;
    try {
      await removeTask({ adminPassword: adminPassword!, taskId: deleteId });
      toast({ title: "Tarefa excluída", description: "Removida com sucesso." });
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : "Falha ao excluir.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    } finally {
      setDeleteId(null);
    }
  };

  const handleCompleteTask = async (taskId: Id<"platformTasks">) => {
    setCompletingTaskId(taskId);
    try {
      await updateTask({
        adminPassword: adminPassword!,
        taskId,
        status: "done",
      });
      toast({ title: "Tarefa concluída", description: "Status atualizado para concluída." });
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : "Não foi possível concluir.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    } finally {
      setCompletingTaskId(null);
    }
  };

  const buildExportRows = useCallback(
    (
      tasks: {
        title: string;
        description?: string;
        status: TaskStatus;
        priority: TaskPriority;
        assigneeId?: Id<"users">;
        createdAt: number;
        dueAt?: number;
      }[],
    ): PlatformTaskExportRow[] =>
      tasks.map((t) => ({
        title: t.title,
        description: (t.description ?? "").replace(/\s+/g, " ").slice(0, 500),
        status: STATUS_LABEL[t.status],
        priority: PRIORITY_LABEL[t.priority],
        assignee: t.assigneeId
          ? userById.get(t.assigneeId)?.name ?? t.assigneeId
          : "—",
        createdAt: format(new Date(t.createdAt), "dd/MM/yyyy HH:mm", { locale: ptBR }),
        dueAt: t.dueAt
          ? format(new Date(t.dueAt), "dd/MM/yyyy", { locale: ptBR })
          : "—",
      })),
    [userById],
  );

  const exportArgs = listArgs;

  const runExportPdf = async () => {
    try {
      const data = await convex.query(api.platformTasks.listForExport, exportArgs);
      if (data.length >= MAX_EXPORT) {
        toast({
          title: "Limite de exportação",
          description: `Foram incluídos no máximo ${MAX_EXPORT} registros. Refine os filtros se precisar de outro recorte.`,
        });
      }
      const rows = buildExportRows(data);
      downloadTasksPdf(rows);
      toast({ title: "PDF gerado", description: "Download iniciado." });
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : "Falha ao exportar.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    }
  };

  const runExportXlsx = async () => {
    try {
      const data = await convex.query(api.platformTasks.listForExport, exportArgs);
      if (data.length >= MAX_EXPORT) {
        toast({
          title: "Limite de exportação",
          description: `Foram incluídos no máximo ${MAX_EXPORT} registros. Refine os filtros se precisar de outro recorte.`,
        });
      }
      const rows = buildExportRows(data);
      downloadTasksXlsx(rows);
      toast({ title: "Planilha gerada", description: "Download iniciado." });
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : "Falha ao exportar.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    }
  };

  const handleDownloadAttachment = async (storageId: Id<"_storage">) => {
    try {
      const url = await convex.query(api.platformTasks.getAttachmentUrl, {
        adminPassword: adminPassword!,
        storageId,
      });
      if (url) window.open(url, "_blank", "noopener,noreferrer");
      else
        toast({
          variant: "destructive",
          title: "Arquivo",
          description: "URL não disponível.",
        });
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : "Erro ao obter link.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    }
  };

  const handleFileUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = "";
    if (!file || !editingId) return;
    setUploading(true);
    try {
      const postUrl = await genUpload({ adminPassword: adminPassword! });
      const res = await fetch(postUrl, {
        method: "POST",
        headers: { "Content-Type": file.type || "application/octet-stream" },
        body: file,
      });
      const json = (await res.json()) as { storageId?: string };
      if (!json.storageId) throw new Error("Resposta de upload inválida.");
      await addAttachment({
        adminPassword: adminPassword!,
        taskId: editingId,
        storageId: json.storageId as Id<"_storage">,
        fileName: file.name,
      });
      toast({ title: "Anexo enviado", description: file.name });
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : "Falha no upload.";
      toast({ variant: "destructive", title: "Upload", description: msg });
    } finally {
      setUploading(false);
    }
  };

  const handleRemoveAttachment = async (index: number) => {
    if (!editingId) return;
    try {
      await removeAttachment({
        adminPassword: adminPassword!,
        taskId: editingId,
        index,
      });
      toast({ title: "Anexo removido" });
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : "Erro ao remover.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    }
  };

  const editingTask = useQuery(
    api.platformTasks.getById,
    editingId && dialogOpen
      ? { adminPassword: adminPassword!, taskId: editingId }
      : "skip",
  );

  const clearFilters = () => {
    setSearchInput("");
    setDebouncedSearch("");
    setStatusKey("all");
    setPriorityKey("all");
    setAssigneeKey("all");
    setCreatedFromStr("");
    setCreatedToStr("");
    setDueFromStr("");
    setDueToStr("");
  };

  const openRecurringCreate = () => {
    setEditingRecurringId(null);
    setRecTitle("");
    setRecDescription("");
    setRecPriority("medium");
    setRecAssignee("");
    setRecStartDate(format(new Date(), "yyyy-MM-dd"));
    setRecEndDate("");
    setRecNotify(false);
    setRecActive(true);
    setRecurringDialogOpen(true);
  };

  const openRecurringEdit = (r: NonNullable<typeof recurringList>[number]) => {
    setEditingRecurringId(r._id);
    setRecTitle(r.title);
    setRecDescription(r.description ?? "");
    setRecPriority(r.priority);
    setRecAssignee(r.assigneeId ?? "");
    setRecStartDate(utcYmd(r.startsAt));
    setRecEndDate(r.endsAt !== undefined ? utcYmd(r.endsAt) : "");
    setRecNotify(r.notifyOnSpawn ?? false);
    setRecActive(r.active);
    setRecurringDialogOpen(true);
  };

  const saveRecurring = async () => {
    const title = recTitle.trim();
    if (!title) {
      toast({
        variant: "destructive",
        title: "Validação",
        description: "Informe o título do hábito.",
      });
      return;
    }
    setRecSaving(true);
    try {
      if (editingRecurringId) {
        await updateRecurring({
          adminPassword: adminPassword!,
          recurringId: editingRecurringId,
          title,
          description: recDescription.trim() || undefined,
          priority: recPriority,
          assigneeId: recAssignee === "" ? null : (recAssignee as Id<"users">),
          startDate: recStartDate,
          endDate: recEndDate.trim() === "" ? null : recEndDate,
          active: recActive,
          notifyOnSpawn: recNotify,
        });
        toast({ title: "Hábito atualizado" });
      } else {
        await createRecurring({
          adminPassword: adminPassword!,
          title,
          description: recDescription.trim() || undefined,
          priority: recPriority,
          assigneeId:
            recAssignee === "" ? undefined : (recAssignee as Id<"users">),
          startDate: recStartDate,
          endDate: recEndDate.trim() === "" ? undefined : recEndDate,
          notifyOnSpawn: recNotify,
        });
        toast({
          title: "Hábito criado",
          description: "Se hoje estiver no período, uma tarefa pode ser gerada já.",
        });
      }
      setRecurringDialogOpen(false);
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : "Não foi possível salvar.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    } finally {
      setRecSaving(false);
    }
  };

  const handleDeleteRecurring = async () => {
    if (!deleteRecurringId) return;
    try {
      await removeRecurring({
        adminPassword: adminPassword!,
        recurringId: deleteRecurringId,
      });
      toast({ title: "Hábito removido" });
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : "Falha ao remover.";
      toast({ variant: "destructive", title: "Erro", description: msg });
    } finally {
      setDeleteRecurringId(null);
    }
  };

  return (
    <div className="container max-w-[1400px] py-4 md:py-8 px-3 md:px-4 text-slate-100">
      <div className="mb-6 md:mb-8 flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl md:text-2xl font-bold tracking-tight flex items-center gap-2 text-white">
            <CheckSquare className="h-6 w-6 md:h-8 md:w-8 text-blue-400" />
            Tarefas da plataforma
          </h1>
          <p className="text-xs md:text-sm text-slate-400 mt-0.5">
            Tarefas avulsas, hábitos diários recorrentes e exportação.
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          {mainTab === "tasks" && (
            <div className="flex flex-wrap gap-2 w-full sm:w-auto">
              <Button
                variant="outline"
                size="sm"
                className="flex-1 sm:flex-none border-slate-600 text-slate-200"
                onClick={runExportPdf}
              >
                <FileDown className="h-4 w-4 mr-2" />
                PDF
              </Button>
              <Button
                variant="outline"
                size="sm"
                className="flex-1 sm:flex-none border-slate-600 text-slate-200"
                onClick={runExportXlsx}
              >
                <FileDown className="h-4 w-4 mr-2" />
                Excel
              </Button>
              <Button 
                size="sm"
                onClick={openCreate} 
                className="w-full sm:w-auto bg-blue-600 hover:bg-blue-700"
              >
                <Plus className="h-4 w-4 mr-2" />
                Nova tarefa
              </Button>
            </div>
          )}
          {mainTab === "recurring" && (
            <Button
              size="sm"
              onClick={openRecurringCreate}
              className="w-full sm:w-auto bg-amber-600 hover:bg-amber-700"
            >
              <Repeat className="h-4 w-4 mr-2" />
              Novo hábito
            </Button>
          )}
        </div>
      </div>

      <Tabs
        value={mainTab}
        onValueChange={(v) => setMainTab(v as "tasks" | "recurring")}
        className="w-full"
      >
        <TabsList className="bg-slate-900 border border-slate-800 mb-4 w-full sm:w-auto flex">
          <TabsTrigger value="tasks" className="flex-1 sm:flex-none data-[state=active]:bg-slate-800">
            Tarefas
          </TabsTrigger>
          <TabsTrigger value="recurring" className="flex-1 sm:flex-none data-[state=active]:bg-slate-800">
            Hábitos
          </TabsTrigger>
        </TabsList>

        <TabsContent value="tasks" className="mt-0 space-y-4 md:space-y-6">
      <Card className="bg-slate-900/50 border-slate-800 mb-4 md:mb-6">
        <CardHeader className="pb-3 flex flex-row items-center justify-between">
          <div className="space-y-1">
            <CardTitle className="text-base md:text-lg text-white flex items-center gap-2">
              <Filter className="h-4 w-4 text-slate-400" />
              Filtros
            </CardTitle>
            <CardDescription className="text-xs md:text-sm text-slate-400 hidden sm:block">
              Busca em tempo real e filtros avançados.
            </CardDescription>
          </div>
          <Button
            variant="ghost"
            size="sm"
            className="lg:hidden text-slate-400"
            onClick={() => setShowFilters(!showFilters)}
          >
            {showFilters ? <ChevronUp className="h-4 w-4" /> : <ChevronDown className="h-4 w-4" />}
          </Button>
        </CardHeader>
        <CardContent className={cn("space-y-4", !showFilters && "hidden lg:block")}>
          <div className="flex flex-col gap-4 lg:flex-row lg:items-end">
            <div className="flex-1 space-y-2">
              <Label className="text-xs md:text-sm text-slate-300">Busca</Label>
              <div className="relative">
                <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-slate-500" />
                <Input
                  className="pl-9 bg-slate-950 border-slate-700 h-9"
                  placeholder="Título..."
                  value={searchInput}
                  onChange={(e) => setSearchInput(e.target.value)}
                />
              </div>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3 flex-[2]">
              <div className="space-y-2">
                <Label className="text-xs md:text-sm text-slate-300">Status</Label>
                <Select value={statusKey} onValueChange={setStatusKey}>
                  <SelectTrigger className="bg-slate-950 border-slate-700 h-9">
                    <SelectValue placeholder="Todos" />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="all">Todos</SelectItem>
                    {STATUS_OPTIONS.map((s) => (
                      <SelectItem key={s} value={s}>
                        {STATUS_LABEL[s]}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="space-y-2">
                <Label className="text-xs md:text-sm text-slate-300">Prioridade</Label>
                <Select value={priorityKey} onValueChange={setPriorityKey}>
                  <SelectTrigger className="bg-slate-950 border-slate-700 h-9">
                    <SelectValue placeholder="Todas" />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="all">Todas</SelectItem>
                    {PRIORITY_OPTIONS.map((p) => (
                      <SelectItem key={p} value={p}>
                        {PRIORITY_LABEL[p]}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="space-y-2 sm:col-span-2 lg:col-span-1">
                <Label className="text-xs md:text-sm text-slate-300">Responsável</Label>
                <Select value={assigneeKey} onValueChange={setAssigneeKey}>
                  <SelectTrigger className="bg-slate-950 border-slate-700 h-9">
                    <SelectValue placeholder="Todos" />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="all">Todos</SelectItem>
                    <SelectItem value="unassigned">Sem responsável</SelectItem>
                    {(users ?? []).map((u) => (
                      <SelectItem key={u._id} value={u._id}>
                        {u.name}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
            </div>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
            <div className="space-y-2">
              <Label className="text-xs md:text-sm text-slate-300">Criada de</Label>
              <Input
                type="date"
                className="bg-slate-950 border-slate-700 h-9"
                value={createdFromStr}
                onChange={(e) => setCreatedFromStr(e.target.value)}
              />
            </div>
            <div className="space-y-2">
              <Label className="text-xs md:text-sm text-slate-300">Criada até</Label>
              <Input
                type="date"
                className="bg-slate-950 border-slate-700 h-9"
                value={createdToStr}
                onChange={(e) => setCreatedToStr(e.target.value)}
              />
            </div>
            <div className="space-y-2">
              <Label className="text-xs md:text-sm text-slate-300">Vencimento de</Label>
              <Input
                type="date"
                className="bg-slate-950 border-slate-700 h-9"
                value={dueFromStr}
                onChange={(e) => setDueFromStr(e.target.value)}
              />
            </div>
            <div className="space-y-2">
              <Label className="text-xs md:text-sm text-slate-300">Vencimento até</Label>
              <Input
                type="date"
                className="bg-slate-950 border-slate-700 h-9"
                value={dueToStr}
                onChange={(e) => setDueToStr(e.target.value)}
              />
            </div>
          </div>
          <div className="flex justify-end">
            <Button
              type="button"
              variant="ghost"
              size="sm"
              className="text-slate-400 hover:text-white"
              onClick={clearFilters}
            >
              Limpar filtros
            </Button>
          </div>
        </CardContent>
      </Card>

      <Card className="bg-slate-900/50 border-slate-800">
        <CardContent className="p-0">
          <div className="hidden md:block">
            <ScrollArea className="w-full">
              <Table>
                <TableHeader>
                  <TableRow className="border-slate-800 hover:bg-transparent">
                    <TableHead className="text-slate-300">Título</TableHead>
                    <TableHead className="text-slate-300">Status</TableHead>
                    <TableHead className="text-slate-300">Prioridade</TableHead>
                    <TableHead className="text-slate-300">Responsável</TableHead>
                    <TableHead className="text-slate-300">Criada</TableHead>
                    <TableHead className="text-slate-300">Vencimento</TableHead>
                    <TableHead className="text-slate-300 text-right">Ações</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {status === "LoadingFirstPage" && (
                    <>
                      {[1, 2, 3, 4, 5].map((i) => (
                        <TableRow key={i} className="border-slate-800">
                          <TableCell colSpan={7}>
                            <Skeleton className="h-10 w-full bg-slate-800" />
                          </TableCell>
                        </TableRow>
                      ))}
                    </>
                  )}
                  {status !== "LoadingFirstPage" && results.length === 0 && (
                    <TableRow className="border-slate-800">
                      <TableCell
                        colSpan={7}
                        className="text-center text-slate-500 py-12"
                      >
                        Nenhuma tarefa encontrada com os filtros atuais.
                      </TableCell>
                    </TableRow>
                  )}
                  {results.map((row) => (
                    <TableRow key={row._id} className="border-slate-800">
                      <TableCell className="font-medium text-slate-100 max-w-[220px] truncate">
                        <span className="inline-flex items-center gap-1.5">
                          {row.recurringSourceId && (
                            <Repeat
                              className="h-3.5 w-3.5 shrink-0 text-amber-400"
                              aria-label="Tarefa gerada por hábito"
                            />
                          )}
                          {row.title}
                        </span>
                      </TableCell>
                      <TableCell>
                        <Badge
                          variant="outline"
                          className="border-slate-600 text-slate-200"
                        >
                          {STATUS_LABEL[row.status]}
                        </Badge>
                      </TableCell>
                      <TableCell>
                        <Badge
                          variant="secondary"
                          className="bg-slate-800 text-slate-200"
                        >
                          {PRIORITY_LABEL[row.priority]}
                        </Badge>
                      </TableCell>
                      <TableCell className="text-slate-300 text-sm max-w-[160px] truncate">
                        {row.assigneeId
                          ? userById.get(row.assigneeId)?.name ?? "—"
                          : "—"}
                      </TableCell>
                      <TableCell className="text-slate-400 text-sm whitespace-nowrap">
                        {format(new Date(row.createdAt), "dd/MM/yy HH:mm", {
                          locale: ptBR,
                        })}
                      </TableCell>
                      <TableCell className="text-slate-400 text-sm whitespace-nowrap">
                        {row.dueAt
                          ? format(new Date(row.dueAt), "dd/MM/yyyy", {
                              locale: ptBR,
                            })
                          : "—"}
                      </TableCell>
                      <TableCell className="text-right">
                        <div className="flex justify-end gap-1 flex-wrap">
                          <Button
                            size="icon"
                            variant="ghost"
                            className={
                              row.status === "done" || row.status === "cancelled"
                                ? "text-slate-600 cursor-not-allowed"
                                : "text-slate-400 hover:text-emerald-400"
                            }
                            title={
                              row.status === "done"
                                ? "Já concluída"
                                : row.status === "cancelled"
                                  ? "Tarefa cancelada"
                                  : "Concluir tarefa"
                            }
                            disabled={
                              row.status === "done" ||
                              row.status === "cancelled" ||
                              completingTaskId === row._id
                            }
                            onClick={() => handleCompleteTask(row._id)}
                          >
                            {completingTaskId === row._id ? (
                              <Loader2 className="h-4 w-4 animate-spin" />
                            ) : (
                              <CircleCheck className="h-4 w-4" />
                            )}
                          </Button>
                          <Button
                            size="icon"
                            variant="ghost"
                            className="text-slate-400 hover:text-white"
                            title="Histórico"
                            onClick={() => setHistoryTaskId(row._id)}
                          >
                            <History className="h-4 w-4" />
                          </Button>
                          <Button
                            size="icon"
                            variant="ghost"
                            className="text-slate-400 hover:text-blue-400"
                            title="Editar"
                            onClick={() => openEdit(row)}
                          >
                            <Pencil className="h-4 w-4" />
                          </Button>
                          <Button
                            size="icon"
                            variant="ghost"
                            className="text-slate-400 hover:text-red-400"
                            title="Excluir"
                            onClick={() => setDeleteId(row._id)}
                          >
                            <Trash2 className="h-4 w-4" />
                          </Button>
                        </div>
                      </TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </ScrollArea>
          </div>

          <div className="block md:hidden space-y-3 p-3">
            {status === "LoadingFirstPage" && (
              <div className="space-y-3">
                {[1, 2, 3].map((i) => (
                  <Skeleton key={i} className="h-32 w-full bg-slate-800 rounded-lg" />
                ))}
              </div>
            )}
            {status !== "LoadingFirstPage" && results.length === 0 && (
              <div className="text-center text-slate-500 py-10">
                Nenhuma tarefa encontrada.
              </div>
            )}
            {results.map((row) => (
              <div key={row._id} className="bg-slate-900 border border-slate-800 rounded-lg p-3 space-y-3">
                <div className="flex justify-between items-start gap-2">
                  <div className="space-y-1 min-w-0">
                    <h3 className="font-semibold text-slate-100 flex items-center gap-1.5 truncate">
                      {row.recurringSourceId && <Repeat className="h-3 w-3 text-amber-400" />}
                      {row.title}
                    </h3>
                    <div className="flex flex-wrap gap-1.5">
                      <Badge variant="outline" className="text-[10px] px-1.5 py-0 h-5 border-slate-700 text-slate-300">
                        {STATUS_LABEL[row.status]}
                      </Badge>
                      <Badge variant="secondary" className="text-[10px] px-1.5 py-0 h-5 bg-slate-800 text-slate-300">
                        {PRIORITY_LABEL[row.priority]}
                      </Badge>
                    </div>
                  </div>
                  <div className="flex items-center gap-0.5 shrink-0">
                    <Button
                      size="icon"
                      variant="ghost"
                      className="h-8 w-8 text-slate-400"
                      onClick={() => setHistoryTaskId(row._id)}
                    >
                      <History className="h-4 w-4" />
                    </Button>
                    <Button
                      size="icon"
                      variant="ghost"
                      className="h-8 w-8 text-slate-400"
                      onClick={() => openEdit(row)}
                    >
                      <Pencil className="h-4 w-4" />
                    </Button>
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-2 text-[11px] text-slate-400">
                  <div className="flex flex-col">
                    <span className="text-slate-500 uppercase tracking-tighter font-semibold">Responsável</span>
                    <span className="truncate">
                      {row.assigneeId ? userById.get(row.assigneeId)?.name ?? "—" : "—"}
                    </span>
                  </div>
                  <div className="flex flex-col text-right">
                    <span className="text-slate-500 uppercase tracking-tighter font-semibold">Vencimento</span>
                    <span>
                      {row.dueAt ? format(new Date(row.dueAt), "dd/MM/yyyy", { locale: ptBR }) : "—"}
                    </span>
                  </div>
                </div>

                <div className="pt-2 border-t border-slate-800 flex items-center justify-between">
                  <span className="text-[10px] text-slate-500 italic">
                    Criada em {format(new Date(row.createdAt), "dd/MM/yy", { locale: ptBR })}
                  </span>
                  <div className="flex gap-2">
                    <Button
                      size="sm"
                      variant="ghost"
                      className="h-8 text-red-400 hover:text-red-300 px-2"
                      onClick={() => setDeleteId(row._id)}
                    >
                      <Trash2 className="h-3.5 w-3.5 mr-1" /> Excluir
                    </Button>
                    <Button
                      size="sm"
                      className={cn(
                        "h-8 px-3",
                        row.status === "done" ? "bg-emerald-900/20 text-emerald-500 border-emerald-900/50" : "bg-blue-600 hover:bg-blue-700"
                      )}
                      disabled={row.status === "done" || row.status === "cancelled" || completingTaskId === row._id}
                      onClick={() => handleCompleteTask(row._id)}
                    >
                      {completingTaskId === row._id ? (
                        <Loader2 className="h-3.5 w-3.5 animate-spin mr-1" />
                      ) : (
                        <CircleCheck className="h-3.5 w-3.5 mr-1" />
                      )}
                      {row.status === "done" ? "Concluída" : "Concluir"}
                    </Button>
                  </div>
                </div>
              </div>
            ))}
          </div>

          <div className="p-4 border-t border-slate-800 flex flex-col sm:flex-row items-center justify-between gap-3">
            <p className="text-xs md:text-sm text-slate-500">
              {results.length} tarefa(s)
              {status === "Exhausted" && results.length > 0 ? " · fim" : ""}
            </p>
            {(status === "CanLoadMore" || status === "LoadingMore") && (
              <Button
                variant="outline"
                size="sm"
                className="w-full sm:w-auto border-slate-600 h-9"
                disabled={status === "LoadingMore" || isLoading}
                onClick={() => loadMore(25)}
              >
                {status === "LoadingMore" ? (
                  <>
                    <Loader2 className="h-4 w-4 mr-2 animate-spin" />
                    Carregando...
                  </>
                ) : (
                  "Carregar mais"
                )}
              </Button>
            )}
          </div>
        </CardContent>
      </Card>
        </TabsContent>

        <TabsContent value="recurring" className="mt-0 space-y-4">
          <Card className="bg-slate-900/50 border-slate-800 border-amber-900/30">
            <CardHeader>
              <CardTitle className="text-white flex items-center gap-2">
                <Repeat className="h-5 w-5 text-amber-400" />
                Hábitos diários
              </CardTitle>
              <CardDescription className="text-slate-400">
                Cada hábito ativo gera uma tarefa por dia (calendário UTC). O agendamento
                roda todo dia às 11:00 UTC (~08:00 em Brasília). Defina início e, se quiser,
                data final. Quem for responsável pode receber e-mail ao gerar a tarefa.
              </CardDescription>
            </CardHeader>
            <CardContent className="p-0">
              <div className="hidden md:block">
                <ScrollArea className="w-full">
                  <Table>
                    <TableHeader>
                      <TableRow className="border-slate-800">
                        <TableHead className="text-slate-300">Título</TableHead>
                        <TableHead className="text-slate-300">Frequência</TableHead>
                        <TableHead className="text-slate-300">Responsável</TableHead>
                        <TableHead className="text-slate-300">Período (UTC)</TableHead>
                        <TableHead className="text-slate-300">Última geração</TableHead>
                        <TableHead className="text-slate-300">Ativo</TableHead>
                        <TableHead className="text-slate-300 text-right">Ações</TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {!recurringList && (
                        <TableRow>
                          <TableCell colSpan={7}>
                            <Skeleton className="h-12 w-full bg-slate-800" />
                          </TableCell>
                        </TableRow>
                      )}
                      {recurringList?.length === 0 && (
                        <TableRow>
                          <TableCell
                            colSpan={7}
                            className="text-center text-slate-500 py-10"
                          >
                            Nenhum hábito cadastrado.
                          </TableCell>
                        </TableRow>
                      )}
                      {(recurringList ?? []).map((r) => (
                        <TableRow key={r._id} className="border-slate-800">
                          <TableCell className="font-medium text-slate-100 max-w-[200px] truncate">
                            {r.title}
                          </TableCell>
                          <TableCell>
                            <Badge variant="outline" className="border-amber-700 text-amber-200">
                              Diária
                            </Badge>
                          </TableCell>
                          <TableCell className="text-slate-300 text-sm max-w-[140px] truncate">
                            {r.assigneeId
                              ? userById.get(r.assigneeId)?.name ?? "—"
                              : "—"}
                          </TableCell>
                          <TableCell className="text-slate-400 text-xs whitespace-nowrap">
                            {utcYmd(r.startsAt)}
                            {r.endsAt !== undefined
                              ? ` → ${utcYmd(r.endsAt)}`
                              : " → ∞"}
                          </TableCell>
                          <TableCell className="text-slate-400 text-sm">
                            {r.lastSpawnedDay ?? "—"}
                          </TableCell>
                          <TableCell>
                            <Badge
                              variant={r.active ? "default" : "secondary"}
                              className={
                                r.active ? "bg-emerald-700" : "bg-slate-700"
                              }
                            >
                              {r.active ? "Sim" : "Pausado"}
                            </Badge>
                          </TableCell>
                          <TableCell className="text-right">
                            <div className="flex justify-end gap-1">
                              <Button
                                size="icon"
                                variant="ghost"
                                className="text-slate-400 hover:text-blue-400"
                                title="Editar"
                                onClick={() => openRecurringEdit(r)}
                              >
                                <Pencil className="h-4 w-4" />
                              </Button>
                              <Button
                                size="icon"
                                variant="ghost"
                                className="text-slate-400 hover:text-red-400"
                                title="Excluir definição"
                                onClick={() => setDeleteRecurringId(r._id)}
                              >
                                <Trash2 className="h-4 w-4" />
                              </Button>
                            </div>
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                </ScrollArea>
              </div>

              <div className="block md:hidden space-y-3 p-3">
                {!recurringList && (
                  <div className="space-y-3">
                    {[1, 2].map((i) => (
                      <Skeleton key={i} className="h-32 w-full bg-slate-800 rounded-lg" />
                    ))}
                  </div>
                )}
                {recurringList?.length === 0 && (
                  <div className="text-center text-slate-500 py-10">
                    Nenhum hábito cadastrado.
                  </div>
                )}
                {(recurringList ?? []).map((r) => (
                  <div key={r._id} className="bg-slate-900 border border-slate-800 rounded-lg p-3 space-y-3">
                    <div className="flex justify-between items-start">
                      <div className="space-y-1">
                        <h3 className="font-semibold text-slate-100">{r.title}</h3>
                        <div className="flex gap-2">
                          <Badge variant="outline" className="text-[10px] border-amber-700 text-amber-200">
                            Diária
                          </Badge>
                          <Badge
                            variant={r.active ? "default" : "secondary"}
                            className={cn("text-[10px]", r.active ? "bg-emerald-700" : "bg-slate-700")}
                          >
                            {r.active ? "Ativo" : "Pausado"}
                          </Badge>
                        </div>
                      </div>
                      <div className="flex gap-1">
                        <Button
                          size="icon"
                          variant="ghost"
                          className="h-8 w-8 text-slate-400"
                          onClick={() => openRecurringEdit(r)}
                        >
                          <Pencil className="h-4 w-4" />
                        </Button>
                        <Button
                          size="icon"
                          variant="ghost"
                          className="h-8 w-8 text-slate-400"
                          onClick={() => setDeleteRecurringId(r._id)}
                        >
                          <Trash2 className="h-4 w-4" />
                        </Button>
                      </div>
                    </div>

                    <div className="grid grid-cols-2 gap-2 text-[11px] text-slate-400">
                      <div className="flex flex-col">
                        <span className="text-slate-500 uppercase font-semibold tracking-tighter">Responsável</span>
                        <span>{r.assigneeId ? userById.get(r.assigneeId)?.name ?? "—" : "—"}</span>
                      </div>
                      <div className="flex flex-col text-right">
                        <span className="text-slate-500 uppercase font-semibold tracking-tighter">Última Geração</span>
                        <span>{r.lastSpawnedDay ?? "—"}</span>
                      </div>
                    </div>

                    <div className="text-[11px] text-slate-500 border-t border-slate-800 pt-2">
                      Período: {utcYmd(r.startsAt)} {r.endsAt !== undefined ? ` até ${utcYmd(r.endsAt)}` : " (contínuo)"}
                    </div>
                  </div>
                ))}
              </div>
            </CardContent>
          </Card>
        </TabsContent>
      </Tabs>

      <Dialog open={dialogOpen} onOpenChange={setDialogOpen}>
        <DialogContent fullscreenMobile className="bg-slate-950 border-slate-800 text-slate-100 max-w-lg">
          <DialogHeader>
            <DialogTitle>
              {editingId ? "Editar tarefa" : "Nova tarefa"}
            </DialogTitle>
            <DialogDescription className="text-slate-400">
              Preencha os dados. O responsável recebe e-mail ao ser atribuído ou quando a atribuição mudar.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-4 py-2">
            <div className="space-y-2">
              <Label>Título</Label>
              <Input
                value={formTitle}
                onChange={(e) => setFormTitle(e.target.value)}
                className="bg-slate-900 border-slate-700"
              />
            </div>
            <div className="space-y-2">
              <Label>Descrição</Label>
              <Textarea
                value={formDescription}
                onChange={(e) => setFormDescription(e.target.value)}
                className="bg-slate-900 border-slate-700 min-h-[100px]"
              />
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div className="space-y-2">
                <Label>Status</Label>
                <Select
                  value={formStatus}
                  onValueChange={(v) => setFormStatus(v as TaskStatus)}
                >
                  <SelectTrigger className="bg-slate-900 border-slate-700">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {STATUS_OPTIONS.map((s) => (
                      <SelectItem key={s} value={s}>
                        {STATUS_LABEL[s]}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="space-y-2">
                <Label>Prioridade</Label>
                <Select
                  value={formPriority}
                  onValueChange={(v) => setFormPriority(v as TaskPriority)}
                >
                  <SelectTrigger className="bg-slate-900 border-slate-700">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {PRIORITY_OPTIONS.map((p) => (
                      <SelectItem key={p} value={p}>
                        {PRIORITY_LABEL[p]}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
            </div>
            <div className="space-y-2">
              <Label>Responsável</Label>
              <Select
                value={formAssignee || NO_ASSIGNEE}
                onValueChange={(v) =>
                  setFormAssignee(v === NO_ASSIGNEE ? "" : v)
                }
              >
                <SelectTrigger className="bg-slate-900 border-slate-700">
                  <SelectValue placeholder="Nenhum" />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value={NO_ASSIGNEE}>Nenhum</SelectItem>
                  {(users ?? []).map((u) => (
                    <SelectItem key={u._id} value={u._id}>
                      {u.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label>Vencimento</Label>
              <Input
                type="date"
                className="bg-slate-900 border-slate-700"
                value={formDue}
                onChange={(e) => setFormDue(e.target.value)}
              />
            </div>
            {editingId && editingTask && (
              <div className="space-y-2 rounded-lg border border-slate-800 p-3">
                <div className="flex items-center justify-between">
                  <Label className="flex items-center gap-2">
                    <Paperclip className="h-4 w-4" />
                    Anexos
                  </Label>
                  <div>
                    <input
                      type="file"
                      className="hidden"
                      id="task-attach"
                      onChange={handleFileUpload}
                      disabled={uploading}
                    />
                    <Button
                      type="button"
                      size="sm"
                      variant="outline"
                      className="border-slate-600"
                      disabled={uploading}
                      onClick={() =>
                        document.getElementById("task-attach")?.click()
                      }
                    >
                      {uploading ? (
                        <Loader2 className="h-4 w-4 animate-spin" />
                      ) : (
                        "Adicionar"
                      )}
                    </Button>
                  </div>
                </div>
                <ul className="space-y-2 text-sm">
                  {(editingTask.attachmentIds ?? []).map((sid, idx) => (
                    <li
                      key={sid}
                      className="flex items-center justify-between gap-2 text-slate-300"
                    >
                      <span className="truncate">
                        {editingTask.attachmentNames?.[idx] ?? sid}
                      </span>
                      <div className="flex gap-1 shrink-0">
                        <Button
                          type="button"
                          size="icon"
                          variant="ghost"
                          className="h-8 w-8"
                          title="Baixar"
                          onClick={() => handleDownloadAttachment(sid)}
                        >
                          <Download className="h-4 w-4" />
                        </Button>
                        <Button
                          type="button"
                          size="icon"
                          variant="ghost"
                          className="h-8 w-8 text-red-400"
                          title="Remover"
                          onClick={() => handleRemoveAttachment(idx)}
                        >
                          <Trash2 className="h-4 w-4" />
                        </Button>
                      </div>
                    </li>
                  ))}
                  {(editingTask.attachmentIds ?? []).length === 0 && (
                    <li className="text-slate-500">Nenhum anexo.</li>
                  )}
                </ul>
              </div>
            )}
          </div>
          <DialogFooter className="flex-col sm:flex-row gap-2">
            <Button variant="ghost" className="w-full sm:w-auto" onClick={() => setDialogOpen(false)}>
              Cancelar
            </Button>
            <Button
              className="w-full sm:w-auto bg-blue-600 hover:bg-blue-700"
              onClick={handleSave}
              disabled={saving}
            >
              {saving ? (
                <Loader2 className="h-4 w-4 animate-spin" />
              ) : (
                "Salvar"
              )}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Sheet open={!!historyTaskId} onOpenChange={(o) => !o && setHistoryTaskId(null)}>
        <SheetContent className="bg-slate-950 border-slate-800 text-slate-100 w-full sm:max-w-md overflow-y-auto">
          <SheetHeader>
            <SheetTitle>Histórico de alterações</SheetTitle>
            <SheetDescription className="text-slate-400">
              Registro de auditoria por campo (super admin).
            </SheetDescription>
          </SheetHeader>
          <div className="mt-6 space-y-4">
            {!revisions && (
              <div className="flex justify-center py-8">
                <Loader2 className="h-8 w-8 animate-spin text-slate-500" />
              </div>
            )}
            {revisions?.length === 0 && (
              <p className="text-slate-500 text-sm">Sem alterações registradas.</p>
            )}
            {revisions?.map((r) => (
              <div
                key={r._id}
                className="border-l-2 border-blue-600 pl-3 py-1 text-sm"
              >
                <p className="font-medium text-slate-200">
                  {REVISION_FIELD_LABEL[r.field] ?? r.field}
                </p>
                <p className="text-slate-500 text-xs">
                  {format(new Date(r.createdAt), "dd/MM/yyyy HH:mm", {
                    locale: ptBR,
                  })}
                </p>
                <p className="text-slate-400 mt-1 break-words">
                  <span className="line-through opacity-70">{r.oldValue || "—"}</span>
                  {" → "}
                  <span>{r.newValue || "—"}</span>
                </p>
              </div>
            ))}
          </div>
        </SheetContent>
      </Sheet>

      <AlertDialog open={!!deleteId} onOpenChange={(o) => !o && setDeleteId(null)}>
        <AlertDialogContent className="bg-slate-950 border-slate-800 text-slate-100">
          <AlertDialogHeader>
            <AlertDialogTitle>Excluir tarefa?</AlertDialogTitle>
            <AlertDialogDescription className="text-slate-400">
              Esta ação não pode ser desfeita. Anexos serão removidos do armazenamento.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter className="flex-col sm:flex-row gap-2">
            <AlertDialogCancel className="w-full sm:w-auto bg-slate-900 border-slate-700 text-slate-200">
              Cancelar
            </AlertDialogCancel>
            <AlertDialogAction
              className="w-full sm:w-auto bg-red-600 hover:bg-red-700"
              onClick={handleDelete}
            >
              Excluir
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>

      <Dialog open={recurringDialogOpen} onOpenChange={setRecurringDialogOpen}>
        <DialogContent fullscreenMobile className="bg-slate-950 border-slate-800 text-slate-100 max-w-lg">
          <DialogHeader>
            <DialogTitle>
              {editingRecurringId ? "Editar hábito diário" : "Novo hábito diário"}
            </DialogTitle>
            <DialogDescription className="text-slate-400">
              Ex.: ler 10 páginas de um livro por dia. As datas abaixo são dias em UTC (iguais ao calendário usado na geração automática).
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-4 py-2">
            <div className="space-y-2">
              <Label>Título</Label>
              <Input
                value={recTitle}
                onChange={(e) => setRecTitle(e.target.value)}
                className="bg-slate-900 border-slate-700"
                placeholder="Ler 10 páginas do livro X"
              />
            </div>
            <div className="space-y-2">
              <Label>Descrição</Label>
              <Textarea
                value={recDescription}
                onChange={(e) => setRecDescription(e.target.value)}
                className="bg-slate-900 border-slate-700 min-h-[80px]"
              />
            </div>
            <div className="space-y-2">
              <Label>Prioridade</Label>
              <Select
                value={recPriority}
                onValueChange={(v) => setRecPriority(v as TaskPriority)}
              >
                <SelectTrigger className="bg-slate-900 border-slate-700">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {PRIORITY_OPTIONS.map((p) => (
                    <SelectItem key={p} value={p}>
                      {PRIORITY_LABEL[p]}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-2">
              <Label>Responsável</Label>
              <Select
                value={recAssignee || NO_ASSIGNEE}
                onValueChange={(v) =>
                  setRecAssignee(v === NO_ASSIGNEE ? "" : v)
                }
              >
                <SelectTrigger className="bg-slate-900 border-slate-700">
                  <SelectValue placeholder="Nenhum" />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value={NO_ASSIGNEE}>Nenhum</SelectItem>
                  {(users ?? []).map((u) => (
                    <SelectItem key={u._id} value={u._id}>
                      {u.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div className="space-y-2">
                <Label>Primeiro dia (UTC)</Label>
                <Input
                  type="date"
                  className="bg-slate-900 border-slate-700"
                  value={recStartDate}
                  onChange={(e) => setRecStartDate(e.target.value)}
                />
              </div>
              <div className="space-y-2">
                <Label>Último dia (UTC), opcional</Label>
                <Input
                  type="date"
                  className="bg-slate-900 border-slate-700"
                  value={recEndDate}
                  onChange={(e) => setRecEndDate(e.target.value)}
                />
              </div>
            </div>
            <div className="flex items-center justify-between rounded-lg border border-slate-800 p-3">
              <div>
                <Label className="text-slate-200">Notificar por e-mail</Label>
                <p className="text-xs text-slate-500 mt-0.5">
                  Ao gerar cada tarefa diária, envia e-mail ao responsável.
                </p>
              </div>
              <Switch checked={recNotify} onCheckedChange={setRecNotify} />
            </div>
            {editingRecurringId && (
              <div className="flex items-center justify-between rounded-lg border border-slate-800 p-3">
                <div>
                  <Label className="text-slate-200">Hábito ativo</Label>
                  <p className="text-xs text-slate-500 mt-0.5">
                    Desative para pausar novas gerações (tarefas já criadas permanecem).
                  </p>
                </div>
                <Switch checked={recActive} onCheckedChange={setRecActive} />
              </div>
            )}
          </div>
          <DialogFooter className="flex-col sm:flex-row gap-2">
            <Button variant="ghost" className="w-full sm:w-auto" onClick={() => setRecurringDialogOpen(false)}>
              Cancelar
            </Button>
            <Button
              className="w-full sm:w-auto bg-amber-600 hover:bg-amber-700"
              onClick={saveRecurring}
              disabled={recSaving}
            >
              {recSaving ? <Loader2 className="h-4 w-4 animate-spin" /> : "Salvar"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <AlertDialog
        open={!!deleteRecurringId}
        onOpenChange={(o) => !o && setDeleteRecurringId(null)}
      >
        <AlertDialogContent className="bg-slate-950 border-slate-800 text-slate-100">
          <AlertDialogHeader>
            <AlertDialogTitle>Excluir hábito recorrente?</AlertDialogTitle>
            <AlertDialogDescription className="text-slate-400">
              A definição será removida. Tarefas já geradas na lista principal não são apagadas.
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter className="flex-col sm:flex-row gap-2">
            <AlertDialogCancel className="w-full sm:w-auto bg-slate-900 border-slate-700 text-slate-200">
              Cancelar
            </AlertDialogCancel>
            <AlertDialogAction
              className="w-full sm:w-auto bg-red-600 hover:bg-red-700"
              onClick={handleDeleteRecurring}
            >
              Excluir
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  );
}
