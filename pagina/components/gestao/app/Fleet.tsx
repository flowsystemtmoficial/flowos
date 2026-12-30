"use client";

// Frota: um cartão por APK publicado e os clientes que ainda usam o app padrão.
import { MoreVertical, Plus } from "lucide-react";
import { toast } from "sonner";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { API_URL, rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { isActive, isCanceled, isDemo, useTenants } from "@/lib/gestao/tenants";
import { Btn, Card, Empty, Pill, copy } from "@/components/imobgrowth/app/ui";
import { codeOf, versionOf, type Device, type Release } from "../Versions";
import { P } from "@/lib/gestao/product";

export const DEFAULT_SLUG = P.app.platform;
const day = (v?: string) => (v ? new Date(v).toLocaleDateString("pt-BR") : null);
const size = (bytes?: number) => (bytes ? `${(bytes / 1_048_576).toLocaleString("pt-BR", { maximumFractionDigits: 1 })} MB` : null);

export function Fleet({ releases, devices, error, loaded, onGenerate, show }: {
  releases: Release[]; devices?: Device[]; error?: string; loaded: boolean; onGenerate: (org: string) => void;
  /** Filtra só os cartões; o alcance e quem usa o app padrão contam todos os releases. */
  show?: (release: Release) => boolean;
}) {
  const tenants = useTenants().data ?? [];
  const { busy, run } = useAction();
  const own = new Set(releases.map((r) => r.slug));
  const onDefault = tenants.filter((t) => !isDemo(t) && isActive(t) && !isCanceled(t) && !own.has(`${DEFAULT_SLUG}-${t.slug}`));
  const orgOf = (r: Release) => (r.slug?.startsWith(`${DEFAULT_SLUG}-`) ? r.slug.slice(DEFAULT_SLUG.length + 1) : "");

  /** Aparelhos com APK que este release atualiza. */
  const reach = (r: Release) => {
    if (!devices) return null;
    const org = orgOf(r);
    return devices.filter((d) => d.channel === "apk" && (org ? d.tenantSlug === org : !own.has(`${DEFAULT_SLUG}-${d.tenantSlug}`))).length;
  };

  return (
    <div className="space-y-3">
      {error && <p className="text-sm text-red-500">{error}</p>}
      {loaded && releases.length === 0 && <Empty>Nenhum APK publicado ainda. Gere o primeiro para começar a distribuir.</Empty>}
      <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
        {(show ? releases.filter(show) : releases).map((r) => {
          const org = orgOf(r);
          const name = org ? tenants.find((t) => t.slug === org)?.name ?? org : "App padrão";
          const url = r.apkUrl ?? r.apk_url ?? `${API_URL}/downloads/android/${r.slug}/app.apk`;
          const count = reach(r);
          return (
            <Card key={r.slug} className="flex flex-col gap-3 transition-colors hover:border-primary/50 motion-reduce:transition-none">
              <div className="flex items-start justify-between gap-2">
                <div className="min-w-0">
                  <div className="truncate font-bold">{name}</div>
                  <div className="truncate text-xs text-muted-foreground">@{r.slug}</div>
                </div>
                <DropdownMenu>
                  <DropdownMenuTrigger aria-label={`Ações de ${name}`} className="cursor-pointer rounded-md p-1 text-muted-foreground hover:bg-muted">
                    <MoreVertical className="size-4" />
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end">
                    <DropdownMenuItem disabled={busy} onSelect={() => void run(() => rest("PATCH", `/admin/downloads/android/${r.slug}`, { force: !r.force }))}>
                      {r.force ? "Tornar opcional" : "Tornar obrigatória"}
                    </DropdownMenuItem>
                    <DropdownMenuItem disabled={busy} className="text-red-500"
                      onSelect={() => window.confirm(`Remover OTA?\n\nApagar o APK e o feed OTA de "${r.slug}"?`) && void run(() => rest("DELETE", `/admin/downloads/android/${r.slug}`), "OTA removido.")}>
                      Remover
                    </DropdownMenuItem>
                  </DropdownMenuContent>
                </DropdownMenu>
              </div>
              <div className="flex flex-wrap items-baseline gap-2">
                <span className="text-2xl font-bold tracking-tight">v{versionOf(r)}</span>
                <span className="text-xs text-muted-foreground">build {codeOf(r)}</span>
                {r.force && <Pill color="#F59E0B">OBRIGATÓRIA</Pill>}
              </div>
              <div className="text-xs text-muted-foreground">
                {[day(r.updatedAt), size(r.sizeBytes), count === null ? null : `${count} ${count === 1 ? "aparelho" : "aparelhos"}`].filter(Boolean).join(" · ")}
              </div>
              {r.releaseNotes && <div className="line-clamp-3 whitespace-pre-wrap text-xs">{r.releaseNotes}</div>}
              <div className="mt-auto flex gap-2">
                <Btn variant="ghost" className="flex-1" onClick={() => void copy(url, (m) => toast.success(m))}>Copiar link</Btn>
                <Btn variant="ghost" className="flex-1" onClick={() => onGenerate(org)}>Nova versão</Btn>
              </div>
            </Card>
          );
        })}
      </div>
      {loaded && onDefault.length > 0 && (
        <Card className="space-y-2 border-dashed">
          <div>
            <h3 className="font-bold">Usam o app padrão ({onDefault.length})</h3>
            <p className="text-xs text-muted-foreground">Clientes ativos sem APK com a própria marca. Toque para gerar.</p>
          </div>
          <div className="flex flex-wrap gap-2">
            {onDefault.map((t) => (
              <button key={t.slug} type="button" onClick={() => onGenerate(t.slug)}
                className="inline-flex cursor-pointer items-center gap-1 rounded-full border border-border px-3 py-1 text-xs font-semibold hover:border-primary hover:bg-primary/10">
                <Plus className="size-3" /> {t.name}
              </button>
            ))}
          </div>
        </Card>
      )}
    </div>
  );
}
