"use client";

import { useQuery } from "@tanstack/react-query";
import { ArrowLeft, Building2, CheckCircle2, Circle, Copy, ExternalLink, MessageCircle, Smartphone } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { mutate, query, uploadImage } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { plays, type Play } from "@/lib/gestao/plays";
import { P } from "@/lib/gestao/product";
import {
  APP_URL, CATALOG_BASE, PAYMENT, PAYMENT_COLOR, fee, health, isActive, isDemo, isoDate, isPilot, lastSeenLabel, money, onboarding, paymentOf,
  signals, siteUrl, useAdminTenant, whatsappUrl, type AdminTenant,
} from "@/lib/gestao/tenants";
import { cn } from "@/lib/utils";
import { Btn, Card, Field, Page, Pill, QueryState, Select, copy, inputClass } from "@/components/imobgrowth/app/ui";
import { Funnel, HealthAvatar } from "./ClientVisuals";
import { Chips, Progress } from "./parts";

type Plan = { id: string; name: string; audience?: string; monthlyPrice?: number; setupPrice?: number; popular?: boolean; items?: Record<string, unknown> };
type Catalog = { plans: Plan[]; rows: { id: string; label: string }[] };
type Form = Record<string, string>;

const TABS = { visao: "Visão geral", plano: "Plano e cobrança", marca: "Marca do app", dados: "Dados e domínio" };
const CUSTOM = "__custom";
const PILOT = "__pilot";

const toForm = (t: AdminTenant): Form => ({
  name: t.name ?? "", whatsapp: t.whatsapp ?? "", creci: t.creci ?? "", creciState: t.creciState ?? "", city: t.city ?? "",
  customDomain: t.customDomain ?? "", appDomain: t.appDomain ?? "", primaryColor: t.primaryColor ?? "", about: t.about ?? "",
  appName: t.appName ?? "", logoUrl: t.logoUrl ?? "", loginVideoUrl: t.loginVideoUrl ?? "", secondaryColor: t.secondaryColor ?? "",
  themeMode: t.themeMode === "light" ? "light" : "dark",
  planId: t.planId ?? (t.planName ? CUSTOM : ""), planName: t.planName ?? "",
  monthlyFee: String(Number(t.monthlyFee ?? 0) || ""), setupFee: String(Number(t.setupFee ?? 0) || ""),
  billingDay: t.billingDay ? String(t.billingDay) : "", startedAt: isoDate(t.startedAt),
  trialEndsAt: isoDate(t.trialEndsAt), paymentStatus: paymentOf(t), billingNotes: t.billingNotes ?? "",
});

/** "1.234,56" → "1234.56"; vazio vira "0". */
const amount = (v: string) => (v.includes(",") ? v.replace(/\./g, "").replace(",", ".") : v).trim() || "0";

function payload(f: Form, plans: Plan[] | undefined) {
  const { planId, planName, monthlyFee, setupFee, billingDay, startedAt, trialEndsAt, ...rest } = f;
  // Sem catálogo carregado não dá para saber se o plano saiu dele: mantém o id.
  const stale = !!planId && planId !== CUSTOM && plans !== undefined && !plans.some((p) => p.id === planId);
  const plan = !planId ? { planId: null, planName: null } : planId === CUSTOM || stale ? { planId: null, planName } : { planId };
  return {
    ...rest, ...plan,
    monthlyFee: amount(monthlyFee), setupFee: amount(setupFee),
    billingDay: billingDay ? Number.parseInt(billingDay, 10) || null : null,
    startedAt: startedAt || null, trialEndsAt: trialEndsAt || null,
  };
}

export function ClientDetailScreen({ id }: { id: string }) {
  const q = useAdminTenant(id);
  return (
    <>
      <QueryState q={q} />
      {q.data && <Detail t={q.data} />}
    </>
  );
}

const secondary = "inline-flex items-center gap-2 rounded-lg border border-border px-3.5 py-2 text-sm font-semibold hover:bg-muted";

