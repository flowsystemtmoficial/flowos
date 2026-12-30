"use client";

// Central de adoção: quem usa o sistema, o que cobrar hoje e o time de cada cliente.
import { useQuery } from "@tanstack/react-query";
import { Search } from "lucide-react";
import { useState } from "react";
import { DEMO_SLUG, isActive, isCanceled, isDemo, useTenants, whatsappUrl, type AdminTenant } from "@/lib/gestao/tenants";
import { MANAGER, listUsers, nextActions, roleLabel, usageOf, type Usage, type User } from "@/lib/gestao/users";
import { cn } from "@/lib/utils";
import { Empty, Page, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { OnboardingModal } from "./OnboardingModal";
import { RestaurantOnboarding } from "./restaurants/RestaurantOnboarding";
import { AcademyOnboarding } from "./academies/AcademyOnboarding";
import { P, type ProductId } from "@/lib/gestao/product";
import { ScreenAccessModal, type ScreenTarget } from "./ScreenAccessModal";
import { EditModal, UserSheet } from "./UserSheet";
import { NextActions, UsersPulse } from "./UsersPulse";
import { PersonRow, TeamCard } from "./UsersTeam";

const ONBOARDING: Record<ProductId, typeof OnboardingModal> = {
  imobgrowth: OnboardingModal,
  chefgrowth: RestaurantOnboarding,
  fightgrowth: AcademyOnboarding,
};
const Onboarding = ONBOARDING[P.id];

/** Sem login vem primeiro, depois sem gestor, depois quem usa menos. */
function urgency(team: User[], now: number): [number, number] {
  if (!team.length) return [0, 0];
  const managed = team.some((u) => u.role === MANAGER && u.active);
  return [managed ? 2 : 1, team.filter((u) => usageOf(u, now) === "ativo").length / team.length];
}

export function UsersScreen() {
  const q = useQuery({ queryKey: ["users"], queryFn: listUsers, refetchInterval: 15_000 });
  const tq = useTenants();
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState<Usage | null>(null);
  const [selected, setSelected] = useState<string | null>(null);
  const [editing, setEditing] = useState<User | null>(null);
  const [screens, setScreens] = useState<ScreenTarget | null>(null);
  const [onboarding, setOnboarding] = useState<string | null>(null);

  const users = q.data ?? [];
  const tenants = tq.data ?? [];
  // Hora da última resposta: a tela se atualiza junto com os dados.
  const now = q.dataUpdatedAt;
  const tenantOf = (slug: string) => tenants.find((t) => t.slug.toLowerCase() === slug);
  // Admin da plataforma não é equipe de cliente: fica fora dos times, do pulso e das ações.
  const people = users.filter((u) => !u.isAdmin);
  const teamOf = (slug: string) => people.filter((u) => u.slug === slug);

  const linked = people.filter((u) => tenantOf(u.slug));
  const unlinked = people.filter((u) => !tenantOf(u.slug));
  const real = linked.filter((u) => u.slug !== DEMO_SLUG);
  const demoNumbers = real.length === 0;

  const term = search.trim().toLowerCase();
  const matches = (u: User) =>
    (!filter || usageOf(u, now) === filter) &&
    (!term || [u.name, u.email, tenantOf(u.slug)?.name ?? "", roleLabel(u)].some((v) => v.toLowerCase().includes(term)));
  const filtering = !!filter || !!term;

  const teams = tenants
    .map((t) => {
      const slug = t.slug.toLowerCase();
      const team = teamOf(slug);
      return { t, slug, team, shown: team.filter(matches) };
    })
    .filter(({ t, team, shown }) => {
      // Com filtro de status, a demo só aparece se os números do pulso forem dela.
      if (isDemo(t)) return team.length > 0 && (!filtering || shown.length > 0) && (!filter || demoNumbers);
      // Cliente inativo sem ninguém não é pendência.
      if (!team.length) return !filter && isActive(t) && !isCanceled(t) && (!term || t.name.toLowerCase().includes(term));
      return !filtering || shown.length > 0;
    })
    .sort((a, b) => {
      if (isDemo(a.t) !== isDemo(b.t)) return isDemo(a.t) ? 1 : -1;
      const [ag, ar] = urgency(a.team, now);
      const [bg, br] = urgency(b.team, now);
      return ag - bg || ar - br || a.t.name.localeCompare(b.t.name, "pt-BR");
    });
  const others = unlinked.filter(matches);
  const admins = users.filter((u) => u.isAdmin && matches(u));

  const user = users.find((u) => u.email === selected);
  const tenant: AdminTenant | undefined = user && tenantOf(user.slug);
  const phone = whatsappUrl(tenant?.whatsapp);
  const ready = !!q.data && !!tq.data;

  return (
    <Page>
      <div className="flex flex-wrap items-center gap-3">
        <div className="mr-auto">
          <h1 className="text-2xl font-bold tracking-tight">Usuários</h1>
          <p className="text-sm text-muted-foreground">
            Quem usa o sistema em cada {P.users.org}
            {ready && ` · atualizado às ${new Date(now).toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" })}`}
          </p>
        </div>
        <div className="relative w-full sm:w-80">
          <Search aria-hidden className="absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground" />
          <input className={cn(inputClass, "pl-9")} aria-label="Buscar usuário" placeholder="Nome, e-mail, cliente ou cargo"
            value={search} onChange={(e) => setSearch(e.target.value)} />
        </div>
      </div>

      <QueryState q={q.data ? tq : q} />

      {ready && (
        <>
          <UsersPulse users={demoNumbers ? linked : real} demo={demoNumbers && linked.length > 0} now={now} filter={filter} onFilter={setFilter} />
          {!filtering && (
            <NextActions actions={nextActions(tenants, people, now)} onOpen={(a) => (a.email ? setSelected(a.email) : setOnboarding(a.slug))} />
          )}

          {teams.length === 0 && others.length === 0 && admins.length === 0 && <Empty>Nenhum usuário encontrado</Empty>}
          {teams.map(({ t, slug, team, shown }) => (
            <TeamCard
              key={slug}
              name={t.name}
              logoUrl={t.logoUrl}
              demo={isDemo(t)}
              team={team}
              shown={shown}
              now={now}
              onOpen={(u) => setSelected(u.email)}
            />
          ))}

          {others.length > 0 && (
            <details className="rounded-2xl border border-border bg-card p-4" open={filtering || undefined}>
              <summary className="cursor-pointer text-sm font-semibold">Contas sem vínculo ({others.length})</summary>
              <div className="mt-3 grid gap-2 lg:grid-cols-2">
                {others.map((u) => <PersonRow key={u.email} user={u} now={now} onOpen={() => setSelected(u.email)} />)}
              </div>
            </details>
          )}

          {admins.length > 0 && (
            <details className="rounded-2xl border border-border bg-card p-4" open={!!term || undefined}>
              <summary className="cursor-pointer text-sm font-semibold text-muted-foreground">Administradores da plataforma ({admins.length})</summary>
              <div className="mt-3 grid gap-2 lg:grid-cols-2">
                {admins.map((u) => <PersonRow key={u.email} user={u} now={now} onOpen={() => setSelected(u.email)} />)}
              </div>
            </details>
          )}
        </>
      )}

      {user && (
        <UserSheet
          key={user.email}
          user={user}
          now={now}
          tenants={tenants}
          tenant={tenant}
          logoUrl={tenant?.logoUrl}
          whatsapp={phone}
          lastManager={!!tenant && user.role === MANAGER && teamOf(user.slug).filter((u) => u.role === MANAGER).length === 1}
          onClose={() => setSelected(null)}
          onEdit={() => {
            setSelected(null);
            setEditing(user);
          }}
          onScreens={() => {
            setSelected(null);
            setScreens({ title: `Telas de ${user.name}`, orgSlug: user.slug, userEmail: user.email, planId: tenant?.planId });
          }}
        />
      )}
      {editing && <EditModal user={editing} onClose={() => setEditing(null)} />}
      {screens && <ScreenAccessModal target={screens} onClose={() => setScreens(null)} />}
      {onboarding && <Onboarding slug={onboarding} onClose={() => setOnboarding(null)} />}
    </Page>
  );
}
