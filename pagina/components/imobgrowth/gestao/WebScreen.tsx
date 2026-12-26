"use client";

// ImobGrowth Web: o painel do corretor (/painel) no navegador e como PWA. O APK fica em ImobGrowth App.
import { toast } from "sonner";
import { APP_URL, isActive, isCanceled, isDemo, useTenants } from "@/lib/imob-gestao/tenants";
import { Btn, Card, copy } from "../app/ui";
import { AppProfileCard } from "./AppProfileCard";
import { Kpi, Progress } from "./parts";
import { Checklist, ErrorList, Hero, Section, errorsLast24h, useChecklist, useOpenErrors, type CheckGroup } from "./product";
import { countBy, useVersions } from "./Versions";

const PANEL_URL = `${APP_URL}/painel`;
const WEEK = 7 * 86_400_000;
const CHANNELS: Record<string, string> = { web: "Navegador", pwa_android: "PWA Android", pwa_ios: "PWA iPhone" };

const CHECKLIST: CheckGroup[] = [
  ["Produto", [
    ["onboarding", "Onboarding no navegador", "Primeiro acesso guiado até a primeira captação."],
    ["instalacao", "Instalação como PWA", "Convite para instalar testado no Android e no iPhone."],
  ]],
  ["Endereço", [
    ["dominio", "Domínio do painel", "imobgrowthos.com.br/painel com HTTPS e instalação testada."],
  ]],
  ["Confiança e dados", [
    ["termos", "Termos e privacidade (LGPD)", "Links publicados no painel."],
    ["analytics", "Analytics de uso", "Eventos de ativação e retenção do painel."],
  ]],
];

export function WebScreen() {
  const installs = useVersions().installs;
  const errorsQuery = useOpenErrors(["imobgrowth_web"]);
  const errors = errorsQuery.data ?? [];
  const list = useChecklist("imob_web_checklist_v1", CHECKLIST);
  const tenants = useTenants().data;

  const devices = installs.data?.filter((d) => d.channel !== "apk");
  const channels = countBy(devices ?? [], (d) => d.channel);
  const weekly = devices?.filter((d) => d.lastSeenAt && Date.now() - new Date(d.lastSeenAt).getTime() < WEEK).length;
  const clients = tenants?.filter((t) => !isDemo(t) && isActive(t) && !isCanceled(t));
  const using = devices && clients ? clients.filter((t) => devices.some((d) => d.tenantSlug === t.slug)).length : undefined;
  const errors24h = errorsQuery.data ? errorsLast24h(errors) : undefined;
  const health =
    (errors24h ?? 0) >= 10 ? { label: "Precisa de atenção", color: "#EF4444" }
    : installs.error ? { label: "Medição indisponível", color: "#94A3B8" }
    : !devices || !errorsQuery.data ? { label: "Verificando…", color: "#94A3B8" }
    : devices.length === 0 ? { label: "Sem sinal ainda", color: "#94A3B8" }
    : errors.length ? { label: "Estável, com erros recentes", color: "#F59E0B" }
    : { label: "Saudável", color: "#10B981" };

  return (
    <Hero title="ImobGrowth Web" subtitle="O painel do corretor no navegador e como PWA: adoção, saúde e lançamento" health={health}>
      <div className="flex flex-wrap gap-2">
        <Btn onClick={() => window.open(PANEL_URL, "_blank", "noopener")}>Abrir painel</Btn>
        <Btn variant="ghost" onClick={() => void copy(PANEL_URL, (m) => toast.success(m))}>Copiar link</Btn>
      </div>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
        <Kpi label="Navegadores e aparelhos" value={devices?.length ?? "—"} />
        <Kpi label="Ativos em 7 dias" value={weekly ?? "—"} />
        <Kpi label="Clientes usando" value={using === undefined ? "—" : `${using} de ${clients?.length ?? 0}`} />
        <Kpi label="Erros 24h" value={errors24h ?? "—"} color={errors24h ? "#EF4444" : undefined} />
      </div>

      <Section n="01" title="Uso & saúde">
        <Card className="space-y-3">
          <h3 className="font-bold">Por onde usam</h3>
          {channels.length === 0 && (
            <p className="text-sm text-muted-foreground">
              {installs.error ? "Medição indisponível: a API ainda não respondeu com os aparelhos." : devices ? "Nenhum acesso reportado ainda. Aparece quando um corretor abrir o painel." : "Carregando…"}
            </p>
          )}
          {channels.map(([channel, n]) => (
            <div key={channel} className="space-y-1">
              <div className="flex justify-between text-sm">
                <span>{CHANNELS[channel] ?? channel}</span>
                <span>{n}</span>
              </div>
              <Progress done={n} total={devices?.length ?? 0} />
            </div>
          ))}
        </Card>
        <ErrorList errors={errors} empty="Nenhum erro aberto no painel. 🎉" />
      </Section>

      <Section n="02" title="Checklist de lançamento" subtitle={`${list.done}/${list.total} itens feitos`}>
        <Checklist list={list} />
      </Section>

      <AppProfileCard app="web" />
    </Hero>
  );
}