function Detail({ t }: { t: AdminTenant }) {
  const [tab, setTab] = useState("visao");
  const [form, setForm] = useState<Form>(() => toForm(t));
  const [base, setBase] = useState<Form>(() => toForm(t));
  const { busy, run } = useAction();
  // Plano e preços publicados em Precificação.
  const catalog = useQuery({
    queryKey: ["adminGetPlanCatalog"],
    queryFn: async () => (await query<{ published?: Catalog | null }>(`${P.ns}:adminGetPlanCatalog`)).published ?? null,
  });
  const set = (patch: Form) => setForm((f) => ({ ...f, ...patch }));
  const dirty = JSON.stringify(form) !== JSON.stringify(base);
  const h = health(t);
  const active = isActive(t);
  const plans = catalog.data ? catalog.data.plans : catalog.data === null ? [] : undefined;
  const whatsapp = whatsappUrl(t.whatsapp);

  const save = () =>
    void run(async () => {
      await mutate("imob:adminUpdateTenant", { id: t.id, ...payload(form, plans) });
      setBase(form);
    }, "Cliente atualizado.");

  const toggle = () => {
    if (active && !window.confirm(`Suspender ${t.name}? O site e o app ficam bloqueados.`)) return;
    void run(() => mutate("imob:adminUpdateTenant", { id: t.id, status: active ? "suspended" : "active" }),
      active ? `${t.name} suspenso (site e app bloqueados).` : `${t.name} reativado.`);
  };

  return (
    <Page>
      <Link href="/gestao/clientes" className="inline-flex items-center gap-1 text-sm text-muted-foreground hover:text-foreground">
        <ArrowLeft className="size-4" /> Clientes
      </Link>

      <Card className="space-y-4 bg-linear-to-br from-primary/15 via-card to-card">
        <div className="flex flex-wrap items-start gap-3">
          <HealthAvatar t={t} />
          <div className="min-w-0 flex-1">
            <h1 className="truncate text-2xl font-bold tracking-tight">{t.appName || t.name}</h1>
            <div className="truncate text-sm text-muted-foreground">
              {t.city ? `${t.city} · ` : ""}{siteUrl(t).replace("https://", "")} · {t.loginEmail || "sem login"}
            </div>
            <div className="mt-2 flex flex-wrap gap-1.5">
              <Pill color={h.color}>{h.label}</Pill>
              {isDemo(t) && <Pill color="#F59E0B">DEMO</Pill>}
              <Pill color={active ? "#10B981" : "#EF4444"}>{active ? "ATIVO" : "SUSPENSO"}</Pill>
              <Pill color={PAYMENT_COLOR[paymentOf(t)]}>{PAYMENT[paymentOf(t)] ?? paymentOf(t)}</Pill>
            </div>
          </div>
          <div className="text-right">
            <div className="text-2xl font-bold">{money(fee(t))}<span className="text-sm font-normal text-muted-foreground">/mês</span></div>
            <div className="text-xs text-muted-foreground">
              {isPilot(t) ? "Piloto" : t.planName || "Sem plano"}{t.billingDay ? ` · vence dia ${t.billingDay}` : ""}
            </div>
          </div>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <Link href={`/gestao/clientes/${t.id}/imoveis`} className="inline-flex items-center gap-2 rounded-lg bg-primary px-3.5 py-2 text-sm font-semibold text-primary-foreground hover:opacity-90">
            <Building2 className="size-4" /> Gerenciar imóveis ({t.propertyCount ?? 0})
          </Link>
          {whatsapp && <a href={whatsapp} target="_blank" rel="noreferrer" className={secondary}><MessageCircle className="size-4" /> WhatsApp</a>}
          <a href={siteUrl(t)} target="_blank" rel="noreferrer" className={secondary}><ExternalLink className="size-4" /> Abrir site</a>
          <a href={APP_URL} target="_blank" rel="noreferrer" className={secondary}><Smartphone className="size-4" /> Abrir app</a>
          <button type="button" className={cn(secondary, "cursor-pointer")} onClick={() => void copy(siteUrl(t), (m) => toast.success(m))}>
            <Copy className="size-4" /> Copiar link
          </button>
          <Btn variant={active ? "danger" : "ghost"} className="ml-auto" loading={busy} onClick={toggle}>{active ? "Suspender" : "Reativar"}</Btn>
        </div>
      </Card>

      <Chips options={TABS} value={tab} onChange={setTab} />
      {tab === "visao" && <Overview t={t} goTo={setTab} />}
      {tab === "plano" && <Billing t={t} form={form} set={set} catalog={catalog.data} loading={catalog.isLoading} />}
      {tab === "marca" && <Brand form={form} set={set} />}
      {tab === "dados" && <Data form={form} set={set} />}
      {dirty && (
        <div className="sticky bottom-3 flex items-center gap-3 rounded-2xl border border-primary bg-card p-3">
          <span className="flex-1 text-sm text-muted-foreground">Alterações não salvas</span>
          <Btn variant="ghost" onClick={() => setForm(base)}>Descartar</Btn>
          <Btn loading={busy} onClick={save}>Salvar</Btn>
        </div>
      )}
    </Page>
  );
}

