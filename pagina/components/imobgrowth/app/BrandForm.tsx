"use client";

import type { Dispatch, SetStateAction } from "react";
import { toast } from "sonner";
import { uploadImage } from "@/lib/imob-app/api";
import type { Tenant } from "@/lib/imob-app/types";
import { Field, inputClass } from "./ui";

export const PROFILE_FIELDS = ["name", "ownerName", "whatsapp", "creci", "creciState", "city", "about", "logoUrl", "primaryColor"] as const;
export type Profile = Record<(typeof PROFILE_FIELDS)[number], string>;
export const toProfile = (t: Tenant): Profile => Object.fromEntries(PROFILE_FIELDS.map((k) => [k, String(t[k] ?? "")])) as Profile;

export function ImageField({ label, value, onChange, disabled }: { label: string; value: string; onChange: (url: string) => void; disabled?: boolean }) {
  return (
    <Field label={label}>
      <div className="flex items-center gap-3">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        {value && <img src={value} alt="" className="size-12 rounded-lg object-cover" />}
        <input type="file" accept="image/*" disabled={disabled} className="text-xs" onChange={async (e) => {
          const file = e.target.files?.[0];
          e.target.value = "";
          if (!file) return;
          try {
            onChange(await uploadImage(file));
          } catch (err) {
            toast.error(err instanceof Error ? err.message : "Erro ao enviar a imagem.");
          }
        }} />
        {value && !disabled && <button type="button" className="cursor-pointer text-xs text-red-500" onClick={() => onChange("")}>Remover</button>}
      </div>
    </Field>
  );
}

/** Marca e contato da imobiliária (os mesmos campos no perfil e no estúdio do site). */
export function BrandForm({ value: f, onChange, disabled }: { value: Profile; onChange: Dispatch<SetStateAction<Profile>>; disabled?: boolean }) {
  const set = (k: keyof Profile) => (e: { target: { value: string } }) => onChange({ ...f, [k]: e.target.value });
  const input = (k: keyof Profile, label: string, className?: string) => (
    <Field label={label} className={className}><input className={inputClass} value={f[k]} onChange={set(k)} disabled={disabled} /></Field>
  );
  return (
    <div className="grid grid-cols-2 gap-3">
      <div className="col-span-2"><ImageField label="Logo" value={f.logoUrl} disabled={disabled} onChange={(logoUrl) => onChange((old) => ({ ...old, logoUrl }))} /></div>
      {input("name", "Nome da imobiliária", "col-span-2")}
      <Field label="Cor da marca">
        <input type="color" className="h-9 w-full cursor-pointer rounded-lg border border-border bg-background" value={f.primaryColor || "#0EA5E9"} onChange={set("primaryColor")} disabled={disabled} />
      </Field>
      {input("whatsapp", "WhatsApp")}
      {input("ownerName", "Responsável")}
      {input("city", "Cidade")}
      {input("creci", "CRECI")}
      {input("creciState", "UF do CRECI")}
      <Field label="Sobre" className="col-span-2"><textarea className={inputClass} rows={4} value={f.about} onChange={set("about")} disabled={disabled} /></Field>
    </div>
  );
}
