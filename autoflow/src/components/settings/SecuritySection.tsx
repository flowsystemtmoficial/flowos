import { useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { useToast } from "@/hooks/use-toast";
import { Lock, Loader2, KeyRound } from "lucide-react";
import { useAuth } from "@/hooks/use-auth";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { cn } from "@/lib/utils";

export function SecuritySection() {
  const { token } = useAuth();
  const { toast } = useToast();

  const updatePassword = useMutation(api.auth.updatePassword);

  const [currentPassword, setCurrentPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [isUpdatingPassword, setIsUpdatingPassword] = useState(false);

  const handleUpdatePassword = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!token) return;

    if (!currentPassword || !newPassword || !confirmPassword) {
      toast({
        variant: "destructive",
        title: "Campos obrigatórios",
        description: "Por favor, preencha todos os campos de senha.",
      });
      return;
    }

    if (newPassword !== confirmPassword) {
      toast({
        variant: "destructive",
        title: "Senhas não conferem",
        description: "A nova senha e a confirmação devem ser iguais.",
      });
      return;
    }

    if (newPassword.length < 6) {
      toast({
        variant: "destructive",
        title: "Senha muito curta",
        description: "A nova senha deve ter pelo menos 6 caracteres.",
      });
      return;
    }

    setIsUpdatingPassword(true);
    try {
      await updatePassword({
        token,
        currentPassword,
        newPassword,
      });
      toast({
        title: "Senha atualizada!",
        description: "Sua senha foi alterada com sucesso.",
      });
      setCurrentPassword("");
      setNewPassword("");
      setConfirmPassword("");
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao atualizar senha",
        description:
          error instanceof Error ? error.message : "Tente novamente.",
      });
    } finally {
      setIsUpdatingPassword(false);
    }
  };

  const inputClass =
    "h-10 bg-card border-card-border text-foreground placeholder:text-muted-foreground focus-visible:ring-primary/30";

  const profileCardClass =
    "bg-card border-card-border rounded-2xl shadow-card card-accent-top overflow-hidden";

  return (
    <Card className={profileCardClass}>
      <CardHeader>
        <CardTitle className="text-foreground flex items-center gap-2 text-lg">
          <div className="p-1.5 rounded-lg bg-primary/10 border border-primary/20">
            <KeyRound className="w-4 h-4 text-primary" />
          </div>
          Senha de acesso
        </CardTitle>
        <CardDescription className="text-muted-foreground">
          Recomendamos o uso de uma senha forte com letras, números e
          símbolos.
        </CardDescription>
      </CardHeader>
      <CardContent>
        <form onSubmit={handleUpdatePassword} className="space-y-4">
          <div className="grid gap-2">
            <Label htmlFor="currentPassword" className="text-muted-foreground">
              Senha atual
            </Label>
            <div className="relative">
              <Lock className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#6A7180]" />
              <Input
                id="currentPassword"
                type="password"
                value={currentPassword}
                onChange={(e) => setCurrentPassword(e.target.value)}
                className={cn(inputClass, "pl-10")}
                placeholder="••••••••"
                autoComplete="current-password"
              />
            </div>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div className="grid gap-2">
              <Label htmlFor="newPassword" className="text-muted-foreground">
                Nova senha
              </Label>
              <div className="relative">
                <Lock className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#6A7180]" />
                <Input
                  id="newPassword"
                  type="password"
                  value={newPassword}
                  onChange={(e) => setNewPassword(e.target.value)}
                  className={cn(inputClass, "pl-10")}
                  placeholder="••••••••"
                  autoComplete="new-password"
                />
              </div>
            </div>

            <div className="grid gap-2">
              <Label
                htmlFor="confirmPassword"
                className="text-muted-foreground"
              >
                Confirmar nova senha
              </Label>
              <div className="relative">
                <Lock className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#6A7180]" />
                <Input
                  id="confirmPassword"
                  type="password"
                  value={confirmPassword}
                  onChange={(e) => setConfirmPassword(e.target.value)}
                  className={cn(inputClass, "pl-10")}
                  placeholder="••••••••"
                  autoComplete="new-password"
                />
              </div>
            </div>
          </div>

          <div className="pt-2">
            <Button
              type="submit"
              disabled={isUpdatingPassword}
              variant="outline"
              className="h-10 border-card-border bg-card/60 hover:bg-muted/30 font-semibold gap-2 min-w-[140px]"
            >
              {isUpdatingPassword ? (
                <Loader2 className="w-4 h-4 animate-spin" />
              ) : (
                <KeyRound className="w-4 h-4" />
              )}
              Alterar senha
            </Button>
          </div>
        </form>
      </CardContent>
    </Card>
  );
}