/** Botão que leva à solução de cada jogada. */
function PlayAction({ t, play, goTo }: { t: AdminTenant; play: Play; goTo: (tab: string) => void }) {
  if (play.key === "cobrar" || play.key === "teste" || play.key === "reativar") {
    return play.whatsapp ? <a href={play.whatsapp} target="_blank" rel="noreferrer" className={secondary}>WhatsApp</a> : null;
  }
  if (play.key === "preco") return <Btn variant="ghost" onClick={() => goTo("plano")}>Definir plano</Btn>;
  if (play.key === "conversao") return <a href={siteUrl(t)} target="_blank" rel="noreferrer" className={secondary}>Abrir site</a>;
  if (play.key === "publicar" || play.key === "atualizar") {
    return <Link href={`/gestao/clientes/${t.id}/imoveis`} className={secondary}>Ver imóveis</Link>;
  }
  // Onboarding: se só falta a logo, vai direto para a marca.
  return <Btn variant="ghost" onClick={() => goTo(play.detail === "Falta: logo" ? "marca" : "dados")}>Completar</Btn>;
}

function Checklist({ items }: { items: [string, boolean][] }) {
  return (
    <ul className="space-y-1.5">
      {items.map(([label, ok]) => (
        <li key={label} className={cn("flex items-center gap-2 text-sm", !ok && "text-muted-foreground")}>
          {ok ? <CheckCircle2 className="size-4 shrink-0 text-emerald-500" /> : <Circle className="size-4 shrink-0" />}
          {label}
        </li>
      ))}
    </ul>
  );
}

/** O que o piloto fez sozinho no app nos últimos 30 dias. */
function PilotUsage({ t }: { t: AdminTenant }) {
  // API antiga não manda os campos: melhor não mostrar nada que mostrar zero.
  if (t.pilotContacts === undefined) return null;
  const properties = t.pilotNewProperties ?? 0;
  const contacts = t.pilotContacts;
  const answered = t.pilotAnswered ?? 0;
  const minutes = t.pilotResponseMinutes;
  const time = minutes == null ? "—" : minutes < 60 ? `${Math.round(minutes)} min` : `${(minutes / 60).toFixed(1).replace(".", ",")} h`;
  return (
    <Card className="space-y-3 lg:col-span-2">
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <h2 className="font-bold">Piloto: uso nos últimos 30 dias</h2>
        <p className="text-xs text-muted-foreground">{lastSeenLabel(t)}</p>
      </div>
      <Checklist items={[
        [`Imóveis cadastrados: ${properties}`, properties > 0],
        [`Contatos do site respondidos: ${answered} de ${contacts}`, answered > 0],
        [`Tempo mediano até a primeira resposta: ${time}`, minutes != null],
      ]} />
    </Card>
  );
}

