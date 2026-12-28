"use client";

// Herói "Manifesto": a frase que resume a marca, o selo com a força da ficha e os traços.
import { Copy, Fingerprint, Pencil } from "lucide-react";
import { motion } from "motion/react";
import { toast } from "sonner";
import { str, type Obj } from "@/lib/gestao/mapping";
import { Btn, Card, copy } from "@/components/imobgrowth/app/ui";
import { brandbook, labelOf, strength, traits, type Edit } from "./model";
import { Blank } from "./parts";

export function Hero({ brand, logo, color, onEdit }: { brand: Obj; logo: string; color: string; onEdit: Edit }) {
  const { percent, missing } = strength(brand, logo);
  const name = str(brand.name) || "Sem nome";
  const master = str(brand.master_message);

  return (
    <Card className="relative overflow-hidden p-6 md:p-12">
      <div aria-hidden className="pointer-events-none absolute inset-0"
        style={{ background: `radial-gradient(70% 90% at 50% 0%, ${color}40, transparent 70%)` }} />
      <div aria-hidden className="pointer-events-none absolute inset-x-0 top-0 h-1" style={{ background: color }} />
      <div className="relative space-y-6 text-center">
        <span className="flex items-center justify-center gap-2 text-xs font-bold uppercase tracking-[0.3em] text-primary">
          <Fingerprint className="size-4" /> Sala da Marca
        </span>

        <Seal logo={logo} name={name} percent={percent} color={color} />

        <div>
          <h2 className="text-3xl font-black tracking-tight md:text-4xl">{name}</h2>
          <p className="mt-1 text-xs font-bold text-muted-foreground" title={missing.map(labelOf).join(", ")}>
            Força da marca: <span className="text-primary">{percent}%</span>
          </p>
        </div>

        {master ? (
          <motion.blockquote initial={{ opacity: 0, y: 12 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.5 }}
            className="mx-auto max-w-4xl text-balance text-2xl font-black leading-tight tracking-tight md:text-5xl">
            “{master}”
          </motion.blockquote>
        ) : <Blank field="master_message" onEdit={onEdit} className="mx-auto max-w-xl" />}

        <ul className="flex flex-wrap justify-center gap-2">
          {traits(brand.personality).map((t, i) => (
            <li key={i} className="rounded-full border border-primary/40 bg-primary/10 px-4 py-1.5 text-sm font-bold">{t.title}</li>
          ))}
        </ul>

        <div className="flex flex-wrap justify-center gap-2">
          {!!missing.length && (
            <Btn onClick={() => onEdit(missing)}>Completar {missing.length === 1 ? "o que falta" : `os ${missing.length} campos que faltam`}</Btn>
          )}
          <Btn variant="ghost" onClick={() => onEdit()}><Pencil className="size-4" /> Editar</Btn>
          <Btn variant="ghost" onClick={() => void copy(`# ${name}\n\n${brandbook(brand)}`, (m) => toast.success(m))}>
            <Copy className="size-4" /> Copiar brandbook
          </Btn>
        </div>
      </div>
    </Card>
  );
}

/** Logo dentro do anel de completude. */
function Seal({ logo, name, percent, color }: { logo: string; name: string; percent: number; color: string }) {
  return (
    <div className="relative mx-auto grid size-36 place-items-center md:size-44">
      <svg aria-hidden viewBox="0 0 100 100" className="absolute inset-0 -rotate-90" style={{ color }}>
        <circle cx="50" cy="50" r="47" fill="none" stroke="currentColor" strokeWidth="3" className="opacity-20" />
        <motion.circle cx="50" cy="50" r="47" fill="none" stroke="currentColor" strokeWidth="3" strokeLinecap="round"
          initial={{ pathLength: 0 }} animate={{ pathLength: percent / 100 }} transition={{ duration: 1 }} />
      </svg>
      <div className="grid size-[82%] place-items-center overflow-hidden rounded-full border border-border bg-background">
        {logo
          // eslint-disable-next-line @next/next/no-img-element
          ? <img src={logo} alt={`Logo ${name}`} className="size-3/5 object-contain" />
          : <span className="text-5xl font-black" style={{ color }}>{name.charAt(0).toUpperCase()}</span>}
      </div>
    </div>
  );
}
