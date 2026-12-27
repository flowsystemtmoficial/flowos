"use client";

// Imóveis de um cliente: as telas do app do corretor, com o admin agindo em nome dele.
import Link from "next/link";
import { Acting, useTenant } from "@/lib/imob-app/queries";
import { useAdminTenant } from "@/lib/gestao/tenants";
import PropertiesScreen from "@/components/imobgrowth/app/PropertiesScreen";
import { PropertyEditorFor } from "@/components/imobgrowth/app/PropertyEditor";
import { Btn, QueryState } from "@/components/imobgrowth/app/ui";

export function ClientProperties({ clientId, propertyId }: { clientId: string; propertyId?: string }) {
  const q = useAdminTenant(clientId);
  if (!q.data) return <QueryState q={q} />;
  return (
    <Acting.Provider value={{ slug: q.data.slug, base: `/gestao/clientes/${clientId}/imoveis` }}>
      <div className="flex items-center justify-between gap-2">
        <p className="text-sm font-semibold">Imóveis de {q.data.appName || q.data.name}</p>
        <Link href={`/gestao/clientes/${clientId}`}><Btn variant="ghost">Voltar ao cliente</Btn></Link>
      </div>
      <Body propertyId={propertyId} />
    </Acting.Provider>
  );
}

/** `propertyId`: indefinido = lista; "novo" = cadastro. As telas exigem o cliente já carregado. */
function Body({ propertyId }: { propertyId?: string }) {
  const tenant = useTenant();
  if (!tenant.data) return <QueryState q={tenant} />;
  if (!propertyId) return <PropertiesScreen />;
  return <PropertyEditorFor id={propertyId === "novo" ? undefined : propertyId} />;
}