function Overview({ t, goTo }: { t: AdminTenant; goTo: (tab: string) => void }) {
  const links: [string, string][] = [["Site-catálogo", siteUrl(t)]];
  if (t.customDomain) links.push(["Link alternativo", `${CATALOG_BASE}/${t.slug}`]);
  links.push(["App do corretor", APP_URL]);
  const steps = onboarding(t);
  const done = steps.filter(([, ok]) => ok).length;
  const list = plays(t);
  return (
    <div className="grid gap-3 lg:grid-cols-2">
      <Card className="overflow-hidden p-0 lg:col-span-2">
        <h2 className="px-4 pt-4 font-bold">Jogadas deste cliente</h2>
        {list.length === 0 ? (
          <p className="px-4 py-4 text-sm text-muted-foreground">{isDemo(t) ? "Conta de demonstração." : "Tudo em dia."}</p>
        ) : (
          <ol className="mt-3 divide-y divide-border border-t border-border">
            {list.map((play, i) => (
              <li key={play.key} className="flex items-center gap-3 px-4 py-2.5">
                <span className="flex size-7 shrink-0 items-center justify-center rounded-full text-xs font-bold"
                  style={{ color: play.color, backgroundColor: `${play.color}22` }}>
                  {i + 1}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-semibold">{play.title}</span>
                  <span className="block text-xs text-muted-foreground">{play.detail}</span>
                </span>
                <PlayAction t={t} play={play} goTo={goTo} />
              </li>
            ))}
          </ol>
        )}
      </Card>

      {isPilot(t) && <PilotUsage t={t} />}

      <Card className="space-y-3 lg:col-span-2">
        <div className="flex flex-wrap items-baseline justify-between gap-2">
          <h2 className="font-bold">Funil</h2>
          <p className="text-xs text-muted-foreground">{t.leadsTotal ?? 0} leads no total · {lastSeenLabel(t)}</p>
        </div>
        <Funnel t={t} />
      </Card>

      <Card className="space-y-3">
        <h2 className="font-bold">Onboarding {done}/{steps.length}</h2>
        <Progress done={done} total={steps.length} />
        <Checklist items={steps} />
      </Card>
      <Card className="space-y-3">
        <h2 className="font-bold">Sinais de saúde</h2>
        <Checklist items={signals(t)} />
      </Card>

      <Card className="space-y-3 lg:col-span-2">
        <h2 className="font-bold">Acessos</h2>
        {links.map(([label, url]) => (
          <div key={label} className="flex items-center gap-2">
            <div className="min-w-0 flex-1">
              <div className="text-xs text-muted-foreground">{label}</div>
              <a href={url} target="_blank" rel="noreferrer" className="block truncate text-sm text-primary">{url}</a>
            </div>
            <Btn variant="ghost" aria-label={`Copiar ${label}`} title="Copiar" onClick={() => void copy(url, (m) => toast.success(m))}><Copy className="size-4" /></Btn>
            <a href={url} target="_blank" rel="noreferrer" aria-label={`Abrir ${label}`} title="Abrir" className={secondary}><ExternalLink className="size-4" /></a>
          </div>
        ))}
        <p className="text-sm text-muted-foreground">Login: {t.loginEmail || "— nenhum usuário vinculado"}</p>
      </Card>
    </div>
  );
}

type TabProps = { form: Form; set: (patch: Form) => void };

function Input({ label, k, form, set, className, ...props }: TabProps & { label: string; k: string } & Omit<React.InputHTMLAttributes<HTMLInputElement>, "form">) {
  return (
    <Field label={label} className={className}>
      <input className={inputClass} value={form[k]} onChange={(e) => set({ [k]: e.target.value })} {...props} />
    </Field>
  );
}

