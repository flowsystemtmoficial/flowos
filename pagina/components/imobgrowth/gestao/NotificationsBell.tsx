"use client";

// Sino do cabeçalho.
import { Bell } from "lucide-react";
import Link from "next/link";
import { Fragment } from "react";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { usePendencias } from "./usePendencias";

const LIMIT = 5;

export function NotificationsBell() {
  const { sections, loading } = usePendencias();
  const total = sections.reduce((sum, s) => sum + s.items.length, 0);
  const failed = sections.filter((s) => s.failed);
  const visible = sections.filter((s) => s.items.length > 0);

  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        aria-label={total ? `Notificações: ${total} pendentes` : "Notificações"}
        className="relative ml-auto flex size-9 cursor-pointer items-center justify-center rounded-full border border-border bg-card hover:bg-muted"
      >
        <Bell className="size-4" />
        {total > 0 && (
          <span className="absolute -right-1 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-red-500 px-1 text-[10px] font-bold text-white">
            {total > 99 ? "99+" : total}
          </span>
        )}
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="max-h-[70vh] w-80 max-w-[calc(100vw-2rem)] overflow-y-auto">
        {visible.map((s, i) => (
          <Fragment key={s.label}>
            {i > 0 && <DropdownMenuSeparator />}
            <DropdownMenuLabel>{s.label} ({s.items.length})</DropdownMenuLabel>
            {s.items.slice(0, LIMIT).map((n) => (
              <DropdownMenuItem key={n.key} asChild className="cursor-pointer flex-col items-start gap-0.5">
                <Link href={n.href}>
                  <span className="line-clamp-2 w-full break-words">{n.title}</span>
                  <span className="w-full truncate text-xs text-muted-foreground">{n.detail}</span>
                </Link>
              </DropdownMenuItem>
            ))}
            {s.items.length > LIMIT && (
              <DropdownMenuItem asChild className="cursor-pointer text-xs text-primary">
                <Link href={s.href}>Ver todos</Link>
              </DropdownMenuItem>
            )}
          </Fragment>
        ))}
        {failed.length > 0 && (
          <DropdownMenuLabel className="font-normal text-red-500">Não carregou: {failed.map((s) => s.label).join(", ")}.</DropdownMenuLabel>
        )}
        {total === 0 && failed.length === 0 && (
          <DropdownMenuLabel className="font-normal text-muted-foreground">{loading ? "Carregando…" : "Nada pendente."}</DropdownMenuLabel>
        )}
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
