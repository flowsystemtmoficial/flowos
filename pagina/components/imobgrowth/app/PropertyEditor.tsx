"use client";

import { ArrowLeft, Check, Circle, ExternalLink, Minus, Plus, Send, Sparkles, Upload, X } from "lucide-react";
import { useParams, useRouter } from "next/navigation";
import { useContext, useState, type ReactNode } from "react";
import { toast } from "sonner";
import { AMENITY_LABEL } from "@/lib/imobgrowth";
import { uploadImage } from "@/lib/imob-app/api";
import { Acting, useAction, useImob, useTeam, useTenant } from "@/lib/imob-app/queries";
import { PROPERTY_STATUSES, PROPERTY_TYPES, PURPOSES, SEASON_UNITS, priceText, siteUrl, type Owner, type Property } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { FillWithAi, GeneratePost } from "./PropertyAi";
import { CHECKS, score, scoreColor, shareUrl } from "./propertyQuality";
import { Btn, Card, Field, Page, QueryState, Select, inputClass } from "./ui";

const TEXT = ["title", "purpose", "seasonUnit", "propertyType", "status", "neighborhood", "city", "state", "address", "zipCode", "description"] as const;
const NUMBERS = { price: "Preço (R$)", condoFee: "Condomínio (R$)", iptu: "IPTU (R$)", areaM2: "Área (m²)", bedrooms: "Quartos", suites: "Suítes", bathrooms: "Banheiros", parkingSpots: "Vagas" } as const;
const MONEY = ["price", "condoFee", "iptu", "areaM2"] as const;
const ROOMS = ["bedrooms", "suites", "bathrooms", "parkingSpots"] as const;
type Form = Record<(typeof TEXT)[number] | keyof typeof NUMBERS, string> & { photoUrls: string[]; amenities: string[]; featured: boolean; exclusive: boolean };

function toForm(p?: Property): Form {
  const base = Object.fromEntries([...TEXT, ...Object.keys(NUMBERS)].map((k) => {
    const v = p?.[k as keyof Property];
    return [k, v === null || v === undefined || (k in NUMBERS && !Number(v)) ? "" : String(k in NUMBERS ? Number(v) : v)];
  })) as unknown as Form;
  return {
    ...base,
    purpose: p?.purpose ?? "sale", seasonUnit: p?.seasonUnit ?? "day", propertyType: p?.propertyType ?? "apartment", status: p?.status ?? "available",
    photoUrls: p?.photoUrls ?? [], amenities: p?.amenities ?? [], featured: !!p?.featured, exclusive: !!p?.exclusive,
  };
}

export default function PropertyEditor() {
  const { id } = useParams<{ id?: string }>();
  return <PropertyEditorFor id={id} />;
}

/** `id` vazio = cadastro novo. */
export function PropertyEditorFor({ id }: { id?: string }) {
  const existing = useImob<Property>("getProperty", { id }, { enabled: !!id });
  if (id && !existing.data) return <Page title="Imóvel"><QueryState q={existing} /></Page>;
  return <Editor key={id ?? "novo"} property={existing.data} />;
}

