"use client";

// Cockpit de telas do app do cliente (padrão do cliente ou ajuste de um usuário). O backend decide a camada pelo cargo.
import { useQuery } from "@tanstack/react-query";
import { Search, Sparkles, TriangleAlert } from "lucide-react";
import { useEffect, useRef, useState, type RefObject } from "react";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { query, rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { normalize, type CatalogState, type Plan } from "@/lib/gestao/plans";
import { SCREEN_APP, SCREEN_GROUPS, SCREENS, type Screen } from "@/lib/gestao/screens";
import { cn } from "@/lib/utils";
import { P } from "@/lib/gestao/product";
import { Btn, Pill, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { PhonePreview, Ring, ScreenCard } from "./screen-access-parts";

export type ScreenTarget = { title: string; orgSlug: string; userEmail: string; planId?: string | null };
type Config = { hidden: string[]; other: string[]; layer: string; custom: boolean };

const plain = (v: string) => v.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");

export function ScreenAccessModal({ target, onClose }: { target: ScreenTarget; onClose: () => void }) {
  const { orgSlug, userEmail } = target;
  const dirty = useRef(false);
  const q = useQuery({
    queryKey: ["screens", orgSlug, userEmail],
    queryFn: () => rest<Config>("GET", `/api/screens/config?${new URLSearchParams({ app: SCREEN_APP, orgSlug, userEmail })}`),
    gcTime: 0,
  });
  const close = () => {
    if (!dirty.current || window.confirm("Sair sem salvar as mudanças?")) onClose();
  };
  return (
    <Dialog open onOpenChange={(v) => !v && close()}>
      <DialogContent className="flex h-[min(92vh,800px)] flex-col gap-0 overflow-hidden p-0 sm:max-w-5xl" aria-describedby={undefined}>
        {q.data ? (
          <Cockpit config={q.data} target={target} dirtyRef={dirty} onSaved={onClose} />
        ) : (
          <div className="p-6">
            <DialogTitle>{target.title}</DialogTitle>
            <QueryState q={q} />
          </div>
        )}
      </DialogContent>
    </Dialog>
  );
}

type Props = { config: Config; target: ScreenTarget; dirtyRef: RefObject<boolean>; onSaved: () => void };

function Cockpit({ config, target, dirtyRef, onSaved }: Props) {
  const [hidden, setHidden] = useState(() => new Set(config.hidden));
  const [search, setSearch] = useState("");
  const [preview, setPreview] = useState(false);
  const { busy, run } = useAction();
  const manager = config.layer === "manager";
  const forUser = !!target.userEmail;

  // Sem o catálogo (ex.: quem não é da FGA) o cockpit funciona, só sem os atalhos de plano.
  const catalog = useQuery({
    queryKey: ["adminGetPlanCatalog:state"],
    queryFn: () => query<CatalogState>(`${P.ns}:adminGetPlanCatalog`),
    retry: false,
  });
  const plans = catalog.data ? normalize(catalog.data.published ?? catalog.data.draft).plans : [];
  const contracted = plans.find((p) => p.id === target.planId);
  const profiles = plans.filter((p) => p.screens);

  const other = new Set(config.other);
  // O gestor não religa o que o suporte desligou.
  const locked = (key: string) => manager && other.has(key);
  const visible = new Set(SCREENS.map((s) => s.key).filter((k) => !hidden.has(k) && !other.has(k)));

  const initial = new Set(config.hidden);
  const turnedOn = SCREENS.filter((s) => initial.has(s.key) && !hidden.has(s.key)).length;
  const turnedOff = SCREENS.filter((s) => !initial.has(s.key) && hidden.has(s.key)).length;
  const dirty = turnedOn + turnedOff > 0;
  useEffect(() => {
    dirtyRef.current = dirty;
  }, [dirty, dirtyRef]);

  const toggle = (keys: string[], on: boolean) =>
    setHidden((old) => {
      const next = new Set(old);
      for (const k of keys) {
        if (locked(k)) continue;
        if (on) next.delete(k);
        else next.add(k);
      }
      return next;
    });

  const apply = (screens: string[]) =>
    setHidden((old) => {
      const next = new Set(old);
      for (const { key } of SCREENS) {
        if (locked(key)) continue;
        if (screens.includes(key)) next.delete(key);
        else next.add(key);
      }
      return next;
    });
  const matchesProfile = (screens: string[]) => SCREENS.every((s) => locked(s.key) || screens.includes(s.key) !== hidden.has(s.key));

  /** `inherit` apaga o ajuste e volta ao padrão. */
  const save = async (inherit = false) => {
    const ok = await run(async () => {
      await rest("PUT", "/api/screens/config", {
        app: SCREEN_APP, orgSlug: target.orgSlug, userEmail: target.userEmail, hidden: inherit ? null : [...hidden],
      });
      return true;
    }, "Telas salvas. Vale no próximo acesso do usuário.");
    if (ok) onSaved();
  };

  const badge = (s: Screen) => {
    if (other.has(s.key)) return { text: `Desligada pelo ${manager ? "suporte" : "gestor"}`, tone: "warn" as const };
    if (!contracted?.screens || contracted.screens.includes(s.key)) return undefined;
    if (!hidden.has(s.key)) return { text: "Fora do plano", tone: "upsell" as const };
    const plan = profiles.find((p) => p.screens!.includes(s.key));
    return plan ? { text: `No plano ${plan.name}`, tone: "upsell" as const } : undefined;
  };

  const term = plain(search.trim());
  const groups = SCREEN_GROUPS.map((g) => ({ ...g, shown: g.screens.filter((s) => !term || plain(`${s.label} ${s.hint}`).includes(term)) }))
    .filter((g) => g.shown.length);

  return (
    <>
      <header className="space-y-3 border-b border-border p-4 md:px-6">
        <div className="flex items-center gap-4 pr-8">
          <div className="min-w-0 flex-1 space-y-1">
            <DialogTitle className="truncate leading-tight">{target.title}</DialogTitle>
            <div className="flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
              {contracted && <Pill color="#0EA5E9">Plano {contracted.name}</Pill>}
              <span>
                {!forUser ? "Padrão de todos os usuários deste cliente." : config.custom ? "Este usuário tem um ajuste próprio." : "Este usuário segue o padrão do cliente."}
              </span>
            </div>
          </div>
          <Ring value={visible.size} total={SCREENS.length} />
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <span className="text-xs font-bold uppercase text-muted-foreground">Aplicar plano</span>
          {profiles.map((p) => (
            <PlanChip key={p.id} label={p.id === contracted?.id ? `${p.name} ★ contratado` : p.name}
              active={matchesProfile(p.screens!)} onClick={() => apply(p.screens!)} />
          ))}
          <PlanChip label="Tudo" active={matchesProfile(SCREENS.map((s) => s.key))} onClick={() => apply(SCREENS.map((s) => s.key))} />
          {catalog.data && !profiles.length && (
            <span className="text-xs text-muted-foreground">Defina as telas dos planos em Precificação.</span>
          )}
        </div>

        {contracted?.screens && (
          <PlanGap contracted={contracted} profiles={profiles} visible={visible} hidden={hidden} locked={locked} onEnable={(keys) => toggle(keys, true)} />
        )}
      </header>

      <div className="flex min-h-0 flex-1">
        <div className={cn("min-w-0 flex-1 space-y-4 overflow-y-auto p-4 md:px-6", preview && "hidden lg:block")}>
          <div className="relative">
            <Search aria-hidden className="absolute top-1/2 left-3 size-4 -translate-y-1/2 text-muted-foreground" />
            <input className={cn(inputClass, "pl-9")} aria-label="Buscar tela" placeholder="Buscar tela" value={search} onChange={(e) => setSearch(e.target.value)} />
          </div>
          {!groups.length && <p className="py-6 text-center text-sm text-muted-foreground">Nenhuma tela com esse nome.</p>}
          {groups.map((g) => {
            const keys = g.screens.map((s) => s.key);
            const allOn = keys.every((k) => locked(k) || !hidden.has(k));
            return (
              <section key={g.name} className="space-y-2">
                <div className="flex items-center gap-2">
                  <h3 className="text-xs font-bold uppercase text-muted-foreground">{g.name}</h3>
                  <Pill>{keys.filter((k) => visible.has(k)).length}/{keys.length}</Pill>
                  <button type="button" className="ml-auto cursor-pointer text-xs font-semibold text-primary hover:underline" onClick={() => toggle(keys, !allOn)}>
                    {allOn ? "Desligar tudo" : "Ligar tudo"}
                  </button>
                </div>
                <div className="grid gap-2 sm:grid-cols-2">
                  {g.shown.map((s) => (
                    <ScreenCard key={s.key} screen={s} locked={locked(s.key)} on={!locked(s.key) && !hidden.has(s.key)}
                      badge={badge(s)} onToggle={() => toggle([s.key], hidden.has(s.key))} />
                  ))}
                </div>
              </section>
            );
          })}
        </div>
        <aside className={cn("min-h-0 p-4 lg:block lg:w-80 lg:shrink-0 lg:border-l lg:border-border", preview ? "block w-full" : "hidden")}>
          <PhonePreview visible={visible} title={forUser ? "App do usuário" : `App do ${P.web.who}`} />
        </aside>
      </div>

      <footer className="flex flex-wrap items-center gap-2 border-t border-border p-4 md:px-6">
        <p className="mr-auto text-sm" aria-live="polite">
          {dirty ? (
            <>
              {turnedOn > 0 && <span className="font-bold text-emerald-500">+{turnedOn} ligada{turnedOn > 1 ? "s" : ""}</span>}
              {turnedOn > 0 && turnedOff > 0 && " · "}
              {turnedOff > 0 && <span className="font-bold text-amber-500">−{turnedOff} desligada{turnedOff > 1 ? "s" : ""}</span>}
            </>
          ) : (
            <span className="text-muted-foreground">Sem mudanças</span>
          )}
        </p>
        <Btn variant="ghost" className="lg:hidden" onClick={() => setPreview(!preview)}>{preview ? "Ver telas" : "Ver prévia"}</Btn>
        {forUser && config.custom && <Btn variant="ghost" disabled={busy} onClick={() => void save(true)}>Usar o padrão</Btn>}
        {dirty && <Btn variant="ghost" disabled={busy} onClick={() => setHidden(new Set(config.hidden))}>Desfazer</Btn>}
        <Btn loading={busy} disabled={!dirty} onClick={() => void save()}>Salvar</Btn>
      </footer>
    </>
  );
}

function PlanChip({ label, active, onClick }: { label: string; active: boolean; onClick: () => void }) {
  return (
    <button type="button" aria-pressed={active} onClick={onClick}
      className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs font-bold transition",
        active ? "border-primary bg-primary text-primary-foreground" : "border-border hover:border-primary/60 hover:bg-muted")}>
      {label}
    </button>
  );
}

