"use client";

// Cabeçalho do Suporte: chamados dos clientes e erros dos apps na mesma tela.
import Link from "next/link";
import { usePathname } from "next/navigation";
import { cn } from "@/lib/utils";
import { usePendencias } from "./usePendencias";

const TABS = [
  { href: "/gestao/suporte", label: "Chamados" },
  { href: "/gestao/suporte/erros", label: "Erros" },
];

export function SupportTabs() {
  const pathname = usePathname();
  const { sections } = usePendencias();

  return (
    <div className="mx-auto w-full max-w-7xl space-y-3 px-4 pt-4 md:px-6 md:pt-6">
      <h1 className="text-2xl font-bold tracking-tight">Suporte</h1>
      <nav className="flex gap-4 border-b border-border">
        {TABS.map(({ href, label }) => {
          const active = pathname === href;
          const count = sections.find((s) => s.href === href)?.items.length ?? 0;
          return (
            <Link
              key={href}
              href={href}
              aria-current={active ? "page" : undefined}
              className={cn(
                "-mb-px flex items-center gap-1.5 border-b-2 px-1 pb-2 text-sm font-semibold",
                active ? "border-primary" : "border-transparent text-muted-foreground hover:text-foreground",
              )}
            >
              {label}
              {count > 0 && <span className="rounded-full bg-muted px-1.5 text-xs tabular-nums">{count}</span>}
            </Link>
          );
        })}
      </nav>
    </div>
  );
}