function Editor({ property }: { property?: Property }) {
  const router = useRouter();
  const { base } = useContext(Acting);
  const tenant = useTenant().data;
  const manager = !!tenant?.isManager;
  const { busy, save } = useAction();
  const [f, setF] = useState<Form>(() => toForm(property));
  const [initial] = useState(() => JSON.stringify(toForm(property)));
  const dirty = JSON.stringify(f) !== initial;
  const [tab, setTab] = useState("anuncio");
  const [uploading, setUploading] = useState(0);
  const [dragging, setDragging] = useState<number | null>(null);
  const set = (k: keyof Form) => (e: { target: { value: string } }) => setF((old) => ({ ...old, [k]: e.target.value }));
  const back = () => {
    if (!dirty || confirm("Sair sem salvar as alterações?")) router.push(base);
  };

  async function addFiles(files: FileList | null) {
    const images = [...(files ?? [])].filter((x) => x.type.startsWith("image/"));
    setUploading((n) => n + images.length);
    // Um de cada vez para manter a ordem escolhida.
    for (const file of images) {
      try {
        const url = await uploadImage(file);
        setF((old) => ({ ...old, photoUrls: [...old.photoUrls, url].slice(0, 40) }));
      } catch (err) {
        toast.error(err instanceof Error ? err.message : "Erro ao enviar a imagem.");
      }
      setUploading((n) => n - 1);
    }
  }

  function movePhoto(from: number, to: number) {
    const photoUrls = [...f.photoUrls];
    photoUrls.splice(to, 0, ...photoUrls.splice(from, 1));
    setF({ ...f, photoUrls });
  }

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    const out = property
      ? await save("updateProperty", { id: property._id, ...f }, "Imóvel salvo")
      : await save("createProperty", f, "Imóvel publicado");
    if (out) router.push(base);
  }

  // O rascunho vale como imóvel para a nota e a prévia: elas reagem enquanto se digita.
  const draft = { ...f, _id: property?._id ?? "", slug: property?.slug ?? "" } as unknown as Property;
  const quality = score(draft);
  const url = property && tenant ? `${siteUrl(tenant)}/${property.slug}` : "";
  const tabs = property ? [["anuncio", "Anúncio"], ["divulgar", "Divulgar"], ["negocio", "Proprietário e parceria"]] : [];
  const chips = (label: string, k: "purpose" | "status" | "seasonUnit", options: Record<string, string>) => (
    <div className="space-y-1">
      <p className="text-xs font-medium text-muted-foreground">{label}</p>
      <div className="flex flex-wrap gap-2">
        {Object.entries(options).map(([value, text]) => (
          <button key={value} type="button" aria-pressed={f[k] === value} onClick={() => setF({ ...f, [k]: value })}
            className={cn(chip, f[k] === value && chipOn)}>
            {text}
          </button>
        ))}
      </div>
    </div>
  );
  const number = (k: keyof typeof NUMBERS) => (
    <Field key={k} label={NUMBERS[k]}>
      <input className={inputClass} type="number" min="0" step="any" value={f[k]} onChange={set(k)} />
    </Field>
  );

  return (
    <Page
      title={property ? "Editar imóvel" : "Novo imóvel"}
      subtitle={property ? f.title : "Comece pelas fotos: é o que mais traz contato."}
      actions={<Btn variant="ghost" onClick={back}><ArrowLeft className="size-4" /> Voltar</Btn>}
    >
      {tabs.length > 0 && (
        <div className="flex gap-1 overflow-x-auto border-b border-border">
          {tabs.map(([key, label]) => (
            <button key={key} type="button" onClick={() => setTab(key)}
              className={cn("shrink-0 cursor-pointer border-b-2 border-transparent px-4 py-2 text-sm text-muted-foreground hover:text-foreground",
                tab === key && "border-primary font-semibold text-foreground")}>
              {label}
            </button>
          ))}
        </div>
      )}

      <div className="grid items-start gap-4 xl:grid-cols-[1fr_340px]">
        <div className="min-w-0">
          <form id="imovel" onSubmit={submit} onInvalid={() => setTab("anuncio")} className={cn("space-y-4", tab !== "anuncio" && "hidden")}>
            <FillWithAi onFields={(fields) => setF((old) => {
              const next: Record<string, unknown> = { ...old };
              for (const [key, value] of Object.entries(fields)) {
                // Finalidade e tipo têm valor padrão: só mudam em cadastro novo. O resto só entra em campo vazio.
                const isChoice = key === "purpose" || key === "propertyType" || key === "seasonUnit";
                if (isChoice ? !property : !next[key]) next[key] = String(value);
              }
              return next as Form;
            })} />

            <Section title="Fotos" hint={`${f.photoUrls.length} de 40 · arraste para ordenar, a primeira é a capa`}>
              <div className="grid grid-cols-3 gap-2 sm:grid-cols-5">
                {f.photoUrls.map((photo, i) => (
                  <div key={photo} draggable onDragStart={() => setDragging(i)} onDragOver={(e) => e.preventDefault()}
                    onDrop={(e) => { e.preventDefault(); if (dragging !== null) movePhoto(dragging, i); setDragging(null); }}
                    className={cn("relative aspect-square cursor-move overflow-hidden rounded-xl border border-border", i === 0 && "col-span-2 row-span-2")}>
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={photo} alt="" className="size-full object-cover" />
                    {i === 0 ? (
                      <span className="absolute bottom-1 left-1 rounded bg-primary px-1.5 text-[10px] font-bold text-primary-foreground">CAPA</span>
                    ) : (
                      <button type="button" onClick={() => movePhoto(i, 0)} className="absolute bottom-1 left-1 cursor-pointer rounded bg-black/70 px-1.5 text-[10px] text-white">Capa</button>
                    )}
                    <button type="button" aria-label="Remover foto" onClick={() => setF({ ...f, photoUrls: f.photoUrls.filter((u) => u !== photo) })}
                      className="absolute right-1 top-1 cursor-pointer rounded-full bg-black/70 p-1 text-white">
                      <X className="size-3" />
                    </button>
                  </div>
                ))}
                <label
                  onDragOver={(e) => e.preventDefault()}
                  onDrop={(e) => { e.preventDefault(); void addFiles(e.dataTransfer.files); }}
                  className={cn("flex cursor-pointer flex-col items-center justify-center gap-1 rounded-xl border-2 border-dashed border-border p-2 text-center text-xs text-muted-foreground hover:border-primary",
                    f.photoUrls.length ? "aspect-square" : "col-span-full py-10")}
                >
                  <Upload className="size-6" />
                  {uploading ? `Enviando ${uploading}…` : f.photoUrls.length ? "Adicionar" : "Arraste as fotos aqui ou clique para escolher"}
                  <input type="file" accept="image/*" multiple hidden onChange={(e) => { void addFiles(e.target.files); e.target.value = ""; }} />
                </label>
              </div>
            </Section>

            <Section title="O essencial">
              <Field label="Título"><input className={inputClass} value={f.title} onChange={set("title")} placeholder="Casa com quintal no Centro" required /></Field>
              {chips("Finalidade", "purpose", PURPOSES)}
              {f.purpose === "season" && chips("Preço da temporada", "seasonUnit", SEASON_UNITS)}
              {chips("Status", "status", PROPERTY_STATUSES)}
              <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
                <Field label="Tipo"><Select options={PROPERTY_TYPES} value={f.propertyType} onChange={set("propertyType")} /></Field>
                {MONEY.map(number)}
              </div>
              <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
                {ROOMS.map((k) => {
                  const value = Number(f[k]) || 0;
                  const step = (next: number) => setF({ ...f, [k]: next > 0 ? String(next) : "" });
                  return (
                    <div key={k} className="space-y-1">
                      <p className="text-xs font-medium text-muted-foreground">{NUMBERS[k]}</p>
                      <div className="flex items-center justify-between rounded-lg border border-border bg-background p-1">
                        <button type="button" aria-label={`Menos ${NUMBERS[k]}`} onClick={() => step(value - 1)} className={stepButton}><Minus className="size-4" /></button>
                        <span className="text-sm font-bold">{value}</span>
                        <button type="button" aria-label={`Mais ${NUMBERS[k]}`} onClick={() => step(value + 1)} className={stepButton}><Plus className="size-4" /></button>
                      </div>
                    </div>
                  );
                })}
              </div>
            </Section>

            <Section title="Localização">
              <div className="grid grid-cols-2 gap-3 sm:grid-cols-6">
                <Field label="CEP" className="sm:col-span-2"><input className={inputClass} value={f.zipCode} onChange={set("zipCode")} /></Field>
                <Field label="Bairro" className="sm:col-span-2"><input className={inputClass} value={f.neighborhood} onChange={set("neighborhood")} /></Field>
                <Field label="Cidade"><input className={inputClass} value={f.city} onChange={set("city")} /></Field>
                <Field label="UF"><input className={inputClass} maxLength={2} value={f.state} onChange={set("state")} /></Field>
                <Field label="Endereço" className="col-span-full"><input className={inputClass} value={f.address} onChange={set("address")} /></Field>
              </div>
            </Section>

            <Section title="Descrição" hint={`${f.description.trim().length} caracteres · a partir de 150 o anúncio fica completo`}>
              <textarea className={inputClass} aria-label="Descrição" rows={8} value={f.description} onChange={set("description")} />
              <Btn variant="ghost" loading={busy} onClick={async () => {
                const out = await save<{ description: string }>("generateDescription", f);
                if (out) setF((old) => ({ ...old, description: out.description }));
              }}>
                <Sparkles className="size-4" /> Escrever com IA
              </Btn>
            </Section>

            <Section title="Comodidades e destaque">
              <div className="flex flex-wrap gap-2">
                {Object.entries(AMENITY_LABEL).map(([key, label]) => {
                  const on = f.amenities.includes(key);
                  return (
                    <button key={key} type="button" aria-pressed={on} className={cn(chip, on && chipOn)}
                      onClick={() => setF({ ...f, amenities: on ? f.amenities.filter((a) => a !== key) : [...f.amenities, key] })}>
                      {label}
                    </button>
                  );
                })}
              </div>
              <div className="flex flex-wrap gap-4 border-t border-border pt-3">
                <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={f.featured} onChange={(e) => setF({ ...f, featured: e.target.checked })} /> Destaque no site</label>
                <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={f.exclusive} onChange={(e) => setF({ ...f, exclusive: e.target.checked })} /> Exclusivo</label>
              </div>
            </Section>
          </form>

          {/* Ficam montados para não perder o que foi digitado ao trocar de aba. */}
          {property && (
            <>
              <div className={cn("space-y-4", tab !== "divulgar" && "hidden")}>
                {dirty && <p className="text-sm text-amber-500">Salve o anúncio antes: o post usa os dados já salvos.</p>}
                <GeneratePost propertyId={property._id} coverUrl={f.photoUrls[0]} manager={manager} />
              </div>
              <div className={cn(tab !== "negocio" && "hidden")}><Extras propertyId={property._id} /></div>
            </>
          )}
        </div>

        <aside className="space-y-4 xl:sticky xl:top-20">
          <Card className="overflow-hidden p-0">
            <div className="flex aspect-video items-center justify-center bg-muted text-xs text-muted-foreground">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              {f.photoUrls[0] ? <img src={f.photoUrls[0]} alt="" className="size-full object-cover" /> : "Sem foto de capa"}
            </div>
            <div className="space-y-1 p-3">
              <p className="text-xl font-bold">{priceText(draft)}</p>
              <p className="truncate text-sm font-semibold">{f.title || "Título do imóvel"}</p>
              <p className="truncate text-xs text-muted-foreground">
                {[f.neighborhood, f.city, Number(f.bedrooms) ? `${f.bedrooms} qtos` : "", Number(f.areaM2) ? `${Number(f.areaM2)} m²` : ""].filter(Boolean).join(" · ")}
              </p>
              {url && (
                <div className="flex gap-2 pt-2">
                  <a className={cn(chip, "flex flex-1 items-center justify-center gap-2")} target="_blank" rel="noreferrer" href={url}><ExternalLink className="size-4" /> Ver no site</a>
                  <a className={cn(chip, chipOn, "flex flex-1 items-center justify-center gap-2")} target="_blank" rel="noreferrer" href={shareUrl(draft, url)}><Send className="size-4" /> Enviar</a>
                </div>
              )}
            </div>
          </Card>
          <Card className="space-y-3">
            <div className="flex items-center justify-between">
              <p className="text-sm font-semibold">Qualidade do anúncio</p>
              <p className="text-lg font-bold" style={{ color: scoreColor(quality) }}>{quality}%</p>
            </div>
            <div className="h-2 rounded-full bg-muted">
              <div className="h-full rounded-full transition-all" style={{ width: `${quality}%`, background: scoreColor(quality) }} />
            </div>
            <ul className="space-y-1">
              {CHECKS.map((c) => {
                const ok = c.ok(draft);
                return (
                  <li key={c.todo} className={cn("flex items-center gap-2 text-sm", ok && "text-muted-foreground line-through")}>
                    {ok ? <Check className="size-4 text-emerald-500" /> : <Circle className="size-4 text-muted-foreground" />}
                    <span className="flex-1 first-letter:uppercase">{c.todo}</span>
                    {!ok && <span className="text-xs font-semibold text-primary">+{c.weight}%</span>}
                  </li>
                );
              })}
            </ul>
          </Card>
        </aside>
      </div>

      {tab === "anuncio" && (
        // A margem da direita deixa livre o botão do assistente.
        <div className="sticky bottom-3 z-10 mr-16 flex items-center justify-between gap-3 rounded-2xl border border-border bg-card/95 p-3 shadow-lg backdrop-blur">
          <p className={cn("text-sm", dirty ? "font-semibold text-amber-500" : "text-muted-foreground")}>{dirty ? "Alterações não salvas" : "Sem alterações"}</p>
          <Btn type="submit" form="imovel" className="px-6" loading={busy} disabled={uploading > 0}>{property ? "Salvar alterações" : "Publicar"}</Btn>
        </div>
      )}
    </Page>
  );
}