function Billing({ t, form, set, catalog, loading }: TabProps & { t: AdminTenant; catalog?: Catalog | null; loading: boolean }) {
  const plans = catalog?.plans ?? [];
  const selected = plans.find((p) => p.id === form.planId);
  const stale = !!catalog && !!form.planId && form.planId !== CUSTOM && !selected;
  // Piloto = plano em destaque como cortesia, sem mensalidade: libera os recursos sem cobrar.
  const featured = plans.find((p) => p.popular) ?? plans[0];
  const pilot = !!selected && form.paymentStatus === "cortesia" && !Number(amount(form.monthlyFee));
  const pilotOption: Plan[] = featured ? [{ id: PILOT, name: "Piloto", audience: "Não paga nada · tudo do plano" }] : [];
  const options = [...plans, ...pilotOption, { id: CUSTOM, name: "Personalizado", audience: "Nome e valor negociados" } as Plan, { id: "", name: "Sem plano" } as Plan];

  // Preenche os valores se estavam vazios ou iguais à tabela do plano anterior.
  const pick = (p: Plan) => {
    if (p.id === PILOT) {
      set({ planId: featured.id, planName: featured.name, monthlyFee: "", setupFee: "", paymentStatus: "cortesia", trialEndsAt: "" });
      return;
    }
    const next: Form = { planId: p.id, planName: p.id && p.id !== CUSTOM ? p.name : p.id ? form.planName : "" };
    if (p.id && p.id !== CUSTOM) {
      const follows = (v: string, price?: number) => !Number(amount(v)) || (price !== undefined && Number(amount(v)) === price);
      if (follows(form.monthlyFee, selected?.monthlyPrice)) next.monthlyFee = String(p.monthlyPrice ?? "");
      if (follows(form.setupFee, selected?.setupPrice)) next.setupFee = String(p.setupPrice ?? "");
    }
    if (pilot) next.paymentStatus = "em_dia";
    set(next);
  };

  return (
    <Card className="space-y-4">
      <div className="flex items-center justify-between gap-2">
        <h2 className="font-bold">Plano</h2>
        <Link href="/gestao/precificacao" className="text-sm text-primary">Editar planos</Link>
      </div>
      {!loading && !plans.length && <p className="text-sm text-muted-foreground">Nenhum plano publicado. Publique em Precificação › Planos do site.</p>}
      {stale && <p className="text-sm text-amber-500">O plano &quot;{form.planName}&quot; saiu do catálogo publicado; ao salvar ele vira personalizado.</p>}
      <div className="grid gap-2 sm:grid-cols-3">
        {options.map((p) => {
          const on = pilot ? p.id === PILOT : form.planId === p.id;
          return (
            <button key={p.id || "none"} type="button" onClick={() => pick(p)} aria-pressed={on}
              className={cn("cursor-pointer rounded-xl border p-3 text-left", on ? "border-primary bg-primary/10" : "border-border hover:bg-muted")}>
              <div className="text-sm font-bold">{p.name}{p.popular ? " ★" : ""}</div>
              <div className="text-xs text-muted-foreground">{p.monthlyPrice !== undefined ? `${money(p.monthlyPrice)}/mês` : p.audience}</div>
            </button>
          );
        })}
      </div>
      {form.planId === CUSTOM && <Input label="Nome do plano" k="planName" form={form} set={set} />}
      {selected && !pilot && Number(amount(form.monthlyFee)) !== (selected.monthlyPrice ?? 0) && (
        <p className="flex flex-wrap items-center gap-2 text-sm text-amber-500">
          Mensalidade diferente da tabela ({money(selected.monthlyPrice ?? 0)}).
          <Btn variant="ghost" onClick={() => set({ monthlyFee: String(selected.monthlyPrice ?? 0) })}>Usar preço do plano</Btn>
        </p>
      )}
      {selected && (
        <div>
          <div className="text-xs font-bold uppercase text-muted-foreground">O que está incluso no {selected.name}</div>
          <ul className="mt-1 grid gap-1 text-sm sm:grid-cols-2">
            {catalog!.rows.map((r) => {
              const v = selected.items?.[r.id];
              const note = typeof v === "string" ? v.trim() : "";
              return v === true || note ? <li key={r.id}>✅ {r.label}{note ? `: ${note}` : ""}</li> : null;
            })}
          </ul>
        </div>
      )}
      <div className="grid gap-3 sm:grid-cols-2">
        <Input label="Mensalidade (R$)" k="monthlyFee" form={form} set={set} inputMode="decimal" />
        <Input label="Setup (R$)" k="setupFee" form={form} set={set} inputMode="decimal" />
        <Input label="Dia do vencimento" k="billingDay" form={form} set={set} type="number" min={1} max={31} />
        <Input label="Cliente desde" k="startedAt" form={form} set={set} type="date" />
        <Input label="Teste grátis até (vazio = sem teste)" k="trialEndsAt" form={form} set={set} type="date" />
      </div>
      <Chips options={PAYMENT} value={form.paymentStatus} onChange={(v) => set({ paymentStatus: v })} />
      <Field label="Anotações internas (o cliente não vê)">
        <textarea className={inputClass} rows={3} value={form.billingNotes} onChange={(e) => set({ billingNotes: e.target.value })} />
      </Field>
      {t.canceledAt && <p className="text-sm text-muted-foreground">Cancelado em {isoDate(t.canceledAt)}</p>}
    </Card>
  );
}

