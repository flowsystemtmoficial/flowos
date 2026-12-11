import { useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useRoute, Link, useLocation } from "wouter";
import { ArrowLeft, Trash2, Link2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useToast } from "@/hooks/use-toast";
import { Badge } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { CLIENT_TYPE_LABELS } from "@/lib/clientTypes";
import { displayCurrency } from "@/lib/hideValues";
import { useHideValues } from "@/hooks/use-hide-values";
import { useTodayIso } from "@/hooks/use-today-iso";
import { InstallmentTable } from "@/components/vehicle-sales/InstallmentTable";
import { SaleSummaryCard } from "@/components/vehicle-sales/SaleSummaryCard";
import { SaleEditDialog } from "@/components/vehicle-sales/SaleEditDialog";
import { RelinkVehicleDialog } from "@/components/vehicle-sales/RelinkVehicleDialog";
import { ClientVehicleSaleFormDialog } from "@/components/vehicle-sales/ClientVehicleSaleFormDialog";
import { VEHICLE_SALE_STATUS_LABELS } from "@/lib/vehicleSales";

export default function ClienteDetalhe() {
  const [, params] = useRoute("/clientes/:id");
  const clientId = params?.id as Id<"clients"> | undefined;
  const { token } = useAuth();
  const { toast } = useToast();
  const [, setLocation] = useLocation();
  const { hideValues } = useHideValues();
  const today = useTodayIso();
  const removeClient = useMutation(api.clients.remove);
  const [relinkSaleId, setRelinkSaleId] = useState<Id<"vehicleSales"> | null>(null);
  const [saleFormOpen, setSaleFormOpen] = useState(false);
  const [editingSaleId, setEditingSaleId] = useState<Id<"vehicleSales"> | null>(null);

  const client = useQuery(
    api.clients.getById,
    token && clientId ? { token, clientId, today } : "skip",
  );

  const sales = useQuery(
    api.vehicleSales.getByClient,
    token && clientId ? { token, clientId, today } : "skip",
  );

  const installments = useQuery(
    api.vehicleInstallments.listByClient,
    token && clientId ? { token, clientId, today } : "skip",
  );

  const handleDelete = async () => {
    if (!token || !clientId) return;
    const contractCount = sales?.length ?? 0;
    const confirmMessage =
      contractCount > 0
        ? `Excluir este cliente e ${contractCount} contrato(s) vinculado(s), incluindo parcelas e cobranças? Esta ação não pode ser desfeita.`
        : "Excluir este cliente? Esta ação não pode ser desfeita.";
    if (!confirm(confirmMessage)) return;
    try {
      await removeClient({ token, clientId });
      toast({ title: "Cliente excluído" });
      setLocation("/clientes");
    } catch (e) {
      toast({
        title: "Erro",
        description: e instanceof Error ? e.message : "Tente novamente",
        variant: "destructive",
      });
    }
  };

  if (client === undefined) {
    return (
      <div className="p-8 w-full min-w-0 max-w-5xl mx-auto space-y-4">
        <Skeleton className="h-8 w-48" />
        <Skeleton className="h-32 w-full" />
      </div>
    );
  }

  if (!client) {
    return <div className="p-8 text-muted-foreground">Cliente não encontrado</div>;
  }

  const editingSale = editingSaleId
    ? sales?.find((s) => s._id === editingSaleId)
    : undefined;
  const editingSaleInstallments =
    editingSaleId && installments
      ? installments.filter((i) => i.saleId === editingSaleId)
      : [];

  return (
    <div className="p-4 md:p-8 w-full min-w-0 max-w-5xl mx-auto space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Link href="/clientes">
          <Button variant="ghost" size="sm">
            <ArrowLeft className="w-4 h-4 mr-2" />
            Voltar
          </Button>
        </Link>
        <Button
          variant="outline"
          size="sm"
          onClick={handleDelete}
          className="relative z-10 text-destructive hover:text-destructive"
        >
          <Trash2 className="w-4 h-4 sm:mr-2" />
          <span className="hidden sm:inline">Excluir</span>
        </Button>
      </div>

      <div className="space-y-2">
        <h1 className="font-display text-2xl font-medium text-foreground">{client.name}</h1>
        <Badge>{CLIENT_TYPE_LABELS[client.type]}</Badge>
      </div>

      <div className="space-y-2 text-sm">
        {client.email && <p>E-mail: {client.email}</p>}
        {client.phone && <p>Telefone: {client.phone}</p>}
        {client.cpf && <p>CPF: {client.cpf}</p>}
        {client.notes && <p className="text-muted-foreground">{client.notes}</p>}
      </div>

      <section className="rounded-xl border border-card-border p-4">
        <h2 className="font-medium mb-3">Resumo financeiro</h2>
        <dl className="grid grid-cols-2 sm:grid-cols-4 gap-3 text-sm">
          <div>
            <dt className="text-muted-foreground">Total contratado</dt>
            <dd className="font-medium">
              {displayCurrency(client.financeSummary.totalExpected, hideValues)}
            </dd>
          </div>
          <div>
            <dt className="text-muted-foreground">Pago</dt>
            <dd className="font-medium text-emerald-600 dark:text-emerald-400">
              {displayCurrency(client.financeSummary.totalPaid, hideValues)}
            </dd>
          </div>
          <div>
            <dt className="text-muted-foreground">Saldo</dt>
            <dd className="font-medium">
              {displayCurrency(client.financeSummary.balance, hideValues)}
            </dd>
          </div>
          <div>
            <dt className="text-muted-foreground">Em atraso</dt>
            <dd className="font-medium text-destructive">
              {client.financeSummary.overdueCount}
            </dd>
          </div>
        </dl>
      </section>

      <section className="rounded-xl border border-card-border p-4 space-y-4">
        <h2 className="font-medium">Veículos e contratos</h2>
        {sales === undefined ? (
          <Skeleton className="h-24 w-full" />
        ) : sales.length === 0 ? (
          <div className="flex flex-col items-start gap-3">
            <p className="text-sm text-muted-foreground">Nenhum contrato registrado.</p>
            <Button size="sm" onClick={() => setSaleFormOpen(true)}>
              <Link2 className="w-4 h-4 mr-2" />
              Vincular veículo
            </Button>
          </div>
        ) : (
          <div className="space-y-4">
            {sales.map((sale) => (
              <div key={sale._id} className="space-y-2">
                <div className="flex items-center justify-between gap-2">
                  {sale.vehicleMissing ? (
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="text-sm font-medium text-muted-foreground">
                        {sale.vehicleName}
                      </span>
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => setRelinkSaleId(sale._id)}
                      >
                        <Link2 className="w-4 h-4 mr-2" />
                        Vincular veículo
                      </Button>
                    </div>
                  ) : (
                    <Link
                      href={`/veiculo/${sale.vehicleId}`}
                      className="text-sm font-medium text-primary hover:underline"
                    >
                      {sale.vehicleName} · {sale.vehiclePlate}
                    </Link>
                  )}
                  <Badge variant="outline">{VEHICLE_SALE_STATUS_LABELS[sale.status]}</Badge>
                </div>
                <SaleSummaryCard
                  clientName={sale.clientName}
                  vehicleName={sale.vehicleName}
                  vehiclePlate={sale.vehiclePlate}
                  status={sale.status}
                  summary={sale.summary}
                  onEditTotal={() => setEditingSaleId(sale._id)}
                />
              </div>
            ))}
          </div>
        )}
      </section>

      {editingSale && (
        <SaleEditDialog
          sale={editingSale}
          installments={editingSaleInstallments}
          open={!!editingSaleId}
          onOpenChange={(open) => !open && setEditingSaleId(null)}
        />
      )}

      {relinkSaleId && (
        <RelinkVehicleDialog
          saleId={relinkSaleId}
          open={!!relinkSaleId}
          onOpenChange={(open) => !open && setRelinkSaleId(null)}
        />
      )}

      {clientId && (
        <ClientVehicleSaleFormDialog
          clientId={clientId}
          open={saleFormOpen}
          onOpenChange={setSaleFormOpen}
        />
      )}

      <section className="rounded-xl border border-card-border p-4 space-y-4">
        <h2 className="font-medium">Parcelas</h2>
        {installments === undefined ? (
          <Skeleton className="h-32 w-full" />
        ) : (
          <InstallmentTable installments={installments} clientPhone={client.phone} />
        )}
      </section>
    </div>
  );
}