const chip = "cursor-pointer rounded-full border border-border px-3 py-1.5 text-sm hover:bg-muted";
const chipOn = "border-primary bg-primary font-semibold text-primary-foreground hover:bg-primary";
const stepButton = "flex size-7 cursor-pointer items-center justify-center rounded-md hover:bg-muted";

function Section({ title, hint, children }: { title: string; hint?: string; children: ReactNode }) {
  return (
    <Card className="space-y-3">
      <div>
        <h2 className="font-bold">{title}</h2>
        {hint && <p className="text-xs text-muted-foreground">{hint}</p>}
      </div>
      {children}
    </Card>
  );
}

/** Proprietário/captação e compartilhamento na comunidade. */
function Extras({ propertyId }: { propertyId: string }) {
  const tenant = useTenant().data!;
  const owner = useImob<Owner>("getPropertyOwner", { propertyId });
  const shares = useImob<{ propertyId: string; commissionPercent?: number | string | null }[]>("listMyShares");
  const share = shares.data?.find((s) => s.propertyId === propertyId);
  return (
    <div className="grid gap-4 xl:grid-cols-2">
      {owner.data && <OwnerForm key={propertyId} propertyId={propertyId} owner={owner.data} manager={tenant.isManager} />}
      {tenant.isManager && shares.data && <ShareForm key={String(!!share)} propertyId={propertyId} share={share} />}
    </div>
  );
}