const videoPrompt = (name: string, primary: string, secondary: string, dark: boolean) =>
  `Use a imagem anexada (logo/identidade visual de "${name}") como referência principal e crie um vídeo curto de abertura para a tela de login do app de um corretor de imóveis.

- Formato: horizontal 16:9, 1920x1080, 6 a 8 segundos, loop perfeito (o último quadro se conecta ao primeiro).
- Estilo: elegante, premium, minimalista e cinematográfico, com movimento lento e suave (partículas de luz, reflexos, névoa sutil ou câmera em dolly leve).
- Cores: base ${dark ? "escura" : "clara"} em ${secondary} com detalhes e brilhos em ${primary}; mantenha as cores da imagem de referência.
- A logo/símbolo da imagem pode surgir de forma discreta, sem distorcer.
- Sem texto, sem legendas, sem pessoas, sem áudio.
- Deixe a área central/direita com pouco contraste, pois o formulário de login aparece sobre o vídeo.
- Entrega em MP4 (H.264), leve (idealmente abaixo de 8 MB).`;

const logoPrompt = (name: string, primary: string, secondary: string, dark: boolean) =>
  `Use a imagem anexada como referência e recrie a logo de "${name}" para um app de corretor de imóveis.

- Mantenha fielmente o símbolo, o nome e a identidade da imagem de referência, apenas limpando, nivelando e melhorando a qualidade.
- Fundo transparente (PNG), sem sombras no fundo, sem mockup.
- Formato quadrado ou levemente horizontal, 1024x1024 px, com margem interna de cerca de 8%.
- Cores principais: ${primary} e ${secondary}; funcione bem em fundo ${dark ? "escuro" : "claro"}.
- Traço nítido e vetorial, boa legibilidade mesmo em tamanho pequeno (ícone de 32 px).
- Sem texto extra além do nome da marca.`;

