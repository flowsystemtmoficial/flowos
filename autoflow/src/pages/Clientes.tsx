import { useMemo, useState } from "react";
import { usePaginatedQuery, useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { Users, Plus, Search } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { useToast } from "@/hooks/use-toast";
import { useTodayIso } from "@/hooks/use-today-iso";
import { ClientCard, ClientCardSkeleton } from "@/components/clients/ClientCard";

export default function Clientes() {
  const { token } = useAuth();
  const { toast } = useToast();
  const today = useTodayIso();
  const [search, setSearch] = useState("");
  const [modalOpen, setModalOpen] = useState(false);
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [phone, setPhone] = useState("");
  const [type, setType] = useState<"buyer" | "seller" | "tenant" | "landlord">("buyer");
  const createClient = useMutation(api.clients.create);
  const [saving, setSaving] = useState(false);

  const listArgs = useMemo(() => {
    if (!token) return "skip" as const;
    return {
      token,
      search: search || undefined,
    };
  }, [token, search]);

  const { results, status, loadMore } = usePaginatedQuery(
    api.clients.list,
    listArgs,
    { initialNumItems: 20 },
  );

  const overdueFlags = useQuery(
    api.clients.listOverdueFlags,
    token ? { token, today } : "skip",
  );

  const resetForm = () => {
    setName("");
    setEmail("");
    setPhone("");
    setType("buyer");
  };

  const handleCreate = async (e?: React.FormEvent) => {
    e?.preventDefault();
    if (!token) {
      toast({
        title: "Sessão expirada",
        description: "Faça login novamente.",
        variant: "destructive",
      });
      return;
    }
    if (!name.trim()) {
      toast({
        title: "Informe o nome do cliente",
        variant: "destructive",
      });
      return;
    }
    setSaving(true);
    try {
      await createClient({
        token,
        name: name.trim(),
        email: email || undefined,
        phone: phone || undefined,
        type,
        pipelineStage: "new",
      });
      toast({ title: "Cliente cadastrado" });
      setModalOpen(false);
      resetForm();
    } catch (e) {
      toast({
        title: "Erro",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="p-4 md:p-8 max-w-5xl mx-auto space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <div className="flex items-center gap-2 text-primary mb-1">
            <Users className="w-5 h-5" />
            <span className="text-sm font-medium">Clientes</span>
          </div>
          <h1 className="font-display text-2xl font-semibold">Clientes</h1>
          <p className="text-muted-foreground text-sm mt-1">
            Compradores e controle de pagamentos
          </p>
        </div>
        <Button onClick={() => setModalOpen(true)}>
          <Plus className="w-4 h-4 mr-2" />
          Novo cliente
        </Button>
      </div>

      <div className="relative max-w-md">
        <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
        <Input
          className="pl-9"
          placeholder="Buscar por nome, e-mail ou telefone..."
          value={search}
          onChange={(e) => setSearch(e.target.value)}
        />
      </div>

      {status === "LoadingFirstPage" ? (
        <div className="grid gap-4 sm:grid-cols-2">
          {Array.from({ length: 4 }).map((_, i) => (
            <ClientCardSkeleton key={i} />
          ))}
        </div>
      ) : results.length === 0 ? (
        <div className="text-center py-16 text-muted-foreground border border-dashed border-white/10 rounded-xl">
          Nenhum cliente cadastrado.
        </div>
      ) : (
        <>
          <div className="grid gap-4 sm:grid-cols-2">
            {results.map((client) => (
              <ClientCard
                key={client._id}
                client={client}
                hasOverdue={overdueFlags?.[client._id]}
              />
            ))}
          </div>
          {status === "CanLoadMore" && (
            <div className="flex justify-center pt-4">
              <Button variant="outline" onClick={() => loadMore(20)}>
                Carregar mais
              </Button>
            </div>
          )}
        </>
      )}

      <Dialog
        open={modalOpen}
        onOpenChange={(open) => {
          setModalOpen(open);
          if (!open) resetForm();
        }}
      >
        <DialogContent
          fullscreenMobile
          className="flex flex-col gap-0 overflow-hidden p-0 sm:max-w-lg"
        >
          <DialogHeader className="px-6 pt-6">
            <DialogTitle>Novo cliente</DialogTitle>
          </DialogHeader>
          <form onSubmit={handleCreate} className="flex min-h-0 flex-1 flex-col">
            <div className="min-h-0 flex-1 overflow-y-auto px-6 py-4">
              <div className="grid gap-3">
                <div>
                  <Label htmlFor="client-name">Nome</Label>
                  <Input
                    id="client-name"
                    value={name}
                    onChange={(e) => setName(e.target.value)}
                    autoFocus
                  />
                </div>
                <div>
                  <Label htmlFor="client-email">E-mail</Label>
                  <Input
                    id="client-email"
                    type="email"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                  />
                </div>
                <div>
                  <Label htmlFor="client-phone">Telefone</Label>
                  <Input
                    id="client-phone"
                    type="tel"
                    value={phone}
                    onChange={(e) => setPhone(e.target.value)}
                  />
                </div>
                <div>
                  <Label>Tipo</Label>
                  <Select value={type} onValueChange={(v) => setType(v as typeof type)}>
                    <SelectTrigger>
                      <SelectValue />
                    </SelectTrigger>
                    <SelectContent>
                      <SelectItem value="buyer">Comprador</SelectItem>
                      <SelectItem value="seller">Vendedor</SelectItem>
                      <SelectItem value="tenant">Locatário</SelectItem>
                      <SelectItem value="landlord">Proprietário</SelectItem>
                    </SelectContent>
                  </Select>
                </div>
              </div>
            </div>
            <DialogFooter className="sticky bottom-0 border-t border-white/5 bg-background px-6 py-4 pb-[calc(1rem+var(--safe-bottom))] sm:pb-4">
              <Button
                type="submit"
                className="w-full sm:w-auto"
                disabled={!name.trim() || saving}
              >
                {saving ? "Salvando..." : "Salvar"}
              </Button>
            </DialogFooter>
          </form>
        </DialogContent>
      </Dialog>
    </div>
  );
}
