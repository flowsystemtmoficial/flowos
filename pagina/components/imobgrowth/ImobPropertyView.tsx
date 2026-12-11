"use client";

import { useState, type CSSProperties } from "react";
import { ArrowLeft, ChevronLeft, ChevronRight, MapPin, MessageCircle } from "lucide-react";
import {
  PURPOSE_LABEL,
  STATUS_LABEL,
  TYPE_LABEL,
  accentColor,
  formatBRL,
  priceLabel,
  whatsappLink,
  type ImobProperty,
  type ImobTenant,
} from "@/lib/imobgrowth";
import { ImobHeader, Specs, WhatsappFab } from "./ImobCatalog";

type Props = { tenant: ImobTenant; property: ImobProperty; base: string; pageUrl: string };

export function ImobPropertyView({ tenant, property: p, base, pageUrl }: Props) {
  const [index, setIndex] = useState(0);
  const photos = p.photoUrls;
  const message = `Olá! Tenho interesse no imóvel "${p.title}" (${priceLabel(p)}).\n${pageUrl}`;
  const wa = whatsappLink(tenant, message);
  const style = { "--imob-accent": accentColor(tenant) } as CSSProperties;
  const go = (d: number) => setIndex((i) => (i + d + photos.length) % photos.length);

  const facts = [
    ["Tipo", TYPE_LABEL[p.propertyType] || p.propertyType],
    ["Finalidade", PURPOSE_LABEL[p.purpose]],
    p.areaM2 > 0 && ["Área", `${Math.round(p.areaM2)} m²`],
    p.bedrooms > 0 && ["Quartos", String(p.bedrooms)],
    p.suites > 0 && ["Suítes", String(p.suites)],
    p.bathrooms > 0 && ["Banheiros", String(p.bathrooms)],
    p.parkingSpots > 0 && ["Vagas", String(p.parkingSpots)],
    p.condoFee > 0 && ["Condomínio", `${formatBRL(p.condoFee)}/mês`],
    p.iptu > 0 && ["IPTU", `${formatBRL(p.iptu)}/ano`],
  ].filter(Boolean) as [string, string][];

  return (
    <div style={style} className="min-h-screen bg-slate-50 font-[family-name:var(--font-manrope)] text-slate-900">
      <ImobHeader tenant={tenant} base={base} />

      <main className="mx-auto max-w-6xl px-4 pb-28 pt-4">
        <a href={base || "/"} className="mb-4 inline-flex items-center gap-1 text-sm font-semibold text-slate-600 hover:text-slate-900">
          <ArrowLeft className="h-4 w-4" /> Todos os imóveis
        </a>

        <div className="grid gap-6 lg:grid-cols-[1.6fr_1fr]">
          <div>
            <div className="relative aspect-[4/3] overflow-hidden rounded-2xl bg-slate-200">
              {photos.length ? (
                // eslint-disable-next-line @next/next/no-img-element
                <img src={photos[index]} alt={`${p.title} — foto ${index + 1}`} className="h-full w-full object-cover" />
              ) : (
                <div className="flex h-full items-center justify-center text-slate-400">Sem fotos</div>
              )}
              {photos.length > 1 && (
                <>
                  <button
                    onClick={() => go(-1)}
                    aria-label="Foto anterior"
                    className="absolute left-3 top-1/2 -translate-y-1/2 rounded-full bg-white/90 p-2 shadow"
                  >
                    <ChevronLeft className="h-5 w-5" />
                  </button>
                  <button
                    onClick={() => go(1)}
                    aria-label="Próxima foto"
                    className="absolute right-3 top-1/2 -translate-y-1/2 rounded-full bg-white/90 p-2 shadow"
                  >
                    <ChevronRight className="h-5 w-5" />
                  </button>
                  <span className="absolute bottom-3 right-3 rounded-full bg-slate-900/70 px-2.5 py-1 text-xs font-semibold text-white">
                    {index + 1}/{photos.length}
                  </span>
                </>
              )}
            </div>
            {photos.length > 1 && (
              <div className="mt-3 flex gap-2 overflow-x-auto pb-1">
                {photos.map((src, i) => (
                  <button
                    key={src + i}
                    onClick={() => setIndex(i)}
                    className={`h-16 w-20 shrink-0 overflow-hidden rounded-lg border-2 ${
                      i === index ? "border-[var(--imob-accent)]" : "border-transparent opacity-70"
                    }`}
                  >
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img src={src} alt="" loading="lazy" className="h-full w-full object-cover" />
                  </button>
                ))}
              </div>
            )}

            {p.description && (
              <section className="mt-6 rounded-2xl border border-slate-200 bg-white p-5">
                <h2 className="mb-2 text-lg font-bold">Descrição</h2>
                <p className="whitespace-pre-line text-slate-700">{p.description}</p>
              </section>
            )}
          </div>

          <aside className="space-y-4 lg:sticky lg:top-24 lg:self-start">
            <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
              <div className="mb-2 flex flex-wrap gap-2">
                <span className="rounded-full bg-slate-100 px-2.5 py-1 text-xs font-bold">{PURPOSE_LABEL[p.purpose]}</span>
                {p.status !== "available" && (
                  <span className="rounded-full bg-slate-900 px-2.5 py-1 text-xs font-bold text-white">
                    {STATUS_LABEL[p.status] || p.status}
                  </span>
                )}
              </div>
              <h1 className="text-2xl font-extrabold leading-tight">{p.title}</h1>
              {(p.neighborhood || p.city) && (
                <p className="mt-2 flex items-center gap-1 text-slate-500">
                  <MapPin className="h-4 w-4 shrink-0" />
                  {[p.address, p.neighborhood, p.city, p.state].filter(Boolean).join(", ")}
                </p>
              )}
              <p className="mt-4 text-3xl font-extrabold" style={{ color: "var(--imob-accent)" }}>
                {priceLabel(p)}
              </p>
              <div className="mt-4">
                <Specs p={p} size="lg" />
              </div>
              {wa && (
                <a
                  href={wa}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="mt-5 flex w-full items-center justify-center gap-2 rounded-xl bg-[#16A34A] py-3.5 font-bold text-white transition hover:brightness-110"
                >
                  <MessageCircle className="h-5 w-5" /> Tenho interesse
                </a>
              )}
            </div>

            <div className="rounded-2xl border border-slate-200 bg-white p-5">
              <h2 className="mb-3 font-bold">Ficha do imóvel</h2>
              <dl className="grid grid-cols-2 gap-x-4 gap-y-2 text-sm">
                {facts.map(([k, v]) => (
                  <div key={k} className="contents">
                    <dt className="text-slate-500">{k}</dt>
                    <dd className="text-right font-semibold">{v}</dd>
                  </div>
                ))}
              </dl>
            </div>
          </aside>
        </div>
      </main>

      <WhatsappFab tenant={tenant} message={message} />
    </div>
  );
}
