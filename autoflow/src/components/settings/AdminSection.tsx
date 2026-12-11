import { useMemo, useState } from "react";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { format } from "date-fns";
import { ptBR } from "date-fns/locale";
import { cn } from "@/lib/utils";
import {
  UserPlus,
  ArrowUpCircle,
  Mail,
  Copy,
  RefreshCw,
  Ban,
  Trash2,
  MoreVertical,
  Clock,
  Check,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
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
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Label } from "@/components/ui/label";

function roleLabel(role: string) {
  if (role === "instructor" || role === "broker") return "Corretor (legado)";
  return "Usuário";
}

function formatPromotableLabel(
  u: {
    name: string;
    email: string;
    role: string;
  },
  compact = false,
) {
  const role = roleLabel(u.role);
  if (compact) {
    return `${u.name} · ${role}`;
  }
  return `${u.name} · ${role} · ${u.email}`;
}

export function AdminSection() {
  const { token, user } = useAuth();
  const { toast } = useToast();

  const [inviteOpen, setInviteOpen] = useState(false);
  const [promoteOpen, setPromoteOpen] = useState(false);
  const [inviteEmail, setInviteEmail] = useState("");
  const [invitePhone, setInvitePhone] = useState("");
  const [selectedPromoteId, setSelectedPromoteId] = useState<string>("");
  const [adminToRemove, setAdminToRemove] = useState<{
    _id: string;
    name: string;
    email: string;
  } | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);

  const data = useQuery(api.ctAdmins.list, token ? { token } : "skip");
  const promotable = useQuery(
    api.ctAdmins.listPromotableUsers,
    token ? { token } : "skip",
  );

  const inviteAdmin = useMutation(api.ctAdmins.invite);
  const promoteAdmin = useMutation(api.ctAdmins.promote);
  const removeAdmin = useMutation(api.ctAdmins.remove);
  const resendInvitation = useMutation(api.ctAdmins.resendInvitation);
  const revokeInvitation = useMutation(api.ctAdmins.revokeInvitation);

  const isLoading = data === undefined;
  const admins = data?.admins ?? [];
  const pendingInvitations = data?.pendingInvitations ?? [];

  const promotableOptions = useMemo(
    () => promotable ?? [],
    [promotable],
  );

  const buildInviteLink = (inviteToken: string, email: string) => {
    const base = window.location.origin;
    return `${base}/primeiro-acesso?token=${encodeURIComponent(inviteToken)}&email=${encodeURIComponent(email)}`;
  };

  const handleCopyInviteLink = async (inviteToken: string, email: string) => {
    try {
      await navigator.clipboard.writeText(buildInviteLink(inviteToken, email));
      toast({ title: "Link copiado!" });
    } catch {
      toast({
        variant: "destructive",
        title: "Não foi possível copiar",
        description: "Copie o link manualmente.",
      });
    }
  };

  const handleInvite = async () => {
    if (!token) return;
    const email = inviteEmail.trim();
    if (!email) {
      toast({
        variant: "destructive",
        title: "E-mail obrigatório",
        description: "Informe o e-mail do novo administrador.",
      });
      return;
    }
    setIsSubmitting(true);
    try {
      await inviteAdmin({
        token,
        email,
        phone: invitePhone.trim() || undefined,
      });
      toast({
        title: "Convite enviado",
        description: `Um e-mail foi enviado para ${email}.`,
      });
      setInviteOpen(false);
      setInviteEmail("");
      setInvitePhone("");
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Erro ao enviar convite.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsSubmitting(false);
    }
  };

  const handlePromote = async () => {
    if (!token || !selectedPromoteId) return;
    setIsSubmitting(true);
    try {
      await promoteAdmin({
        token,
        userId: selectedPromoteId as Id<"users">,
      });
      toast({
        title: "Administrador promovido",
        description: "O usuário precisará entrar novamente para ver o painel admin.",
      });
      setPromoteOpen(false);
      setSelectedPromoteId("");
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Erro ao promover.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleRemoveAdmin = async () => {
    if (!token || !adminToRemove) return;
    setIsSubmitting(true);
    try {
      const result = await removeAdmin({
        token,
        userId: adminToRemove._id as Id<"users">,
      });
      const descriptions: Record<string, string> = {
        deleted: "A conta de administrador foi excluída.",
      };
      toast({
        title: "Acesso removido",
        description: descriptions[result.outcome] ?? "Operação concluída.",
      });
      setAdminToRemove(null);
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Erro ao remover acesso.";
      toast({ variant: "destructive", title: "Erro", description: message });
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleResend = async (invitationId: string) => {
    if (!token) return;
    try {
      await resendInvitation({
        token,
        invitationId: invitationId as Id<"invitations">,
      });
      toast({ title: "Convite reenviado por e-mail" });
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Erro ao reenviar.";
      toast({ variant: "destructive", title: "Erro", description: message });
    }
  };

  const handleRevoke = async (invitationId: string) => {
    if (!token) return;
    if (!window.confirm("Revogar este convite pendente?")) return;
    try {
      await revokeInvitation({
        token,
        invitationId: invitationId as Id<"invitations">,
      });
      toast({ title: "Convite revogado" });
    } catch (error: unknown) {
      const message =
        error instanceof Error ? error.message : "Erro ao revogar.";
      toast({ variant: "destructive", title: "Erro", description: message });
    }
  };

  return (
    <div className="space-y-8">
      <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-4">
        <div className="flex flex-wrap gap-2">
          <Badge
            variant="outline"
            className="bg-card border-card-border text-foreground font-medium"
          >
            {admins.length} admin{admins.length !== 1 ? "s" : ""}
          </Badge>
          {pendingInvitations.length > 0 && (
            <Badge className="bg-amber-500/15 text-amber-400 border-amber-500/30 hover:bg-amber-500/15">
              {pendingInvitations.length} convite
              {pendingInvitations.length !== 1 ? "s" : ""} pendente
              {pendingInvitations.length !== 1 ? "s" : ""}
            </Badge>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-2 shrink-0">
          <Button
            variant="outline"
            onClick={() => setPromoteOpen(true)}
            disabled={promotableOptions.length === 0}
            className="h-10 border-card-border"
          >
            <ArrowUpCircle className="w-4 h-4 mr-2" />
            Promover existente
          </Button>
          <Button
            onClick={() => setInviteOpen(true)}
            className="h-10 btn-primary-glow bg-primary hover:bg-primary/90"
          >
            <UserPlus className="w-4 h-4 mr-2" />
            Convidar admin
          </Button>
        </div>
      </div>

      <section className="space-y-4">
        <h2 className="text-lg font-semibold text-foreground">
          Administradores ativos
        </h2>
        {isLoading ? (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {Array.from({ length: 2 }).map((_, i) => (
              <Skeleton key={i} className="h-28 rounded-2xl" />
            ))}
          </div>
        ) : admins.length === 0 ? (
          <div className="rounded-2xl border border-dashed border-card-border bg-card/40 p-8 text-center text-muted-foreground text-sm">
            Nenhum administrador encontrado.
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {admins.map((admin) => {
              const isSelf = user?._id === admin._id;
              return (
                <div
                  key={admin._id}
                  className="rounded-2xl border border-card-border bg-card/80 p-4 flex items-start justify-between gap-3"
                >
                  <div className="min-w-0 space-y-1">
                    <div className="flex items-center gap-2 flex-wrap">
                      <p className="font-semibold text-foreground truncate">
                        {admin.name}
                      </p>
                      {isSelf && (
                        <Badge
                          variant="outline"
                          className="text-[10px] uppercase bg-primary/10 border-primary/25 text-primary"
                        >
                          Você
                        </Badge>
                      )}
                    </div>
                    <p className="text-sm text-muted-foreground flex items-center gap-1.5 truncate">
                      <Mail className="w-3.5 h-3.5 shrink-0" />
                      {admin.email}
                    </p>
                    <p className="text-xs text-muted-foreground">
                      Desde{" "}
                      {format(admin.createdAt, "dd MMM yyyy", { locale: ptBR })}
                    </p>
                  </div>
                  {!isSelf && (
                    <DropdownMenu>
                      <DropdownMenuTrigger asChild>
                        <Button
                          variant="ghost"
                          size="icon"
                          className="shrink-0 h-9 w-9"
                        >
                          <MoreVertical className="w-4 h-4" />
                        </Button>
                      </DropdownMenuTrigger>
                      <DropdownMenuContent align="end">
                        <DropdownMenuItem
                          className="text-destructive focus:text-destructive"
                          onClick={() =>
                            setAdminToRemove({
                              _id: admin._id,
                              name: admin.name,
                              email: admin.email,
                            })
                          }
                        >
                          <Trash2 className="w-4 h-4 mr-2" />
                          Remover acesso admin
                        </DropdownMenuItem>
                      </DropdownMenuContent>
                    </DropdownMenu>
                  )}
                </div>
              );
            })}
          </div>
        )}
      </section>

      <section className="space-y-4">
        <h2 className="text-lg font-semibold text-foreground">
          Convites pendentes
        </h2>
        {isLoading ? (
          <Skeleton className="h-24 rounded-2xl" />
        ) : pendingInvitations.length === 0 ? (
          <div className="rounded-2xl border border-dashed border-card-border bg-card/40 p-8 text-center text-muted-foreground text-sm">
            Nenhum convite pendente. Use &quot;Convidar admin&quot; para adicionar
            alguém por e-mail.
          </div>
        ) : (
          <div className="space-y-3">
            {pendingInvitations.map((inv) => {
              const expired = inv.expiresAt < Date.now();
              return (
                <div
                  key={inv._id}
                  className={cn(
                    "rounded-2xl border border-card-border bg-card/80 p-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3",
                    expired && "opacity-70",
                  )}
                >
                  <div className="min-w-0 space-y-1">
                    <p className="font-medium text-foreground truncate">
                      {inv.email}
                    </p>
                    <p className="text-xs text-muted-foreground flex items-center gap-1.5">
                      <Clock className="w-3.5 h-3.5" />
                      {expired ? "Expirado em " : "Expira em "}
                      {format(inv.expiresAt, "dd/MM/yyyy HH:mm", {
                        locale: ptBR,
                      })}
                    </p>
                  </div>
                  <div className="flex flex-wrap gap-2 shrink-0">
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() =>
                        handleCopyInviteLink(inv.inviteToken, inv.email)
                      }
                    >
                      <Copy className="w-4 h-4 mr-1" />
                      Copiar link
                    </Button>
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() => handleResend(inv._id)}
                    >
                      <RefreshCw className="w-4 h-4 mr-1" />
                      Reenviar
                    </Button>
                    <Button
                      variant="ghost"
                      size="sm"
                      className="text-destructive hover:text-destructive"
                      onClick={() => handleRevoke(inv._id)}
                    >
                      <Ban className="w-4 h-4 mr-1" />
                      Revogar
                    </Button>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </section>

      <Dialog open={inviteOpen} onOpenChange={setInviteOpen}>
        <DialogContent fullscreenMobile className="bg-card border-card-border max-w-md overflow-hidden">
          <DialogHeader>
            <DialogTitle>Convidar administrador</DialogTitle>
            <DialogDescription>
              A pessoa receberá um e-mail com link para criar a senha e acessar
              o painel admin desta academia.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-4">
            <div className="space-y-2">
              <Label htmlFor="invite-email">E-mail</Label>
              <Input
                id="invite-email"
                type="email"
                placeholder="nome@email.com"
                value={inviteEmail}
                onChange={(e) => setInviteEmail(e.target.value)}
                className="bg-card border-card-border"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="invite-phone">Telefone (opcional)</Label>
              <Input
                id="invite-phone"
                placeholder="(00) 00000-0000"
                value={invitePhone}
                onChange={(e) => setInvitePhone(e.target.value)}
                className="bg-card border-card-border"
              />
            </div>
          </div>
          <DialogFooter className="flex flex-col gap-2 sm:flex-col">
            <Button
              onClick={handleInvite}
              disabled={isSubmitting}
              className="w-full btn-primary-glow"
            >
              {isSubmitting ? "Enviando..." : "Enviar convite"}
            </Button>
            <Button
              variant="outline"
              onClick={() => setInviteOpen(false)}
              disabled={isSubmitting}
              className="w-full"
            >
              Cancelar
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={promoteOpen} onOpenChange={setPromoteOpen}>
        <DialogContent fullscreenMobile className="bg-card border-card-border max-w-md overflow-hidden">
          <DialogHeader>
            <DialogTitle>Promover a administrador</DialogTitle>
            <DialogDescription>
              Escolha um instrutor ou aluno que já tenha conta nesta academia.
            </DialogDescription>
          </DialogHeader>
          <div className="min-w-0 w-full space-y-2">
            <Label>Usuário</Label>
            <Select
              value={selectedPromoteId}
              onValueChange={setSelectedPromoteId}
            >
              <SelectTrigger className="w-full min-w-0 max-w-full overflow-hidden bg-card border-card-border [&>span]:min-w-0 [&>span]:truncate">
                <SelectValue placeholder="Selecione um usuário" />
              </SelectTrigger>
              <SelectContent
                position="popper"
                className="max-w-[min(var(--radix-select-trigger-width),calc(100vw-2rem))]"
              >
                {promotableOptions.map((u) => (
                  <SelectItem
                    key={u._id}
                    value={u._id}
                    className="truncate"
                    title={formatPromotableLabel(u)}
                  >
                    {formatPromotableLabel(u, true)}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>
          <DialogFooter className="flex flex-col gap-2 sm:flex-col">
            <Button
              onClick={handlePromote}
              disabled={isSubmitting || !selectedPromoteId}
              className="w-full btn-primary-glow"
            >
              <Check className="w-4 h-4 mr-2" />
              {isSubmitting ? "Promovendo..." : "Promover"}
            </Button>
            <Button
              variant="outline"
              onClick={() => setPromoteOpen(false)}
              disabled={isSubmitting}
              className="w-full"
            >
              Cancelar
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <AlertDialog
        open={!!adminToRemove}
        onOpenChange={(open) => !open && setAdminToRemove(null)}
      >
        <AlertDialogContent className="bg-card border-card-border">
          <AlertDialogHeader>
            <AlertDialogTitle>Remover acesso de administrador?</AlertDialogTitle>
            <AlertDialogDescription>
              {adminToRemove && (
                <>
                  O usuário <strong>{adminToRemove.name}</strong> (
                  {adminToRemove.email}) perderá acesso ao painel admin. Se for
                  instrutor ou aluno, voltará ao papel anterior; caso contrário, a
                  conta será excluída.
                </>
              )}
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel disabled={isSubmitting}>Cancelar</AlertDialogCancel>
            <AlertDialogAction
              onClick={handleRemoveAdmin}
              disabled={isSubmitting}
              className="bg-destructive text-destructive-foreground hover:bg-destructive/90"
            >
              {isSubmitting ? "Removendo..." : "Remover acesso"}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  );
}
