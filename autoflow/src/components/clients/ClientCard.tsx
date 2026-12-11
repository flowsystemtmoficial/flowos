import { Link } from "wouter";
import type { Id } from "@convex/_generated/dataModel";
import { Badge } from "@/components/ui/badge";
import { Users, AlertTriangle } from "lucide-react";
import { CLIENT_TYPE_LABELS } from "@/lib/clientTypes";

type ClientCardProps = {
  client: {
    _id: Id<"clients">;
    name: string;
    email?: string;
    phone?: string;
    cpf?: string;
    type: "buyer" | "seller" | "tenant" | "landlord";
  };
  hasOverdue?: boolean;
};

export function ClientCard({ client, hasOverdue }: ClientCardProps) {
  const contact = client.phone || client.email || "Sem contato";

  return (
    <Link href={`/clientes/${client._id}`}>
      <article className="rounded-xl border border-white/5 bg-card shadow-[var(--shadow-card)] hover:border-primary/40 transition-colors cursor-pointer overflow-hidden">
        <div className="p-4">
          <div className="flex items-start justify-between gap-3">
            <div className="flex items-center gap-3 min-w-0">
              <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-primary/10 text-primary">
                <Users className="h-5 w-5" />
              </div>
              <div className="min-w-0">
                <h3 className="font-medium truncate">{client.name}</h3>
                <p className="text-sm text-muted-foreground truncate">{contact}</p>
              </div>
            </div>
            <Badge
              variant="secondary"
              className={
                hasOverdue
                  ? "bg-destructive/15 text-destructive border-destructive/30"
                  : "bg-white/5 text-foreground border-white/5"
              }
            >
              {hasOverdue ? "Em atraso" : CLIENT_TYPE_LABELS[client.type]}
            </Badge>
          </div>

          <div className="mt-4 grid grid-cols-3 gap-2 text-sm">
            <div>
              <p className="text-muted-foreground text-xs">Tipo</p>
              <p className="truncate">{CLIENT_TYPE_LABELS[client.type]}</p>
            </div>
            <div>
              <p className="text-muted-foreground text-xs">Telefone</p>
              <p className="truncate">{client.phone || "—"}</p>
            </div>
            <div>
              <p className="text-muted-foreground text-xs">E-mail</p>
              <p className="truncate">{client.email || "—"}</p>
            </div>
          </div>

          {hasOverdue && (
            <div className="mt-3 flex items-center gap-1.5 text-xs text-destructive">
              <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
              <span>Parcelas vencidas pendentes</span>
            </div>
          )}
        </div>
      </article>
    </Link>
  );
}

export function ClientCardSkeleton() {
  return (
    <div className="h-32 rounded-xl border border-white/5 bg-card/50 animate-pulse" />
  );
}
