"use client";

import Link from "next/link";
import { useState } from "react";
import { getSession, logout } from "@/lib/imob-app/api";
import { useAction, useTenant } from "@/lib/imob-app/queries";
import type { Tenant } from "@/lib/imob-app/types";
import { BrandForm, toProfile } from "./BrandForm";
import { Btn, Card, Page } from "./ui";

export default function ProfileScreen() {
  const tenant = useTenant().data!;
  return <ProfileForm tenant={tenant} />;
}

function ProfileForm({ tenant }: { tenant: Tenant }) {
  const { busy, save } = useAction();
  const [f, setF] = useState(() => toProfile(tenant));
  return (
    <Page title="Meu perfil" subtitle={getSession()?.email}>
      <Card className="max-w-2xl space-y-4">
        <BrandForm value={f} onChange={setF} disabled={!tenant.isManager} />
        {tenant.isManager && <Btn loading={busy} onClick={() => void save("updateMyTenant", f, "Perfil salvo")}>Salvar perfil</Btn>}
      </Card>
      <div className="flex gap-2">
        <Link href="/painel/senha"><Btn variant="ghost">Trocar senha</Btn></Link>
        <Btn variant="danger" onClick={() => void logout()}>Sair</Btn>
      </div>
    </Page>
  );
}