type GapProps = {
  contracted: Plan;
  profiles: Plan[];
  visible: Set<string>;
  hidden: Set<string>;
  locked: (key: string) => boolean;
  onEnable: (keys: string[]) => void;
};

/** Compara a seleção com o plano contratado: o que sobra é argumento de upsell, o que falta o cliente já paga. */
function PlanGap({ contracted, profiles, visible, hidden, locked, onEnable }: GapProps) {
  const included = contracted.screens!;
  const extra = SCREENS.filter((s) => visible.has(s.key) && !included.includes(s.key));
  const missing = SCREENS.filter((s) => included.includes(s.key) && hidden.has(s.key) && !locked(s.key));
  const upsell = profiles.filter((p) => p.id !== contracted.id && extra.some((s) => p.screens!.includes(s.key))).map((p) => p.name);
  const count = (n: number) => `${n} tela${n > 1 ? "s" : ""}`;
  return (
    <>
      {extra.length > 0 && (
        <p className="flex items-start gap-2 rounded-lg border border-violet-400/30 bg-violet-400/10 px-3 py-2 text-xs">
          <Sparkles aria-hidden className="size-4 shrink-0 text-violet-400" />
          <span>
            <b>{count(extra.length)} além do plano {contracted.name}</b>
            {upsell.length > 0 && ` · disponível em ${upsell.join(", ")}: oportunidade de upgrade`}
          </span>
        </p>
      )}
      {missing.length > 0 && (
        <p className="flex flex-wrap items-center gap-2 rounded-lg border border-amber-500/30 bg-amber-500/10 px-3 py-2 text-xs">
          <TriangleAlert aria-hidden className="size-4 shrink-0 text-amber-500" />
          <span className="min-w-0 flex-1"><b>{count(missing.length)} do plano desligada{missing.length > 1 ? "s" : ""}</b> · o cliente paga e não vê</span>
          <button type="button" className="cursor-pointer font-bold text-amber-500 hover:underline" onClick={() => onEnable(missing.map((s) => s.key))}>
            Ligar
          </button>
        </p>
      )}
    </>
  );
}
