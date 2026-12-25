"use client";

import { Sparkles, Upload, X } from "lucide-react";
import { useParams, useRouter } from "next/navigation";
import { useContext, useState } from "react";
import { toast } from "sonner";
import { AMENITY_LABEL } from "@/lib/imobgrowth";
import { uploadImage } from "@/lib/imob-app/api";
import { Acting, useAction, useImob, useTeam, useTenant } from "@/lib/imob-app/queries";
import { PROPERTY_STATUSES, PROPERTY_TYPES, PURPOSES, SEASON_UNITS, type Owner, type Property } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { FillWithAi, GeneratePost } from "./PropertyAi";
import { Btn, Card, Field, Page, QueryState, Select, inputClass } from "./ui";

const TEXT = ["title", "purpose", "seasonUnit", "propertyType", "status", "neighborhood", "city", "state", "address", "zipCode", "description"] as const;
const NUMBERS = { price: "Preço (R$)", condoFee: "Condomínio (R$)", iptu: "IPTU (R$)", areaM2: "Área (m²)", bedrooms: "Quartos", suites: "Suítes", bathrooms: "Banheiros", parkingSpots: "Vagas" } as const;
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
  const manager = !!useTenant().data?.isManager;
  const { busy, save } = useAction();
  const [f, setF] = useState<Form>(() => toForm(property));
  const [uploading, setUploading] = useState(0);
  const [dragging, setDragging] = useState<number | null>(null);
  const set = (k: keyof Form) => (e: { target: { value: string } }) => setF((old) => ({ ...old, [k]: e.target.value }));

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

  return (
    <Page title={property ? "Editar imóvel" : "Novo imóvel"} actions={<Btn variant="ghost" onClick={() => router.push(base)}>Voltar</Btn>}>
      <div className="grid gap-4 xl:grid-cols-2">
        <FillWithAi onFields={(fields) => setF((old) => {
          const next: Record<string, unknown> = { ...old };
          for (const [key, value] of Object.entries(fields)) {
            // Finalidade e tipo têm valor padrão: só mudam em cadastro novo. O resto só entra em campo vazio.
            const isChoice = key === "purpose" || key === "propertyType" || key === "seasonUnit";
            if (isChoice ? !property : !next[key]) next[key] = String(value);
          }
          return next as Form;
        })} />
        {property && <GeneratePost propertyId={property._id} coverUrl={f.photoUrls[0]} manager={manager} />}
      </div>
      <form onSubmit={submit} className="grid gap-4 xl:grid-cols-[1.2fr_1fr]">
        <div className="space-y-4">
          <Card className="space-y-3">
            <label
              onDragOver={(e) => e.preventDefault()}
              onDrop={(e) => { e.preventDefault(); void addFiles(e.dataTransfer.files); }}
              className="flex cursor-pointer flex-col items-center gap-2 rounded-xl border-2 border-dashed border-border p-6 text-center text-sm text-muted-foreground hover:border-primary"
            >
              <Upload className="size-6" />
              {uploading ? `Enviando ${uploading}…` : "Arraste as fotos aqui ou clique para escolher. A primeira é a capa."}
              <input type="file" accept="image/*" multiple hidden onChange={(e) => { void addFiles(e.target.files); e.target.value = ""; }} />
            </label>
            <div className="grid grid-cols-3 gap-2 sm:grid-cols-4">
              {f.photoUrls.map((url, i) => (
                <div key={url} draggable onDragStart={() => setDragging(i)} onDragOver={(e) => e.preventDefault()}
                  onDrop={(e) => { e.preventDefault(); if (dragging !== null) movePhoto(dragging, i); setDragging(null); }}
                  className="relative aspect-square cursor-move overflow-hidden rounded-lg border border-border">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={url} alt="" className="size-full object-cover" />
                  {i === 0 ? (
                    <span className="absolute bottom-1 left-1 rounded bg-primary px-1.5 text-[10px] font-bold text-primary-foreground">CAPA</span>
                  ) : (
                    <button type="button" onClick={() => movePhoto(i, 0)} className="absolute bottom-1 left-1 cursor-pointer rounded bg-black/70 px-1.5 text-[10px] text-white">Capa</button>
                  )}
                  <button type="button" aria-label="Remover foto" onClick={() => setF({ ...f, photoUrls: f.photoUrls.filter((u) => u !== url) })}
                    className="absolute right-1 top-1 cursor-pointer rounded-full bg-black/70 p-1 text-white">
                    <X className="size-3" />
                  </button>
                </div>
              ))}
            </div>
          </Card>
          <Card className="space-y-2">
            <div className="flex items-center justify-between gap-2">
              <span className="text-sm font-semibold">Descrição</span>
              <Btn variant="ghost" loading={busy} onClick={async () => {
                const out = await save<{ description: string }>("generateDescription", f);
                if (out) setF((old) => ({ ...old, description: out.description }));
              }}>
                <Sparkles className="size-4" /> Escrever com IA
              </Btn>
            </div>
            <textarea className={inputClass} rows={9} value={f.description} onChange={set("description")} />
          </Card>
        </div>

        <div className="space-y-4">
          <Card className="grid grid-cols-2 gap-3">
            <Field label="Título" className="col-span-2"><input className={inputClass} value={f.title} onChange={set("title")} required /></Field>
            <Field label="Finalidade"><Select options={PURPOSES} value={f.purpose} onChange={set("purpose")} /></Field>
            {f.purpose === "season" && <Field label="Preço da temporada"><Select options={SEASON_UNITS} value={f.seasonUnit} onChange={set("seasonUnit")} /></Field>}
            <Field label="Tipo"><Select options={PROPERTY_TYPES} value={f.propertyType} onChange={set("propertyType")} /></Field>
            <Field label="Status"><Select options={PROPERTY_STATUSES} value={f.status} onChange={set("status")} /></Field>
            {Object.entries(NUMBERS).map(([k, label]) => (
              <Field key={k} label={label}>
                <input className={inputClass} type="number" min="0" step="any" value={f[k as keyof typeof NUMBERS]} onChange={set(k as keyof Form)} />
              </Field>
            ))}
            <Field label="CEP"><input className={inputClass} value={f.zipCode} onChange={set("zipCode")} /></Field>
            <Field label="Bairro"><input className={inputClass} value={f.neighborhood} onChange={set("neighborhood")} /></Field>
            <Field label="Cidade"><input className={inputClass} value={f.city} onChange={set("city")} /></Field>
            <Field label="UF"><input className={inputClass} maxLength={2} value={f.state} onChange={set("state")} /></Field>
            <Field label="Endereço" className="col-span-2"><input className={inputClass} value={f.address} onChange={set("address")} /></Field>
            <fieldset className="col-span-2 space-y-1">
              <legend className="text-xs font-medium text-muted-foreground">Comodidades</legend>
              <div className="grid grid-cols-2 gap-x-3 gap-y-1">
                {Object.entries(AMENITY_LABEL).map(([key, label]) => (
                  <label key={key} className="flex items-center gap-2 text-sm">
                    <input type="checkbox" checked={f.amenities.includes(key)}
                      onChange={(e) => setF({ ...f, amenities: e.target.checked ? [...f.amenities, key] : f.amenities.filter((a) => a !== key) })} />
                    {label}
                  </label>
                ))}
              </div>
            </fieldset>
            <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={f.featured} onChange={(e) => setF({ ...f, featured: e.target.checked })} /> Destaque no site</label>
            <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={f.exclusive} onChange={(e) => setF({ ...f, exclusive: e.target.checked })} /> Exclusivo</label>
          </Card>
          <Btn type="submit" loading={busy} disabled={uploading > 0} className={cn("w-full py-3")}>{property ? "Salvar alterações" : "Publicar"}</Btn>
        </div>
      </form>
      {property && <Extras propertyId={property._id} />}
    </Page>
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