function Brand({ form, set }: TabProps) {
  const primary = form.primaryColor || "#0EA5E9";
  const secondary = form.secondaryColor || "#0B0C10";
  const args = [form.appName || form.name, primary, secondary, form.themeMode !== "light"] as const;
  return (
    <Card className="space-y-4">
      <Input label="Nome do app" k="appName" form={form} set={set} />
      <Media label="Logo (URL)" k="logoUrl" accept="image/*" prompt={logoPrompt(...args)} promptLabel="Copiar prompt da logo" form={form} set={set} />
      <Media label="Vídeo da tela de login (URL)" k="loginVideoUrl" accept="video/*" prompt={videoPrompt(...args)} promptLabel="Copiar prompt do vídeo" form={form} set={set} />
      <div className="grid gap-3 sm:grid-cols-3">
        {([["Cor primária", "primaryColor", primary], ["Cor secundária", "secondaryColor", secondary]] as const).map(([label, k, color]) => (
          <Field key={k} label={label}>
            <div className="flex gap-2">
              <input type="color" aria-label={label} value={/^#[0-9a-f]{6}$/i.test(color) ? color : "#000000"} onChange={(e) => set({ [k]: e.target.value.toUpperCase() })} className="h-9 w-10 shrink-0 cursor-pointer rounded" />
              <input className={inputClass} value={form[k]} placeholder={color} onChange={(e) => set({ [k]: e.target.value })} />
            </div>
          </Field>
        ))}
        <Field label="Tema">
          <Select options={{ dark: "Escuro", light: "Claro" }} value={form.themeMode} onChange={(e) => set({ themeMode: e.target.value })} />
        </Field>
      </div>
      <p className="text-xs text-muted-foreground">Salve para aplicar. O dashboard puxa esta configuração ao rodar o app deste cliente.</p>
    </Card>
  );
}

function Media({ label, k, accept, prompt, promptLabel, form, set }: TabProps & { label: string; k: string; accept: string; prompt: string; promptLabel: string }) {
  const { busy, run } = useAction();
  const url = form[k];
  return (
    <div className="space-y-2">
      <Input label={label} k={k} form={form} set={set} />
      <div className="flex flex-wrap items-center gap-2">
        <label className="cursor-pointer rounded-lg border border-border px-3.5 py-2 text-sm font-semibold hover:bg-muted">
          {busy ? "Enviando…" : "Enviar arquivo"}
          <input type="file" accept={accept} className="sr-only" disabled={busy}
            onChange={(e) => {
              const file = e.target.files?.[0];
              e.target.value = "";
              if (file) void run(async () => set({ [k]: await uploadImage(file) }));
            }} />
        </label>
        <Btn variant="ghost" onClick={() => void copy(prompt, (m) => toast.success(m))}>{promptLabel}</Btn>
      </div>
      {url && (accept === "video/*"
        ? <video src={url} muted loop autoPlay playsInline className="max-h-40 rounded-lg" />
        // eslint-disable-next-line @next/next/no-img-element
        : <img src={url} alt="Logo" className="max-h-24 rounded-lg" />)}
    </div>
  );
}

function Data({ form, set }: TabProps) {
  const domain = form.customDomain.trim().toLowerCase().replace(/^https?:\/\//, "").replace(/^www\./, "").split("/")[0];
  const d = domain || "seudominio.com.br";
  const chip = (text: string) => (
    <button type="button" onClick={() => void copy(text, (m) => toast.success(m))} className="cursor-pointer rounded bg-muted px-2 py-0.5 font-mono text-xs">{text}</button>
  );
  return (
    <div className="space-y-3">
      <Card className="grid gap-3 sm:grid-cols-2">
        <Input label="Nome" k="name" form={form} set={set} />
        <Input label="WhatsApp (botão do site)" k="whatsapp" form={form} set={set} />
        <Input label="CRECI" k="creci" form={form} set={set} />
        <Input label="UF" k="creciState" form={form} set={set} maxLength={2} />
        <Input label="Cidade" k="city" form={form} set={set} />
        <Field label="Sobre (aparece no site)" className="sm:col-span-2">
          <textarea className={inputClass} rows={4} value={form.about} onChange={(e) => set({ about: e.target.value })} />
        </Field>
        <Input label="Domínio" k="customDomain" form={form} set={set} placeholder="assisalmeida.com.br" />
        <Input label="Domínio do app" k="appDomain" form={form} set={set} placeholder="app.assisalmeida.com.br" />
      </Card>
      <Card className="space-y-4 text-sm">
        <h2 className="font-bold">Como ligar o domínio</h2>
        <p><b>1. Salve o domínio aqui.</b> Digite o domínio do cliente acima (sem https://) e toque em Salvar, no rodapé.</p>
        <div>
          <b>2. Adicione na Vercel.</b> Na Vercel, abra o projeto que tem o endereço sites-three-beta.vercel.app (não o que tem sites.fgaos.com.br) → Settings → Domains → Add. Adicione os dois:
          <div className="mt-1 flex gap-2">{chip(d)}{chip(`www.${d}`)}</div>
        </div>
        <div>
          <b>3. Aponte o DNS.</b> No Registro.br (ou onde o domínio foi comprado), crie estes 2 registros. Se a Vercel mostrar um valor de CNAME diferente para o www (ex.: xxxx.vercel-dns-017.com), use o valor que ela mostrar. O DNS não aceita CNAME e outro registro no mesmo nome: apague o antigo antes.
          <div className="mt-1 space-y-1">
            <div className="flex gap-2"><span>A</span><span>@</span>{chip("216.198.79.1")}</div>
            <div className="flex gap-2"><span>CNAME</span><span>www</span>{chip("cname.vercel-dns.com")}</div>
          </div>
        </div>
        <p><b>4. Aguarde e teste.</b> A propagação e o certificado SSL levam de alguns minutos a algumas horas. Se aparecer 404 da Vercel, falta o passo 2 ou o DNS ainda não propagou. Se aparecer a tela &quot;FGA OS · Plataformas&quot;, o domínio foi adicionado no projeto errado.</p>
        {domain && <Btn variant="ghost" onClick={() => window.open(`https://${domain}`, "_blank", "noopener")}>Abrir https://{domain}</Btn>}
      </Card>
    </div>
  );
}
