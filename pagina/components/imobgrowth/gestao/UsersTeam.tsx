"use client";

// Time de uma imobiliária: gestor no topo e corretores ligados a ele.
import { MANAGER, USAGE, roleLabel, seenLabel, usageOf, type User } from "@/lib/imob-gestao/users";
import { cn } from "@/lib/utils";
import { Btn, Card, Pill } from "../app/ui";
import { Avatar } from "./parts";
import { UsageBar } from "./UsersPulse";

export function PersonRow({ user: u, now, logoUrl, onOpen }: { user: User; now: number; logoUrl?: string | null; onOpen: () => void }) {
  const usage = USAGE[usageOf(u, now)];
  return (
    <button
      type="button"
      onClick={onOpen}
      className={cn(
        "flex w-full min-w-0 cursor-pointer items-center gap-3 rounded-xl border border-border bg-background p-3 text-left hover:border-primary/60 hover:bg-muted",
        !u.active && "opacity-60",
      )}
    >
      <span className="shrink-0 rounded-full p-0.5" style={u.isAdmin ? undefined : { boxShadow: `0 0 0 2px ${usage.color}` }}>
        <Avatar name={u.name} url={u.photoUrl || logoUrl} />
      </span>
      <span className="min-w-0 flex-1">
        <span className="flex items-center gap-2">
          <span className="truncate text-sm font-bold">{u.name}</span>
          <Pill color={u.role === MANAGER ? "#F59E0B" : "#0EA5E9"}>{roleLabel(u)}</Pill>
        </span>
        <span className="block truncate text-xs text-muted-foreground">{u.email}</span>
        {!u.isAdmin && (
          <span className="block truncate text-xs font-medium" style={{ color: usage.color }}>
            {usageOf(u, now) === "nunca" ? usage.one : `${usage.one} · ${seenLabel(u, now)}`}
          </span>
        )}
      </span>
    </button>
  );
}

type Props = {
  name: string;
  logoUrl?: string | null;
  demo: boolean;
  /** Todos do cliente, para os números do cabeçalho. */
  team: User[];
  /** Quem passou na busca e no filtro. */
  shown: User[];
  now: number;
  onOpen: (u: User) => void;
  onScreens: () => void;
  onOnboarding: () => void;
  onLink: () => void;
};

export function TeamCard({ name, logoUrl, demo, team, shown, now, onOpen, onScreens, onOnboarding, onLink }: Props) {
  const byName = (a: User, b: User) => a.name.localeCompare(b.name, "pt-BR");
  const managers = shown.filter((u) => u.role === MANAGER).sort(byName);
  const others = shown.filter((u) => u.role !== MANAGER).sort(byName);
  const using = team.filter((u) => usageOf(u, now) === "ativo").length;
  const row = (u: User) => <PersonRow key={u.email} user={u} now={now} logoUrl={logoUrl} onOpen={() => onOpen(u)} />;

  return (
    <Card className="space-y-3">
      <div className="flex flex-wrap items-center gap-3">
        <Avatar name={name} url={logoUrl} />
        <div className="min-w-0 flex-1">
          <div className="flex flex-wrap items-center gap-2">
            <h3 className="truncate font-bold">{name}</h3>
            {demo && <Pill color="#A78BFA">DEMO</Pill>}
            {team.length > 0 && !team.some((u) => u.role === MANAGER && u.active) && <Pill color="#F59E0B">SEM GESTOR</Pill>}
          </div>
          <p className="text-xs text-muted-foreground">
            {team.length ? `${using} de ${team.length} usaram nesta semana` : "Nenhum usuário"}
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          <Btn onClick={onLink}>Vincular usuário</Btn>
          <Btn variant="ghost" onClick={onOnboarding}>Onboarding</Btn>
          <Btn variant="ghost" onClick={onScreens}>Telas do cliente</Btn>
        </div>
      </div>

      {team.length === 0 ? (
        <p className="rounded-xl border border-dashed border-border p-4 text-center text-sm text-muted-foreground">
          Sem login: vincule uma conta existente ou peça o cadastro ao TRI.
        </p>
      ) : (
        <>
          <UsageBar users={team} now={now} />
          {managers.map(row)}
          {others.length > 0 && (
            <div className={cn("grid gap-2 lg:grid-cols-2", managers.length > 0 && "ml-4 border-l-2 border-border pl-3 md:ml-5")}>
              {others.map(row)}
            </div>
          )}
        </>
      )}
    </Card>
  );
}
