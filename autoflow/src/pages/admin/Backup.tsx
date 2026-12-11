import { useCallback, useMemo, useState } from "react";
import { useConvex, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { useToast } from "@/hooks/use-toast";
import {
  exportDatabaseBackup,
  getLastBackupExportDate,
  type BackupExportProgress,
} from "@/lib/databaseBackupExport";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Progress } from "@/components/ui/progress";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import {
  AlertTriangle,
  Copy,
  Database,
  Download,
  ExternalLink,
  HardDrive,
  Loader2,
  ShieldAlert,
  Terminal,
} from "lucide-react";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";

type ExportState = "idle" | "exporting" | "done" | "error";

export default function AdminBackup() {
  const { adminPassword } = useAdminAuth();
  const convex = useConvex();
  const { toast } = useToast();

  const [exportState, setExportState] = useState<ExportState>("idle");
  const [exportProgress, setExportProgress] = useState<BackupExportProgress | null>(
    null,
  );
  const [exportError, setExportError] = useState<string | null>(null);
  const [lastExportLabel, setLastExportLabel] = useState<string | null>(() =>
    getLastBackupExportDate(),
  );

  const overview = useQuery(
    api.backup.getOverview,
    adminPassword ? { adminPassword } : "skip",
  );

  const progressPercent = useMemo(() => {
    if (!exportProgress || exportProgress.total === 0) return 0;
    return Math.round((exportProgress.current / exportProgress.total) * 100);
  }, [exportProgress]);

  const handleCopy = useCallback(async (text: string, label: string) => {
    try {
      await navigator.clipboard.writeText(text);
      toast({ title: "Copiado", description: `${label} copiado para a área de transferência.` });
    } catch {
      toast({
        variant: "destructive",
        title: "Erro",
        description: "Não foi possível copiar o comando.",
      });
    }
  }, [toast]);

  const handleBrowserExport = async () => {
    if (!adminPassword) return;
    setExportState("exporting");
    setExportError(null);
    setExportProgress(null);

    try {
      await exportDatabaseBackup(convex, adminPassword, setExportProgress);
      const exportedAt = getLastBackupExportDate();
      setLastExportLabel(exportedAt);
      setExportState("done");
      toast({
        title: "Backup gerado",
        description: "O download do arquivo ZIP foi iniciado.",
      });
    } catch (e: unknown) {
      const msg =
        e instanceof Error
          ? e.message
          : "Falha ao exportar. Tente o backup via CLI para bases grandes.";
      setExportError(msg);
      setExportState("error");
      toast({ variant: "destructive", title: "Erro na exportação", description: msg });
    }
  };

  const formatTimestamp = (ts: number | string | null | undefined) => {
    if (!ts) return "—";
    const date = typeof ts === "number" ? new Date(ts) : new Date(ts);
    if (Number.isNaN(date.getTime())) return "—";
    return format(date, "dd/MM/yyyy HH:mm", { locale: ptBR });
  };

  return (
    <div className="space-y-6 p-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Backup do banco</h1>
        <p className="text-muted-foreground mt-1">
          Proteja os dados da plataforma com exportações completas incluindo arquivos do storage.
        </p>
      </div>

      <Alert variant="destructive">
        <ShieldAlert className="h-4 w-4" />
        <AlertTitle>Dados sensíveis</AlertTitle>
        <AlertDescription>
          Os arquivos de backup contêm hashes de senha, tokens de sessão e credenciais de integrações
          e outros dados confidenciais. Guarde os arquivos em local seguro e não compartilhe.
        </AlertDescription>
      </Alert>

      <Tabs defaultValue="overview">
        <TabsList>
          <TabsTrigger value="overview">Visão geral</TabsTrigger>
          <TabsTrigger value="export">Export rápido</TabsTrigger>
          <TabsTrigger value="cli">Backup completo</TabsTrigger>
          <TabsTrigger value="restore">Restauração</TabsTrigger>
        </TabsList>

        <TabsContent value="overview" className="space-y-4 mt-4">
          <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-4">
            <Card>
              <CardHeader className="pb-2">
                <CardDescription>Documentos</CardDescription>
                <CardTitle className="text-3xl">
                  {overview ? overview.totalDocuments.toLocaleString("pt-BR") : "—"}
                </CardTitle>
              </CardHeader>
              <CardContent>
                <p className="text-xs text-muted-foreground">
                  Em {overview?.tableCount ?? "—"} tabelas
                </p>
              </CardContent>
            </Card>
            <Card>
              <CardHeader className="pb-2">
                <CardDescription>Arquivos no storage</CardDescription>
                <CardTitle className="text-3xl">
                  {overview ? overview.storageFileCount.toLocaleString("pt-BR") : "—"}
                </CardTitle>
              </CardHeader>
              <CardContent>
                <p className="text-xs text-muted-foreground">
                  Logos, fotos, posters e anexos
                </p>
              </CardContent>
            </Card>
            <Card>
              <CardHeader className="pb-2">
                <CardDescription>Estatísticas atualizadas</CardDescription>
                <CardTitle className="text-lg">
                  {formatTimestamp(overview?.generatedAt)}
                </CardTitle>
              </CardHeader>
              <CardContent>
                <p className="text-xs text-muted-foreground">
                  Última leitura do banco
                </p>
              </CardContent>
            </Card>
            <Card>
              <CardHeader className="pb-2">
                <CardDescription>Último export no browser</CardDescription>
                <CardTitle className="text-lg">
                  {formatTimestamp(lastExportLabel)}
                </CardTitle>
              </CardHeader>
              <CardContent>
                <p className="text-xs text-muted-foreground">
                  Registrado neste navegador
                </p>
              </CardContent>
            </Card>
          </div>

          <Card>
            <CardHeader className="flex flex-row items-center justify-between">
              <div>
                <CardTitle className="flex items-center gap-2">
                  <Database className="h-5 w-5" />
                  Documentos por tabela
                </CardTitle>
                <CardDescription>
                  Contagem atual de registros em cada tabela do Convex.
                </CardDescription>
              </div>
              <Badge variant="outline">
                {overview ? `${overview.tableCount} tabelas` : "Carregando…"}
              </Badge>
            </CardHeader>
            <CardContent>
              {!overview ? (
                <div className="flex items-center gap-2 text-muted-foreground py-8 justify-center">
                  <Loader2 className="h-4 w-4 animate-spin" />
                  Calculando estatísticas…
                </div>
              ) : (
                <div className="max-h-[420px] overflow-auto rounded-md border">
                  <Table>
                    <TableHeader>
                      <TableRow>
                        <TableHead>Tabela</TableHead>
                        <TableHead className="text-right">Documentos</TableHead>
                      </TableRow>
                    </TableHeader>
                    <TableBody>
                      {overview.tables.map((row: { name: string; count: number }) => (
                        <TableRow key={row.name}>
                          <TableCell className="font-mono text-sm">{row.name}</TableCell>
                          <TableCell className="text-right">
                            {row.count.toLocaleString("pt-BR")}
                          </TableCell>
                        </TableRow>
                      ))}
                    </TableBody>
                  </Table>
                </div>
              )}
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="export" className="space-y-4 mt-4">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <Download className="h-5 w-5" />
                Export rápido pelo navegador
              </CardTitle>
              <CardDescription>
                Gera um ZIP com JSONL por tabela e arquivos do storage. Útil como rede de segurança
                sem terminal; para bases grandes prefira o backup via CLI.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <Alert>
                <AlertTriangle className="h-4 w-4" />
                <AlertTitle>Limitações</AlertTitle>
                <AlertDescription>
                  Exportações muito grandes podem demorar ou falhar por timeout do Convex ou limite
                  de memória do navegador. O formato é compatível com leitura manual; para
                  restauração oficial use o ZIP gerado pelo CLI Convex.
                </AlertDescription>
              </Alert>

              {exportState === "exporting" && exportProgress && (
                <div className="space-y-2">
                  <div className="flex justify-between text-sm">
                    <span>{exportProgress.label}</span>
                    <span>{progressPercent}%</span>
                  </div>
                  <Progress value={progressPercent} />
                </div>
              )}

              {exportError && (
                <Alert variant="destructive">
                  <AlertTriangle className="h-4 w-4" />
                  <AlertTitle>Falha na exportação</AlertTitle>
                  <AlertDescription>{exportError}</AlertDescription>
                </Alert>
              )}

              <Button
                onClick={handleBrowserExport}
                disabled={!adminPassword || exportState === "exporting"}
              >
                {exportState === "exporting" ? (
                  <>
                    <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                    Exportando…
                  </>
                ) : (
                  <>
                    <Download className="mr-2 h-4 w-4" />
                    Baixar backup (dados + arquivos)
                  </>
                )}
              </Button>
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="cli" className="space-y-4 mt-4">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center gap-2">
                <HardDrive className="h-5 w-5" />
                Backup completo (recomendado)
              </CardTitle>
              <CardDescription>
                Formato oficial Convex, restaurável com{" "}
                <code className="text-xs">npx convex import</code>.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-6">
              <div className="space-y-3">
                <h3 className="font-medium">1. Dashboard Convex</h3>
                <p className="text-sm text-muted-foreground">
                  Acesse Backups no dashboard, clique em &quot;Backup Now&quot; e marque incluir
                  file storage. Backups manuais ficam disponíveis por 7 dias. Backups automáticos
                  diários/semanais exigem plano Convex Pro.
                </p>
                <Button variant="outline" asChild>
                  <a
                    href="https://dashboard.convex.dev"
                    target="_blank"
                    rel="noopener noreferrer"
                  >
                    <ExternalLink className="mr-2 h-4 w-4" />
                    Abrir Convex Dashboard
                  </a>
                </Button>
              </div>

              <div className="space-y-3">
                <h3 className="font-medium">2. Linha de comando (dev)</h3>
                <div className="flex items-center gap-2 rounded-md border bg-muted/50 p-3 font-mono text-sm">
                  <Terminal className="h-4 w-4 shrink-0 text-muted-foreground" />
                  <span className="flex-1 break-all">pnpm backup:dev</span>
                  <Button
                    variant="ghost"
                    size="icon"
                    onClick={() => handleCopy("pnpm backup:dev", "Comando dev")}
                  >
                    <Copy className="h-4 w-4" />
                  </Button>
                </div>
              </div>

              <div className="space-y-3">
                <h3 className="font-medium">3. Linha de comando (produção)</h3>
                <div className="flex items-center gap-2 rounded-md border bg-muted/50 p-3 font-mono text-sm">
                  <Terminal className="h-4 w-4 shrink-0 text-muted-foreground" />
                  <span className="flex-1 break-all">pnpm backup:prod</span>
                  <Button
                    variant="ghost"
                    size="icon"
                    onClick={() => handleCopy("pnpm backup:prod", "Comando prod")}
                  >
                    <Copy className="h-4 w-4" />
                  </Button>
                </div>
                <p className="text-sm text-muted-foreground">
                  Equivalente a{" "}
                  <code className="text-xs">
                    npx convex export --path backups/ --include-file-storage --prod
                  </code>
                  . O ZIP é salvo na pasta <code className="text-xs">backups/</code> (ignorada pelo
                  git).
                </p>
              </div>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>O que o backup não inclui</CardTitle>
            </CardHeader>
            <CardContent>
              <ul className="list-disc pl-5 text-sm text-muted-foreground space-y-1">
                <li>Código Convex (<code>convex/*.ts</code>) — versionado no git</li>
                <li>Variáveis de ambiente — dashboard Convex / Vercel</li>
                <li>Funções agendadas pendentes (<code>_scheduled_functions</code>)</li>
                <li>Dados externos (Stripe, Resend) além do espelhado no Convex</li>
              </ul>
            </CardContent>
          </Card>
        </TabsContent>

        <TabsContent value="restore" className="space-y-4 mt-4">
          <Card>
            <CardHeader>
              <CardTitle>Restaurar a partir de um backup</CardTitle>
              <CardDescription>
                Use apenas ZIPs gerados pelo Convex CLI ou dashboard. Faça um backup adicional antes
                de restaurar — a operação pode substituir dados existentes.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="space-y-2">
                <p className="text-sm font-medium">Importar mesclando (adiciona/atualiza)</p>
                <div className="flex items-center gap-2 rounded-md border bg-muted/50 p-3 font-mono text-sm">
                  <span className="flex-1 break-all">
                    npx convex import backups/fightflow-backup.zip --prod
                  </span>
                  <Button
                    variant="ghost"
                    size="icon"
                    onClick={() =>
                      handleCopy(
                        "npx convex import backups/fightflow-backup.zip --prod",
                        "Comando import",
                      )
                    }
                  >
                    <Copy className="h-4 w-4" />
                  </Button>
                </div>
              </div>

              <Alert variant="destructive">
                <AlertTriangle className="h-4 w-4" />
                <AlertTitle>Substituir tudo (--replace)</AlertTitle>
                <AlertDescription className="space-y-2">
                  <p>
                    Apaga os dados atuais e restaura apenas o conteúdo do ZIP. Use somente em
                    emergência ou ambiente de teste.
                  </p>
                  <div className="flex items-center gap-2 rounded-md border border-destructive/30 bg-background p-3 font-mono text-xs">
                    <span className="flex-1 break-all">
                      npx convex import backups/fightflow-backup.zip --prod --replace
                    </span>
                    <Button
                      variant="ghost"
                      size="icon"
                      onClick={() =>
                        handleCopy(
                          "npx convex import backups/fightflow-backup.zip --prod --replace",
                          "Comando replace",
                        )
                      }
                    >
                      <Copy className="h-4 w-4" />
                    </Button>
                  </div>
                </AlertDescription>
              </Alert>

              <p className="text-sm text-muted-foreground">
                Após restaurar dados, verifique também o código deployado (
                <code>npx convex deploy</code>), variáveis de ambiente e correções manuais
                necessárias.
              </p>
            </CardContent>
          </Card>
        </TabsContent>
      </Tabs>
    </div>
  );
}