function OwnerForm({ propertyId, owner, manager }: { propertyId: string; owner: Owner; manager: boolean }) {
  const team = useTeam(manager);
  const { busy, save } = useAction();
  const [f, setF] = useState({
    ownerName: owner.ownerName ?? "", ownerPhone: owner.ownerPhone ?? "", ownerEmail: owner.ownerEmail ?? "",
    captorId: owner.captorId ?? "", commissionPercent: owner.commissionPercent == null ? "" : String(Number(owner.commissionPercent)), notes: owner.notes ?? "",
  });
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });
  return (
    <Card className="space-y-2">
      <p className="text-sm font-semibold">Proprietário e captação</p>
      <input className={inputClass} placeholder="Nome do proprietário" value={f.ownerName} onChange={set("ownerName")} />
      <div className="grid grid-cols-2 gap-2">
        <input className={inputClass} placeholder="Telefone" value={f.ownerPhone} onChange={set("ownerPhone")} />
        <input className={inputClass} placeholder="E-mail" value={f.ownerEmail} onChange={set("ownerEmail")} />
      </div>
      {manager && (
        <div className="grid grid-cols-2 gap-2">
          <Select placeholder="Captador" value={f.captorId} onChange={set("captorId")} options={Object.fromEntries((team.data?.members ?? []).map((m) => [m.userId, m.name]))} />
          <input className={inputClass} placeholder="Comissão %" value={f.commissionPercent} onChange={set("commissionPercent")} />
        </div>
      )}
      <textarea className={inputClass} rows={2} placeholder="Observações" value={f.notes} onChange={set("notes")} />
      <Btn variant="ghost" loading={busy} onClick={() => void save("savePropertyOwner", { propertyId, ...f }, "Proprietário salvo")}>Salvar proprietário</Btn>
    </Card>
  );
}

function ShareForm({ propertyId, share }: { propertyId: string; share?: { commissionPercent?: number | string | null } }) {
  const { busy, save } = useAction();
  const [percent, setPercent] = useState(share?.commissionPercent == null ? "" : String(Number(share.commissionPercent)));
  return (
    <Card className="space-y-2">
      <p className="text-sm font-semibold">Comunidade</p>
      <p className="text-xs text-muted-foreground">Outros clientes ImobGrowth veem este imóvel e podem propor parceria.</p>
      <Field label="Parceria oferecida (%)"><input className={inputClass} value={percent} onChange={(e) => setPercent(e.target.value)} /></Field>
      <div className="flex gap-2">
        <Btn loading={busy} onClick={() => void save("setShare", { propertyId, commissionPercent: percent }, "Compartilhado")}>{share ? "Atualizar" : "Compartilhar"}</Btn>
        {share && <Btn variant="danger" onClick={() => void save("setShare", { propertyId, shared: false }, "Retirado da comunidade")}>Retirar</Btn>}
      </div>
    </Card>
  );
}
