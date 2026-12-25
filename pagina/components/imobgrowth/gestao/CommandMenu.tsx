"use client";

// Busca de telas (Ctrl/Cmd+K).
import { Star } from "lucide-react";
import { useRouter } from "next/navigation";
import { useEffect } from "react";
import { Command, CommandEmpty, CommandGroup, CommandInput, CommandItem, CommandList, CommandShortcut } from "@/components/ui/command";
import { Dialog, DialogContent, DialogTitle } from "@/components/ui/dialog";
import { SCREENS, ZONES, type Screen } from "./menu";

const plain = (text: string) => text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();

/** Todas as palavras digitadas no grupo ou no nome da tela, sem ligar para acento. */
const matches = (_value: string, search: string, keywords?: string[]) => {
  const text = plain((keywords ?? []).join(" "));
  return plain(search).split(/\s+/).every((word) => text.includes(word)) ? 1 : 0;
};

type Props = { open: boolean; onOpenChange: (open: boolean) => void; favorites: string[] };

export function CommandMenu({ open, onOpenChange, favorites }: Props) {
  const router = useRouter();

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key?.toLowerCase() === "k") {
        e.preventDefault();
        onOpenChange(!open);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open, onOpenChange]);

  const pinned = SCREENS.filter((s) => favorites.includes(s.href));
  const groups = new Map<string, Screen[]>();
  for (const s of SCREENS) {
    if (favorites.includes(s.href)) continue;
    const group = s.group ?? "Geral";
    groups.set(group, [...(groups.get(group) ?? []), s]);
  }

  const item = (s: Screen, favorite = false) => (
    <CommandItem
      key={s.href}
      value={s.href}
      keywords={[s.group ?? "", s.label]}
      className="cursor-pointer py-2"
      onSelect={() => {
        onOpenChange(false);
        router.push(s.href);
      }}
    >
      <s.icon className={s.zone ? ZONES[s.zone].text : "text-primary"} />
      <span className="truncate">
        {s.group && <span className="text-muted-foreground">{s.group} › </span>}
        {s.label}
      </span>
      {favorite && <CommandShortcut><Star className="fill-amber-400 text-amber-400" /></CommandShortcut>}
    </CommandItem>
  );

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent aria-describedby={undefined} className="max-w-xl gap-0 overflow-hidden p-0 [&>button]:hidden">
        <DialogTitle className="sr-only">Buscar tela</DialogTitle>
        <Command filter={matches}>
          <CommandInput placeholder="Para onde vamos?" className="h-12" />
          <CommandList className="max-h-[min(420px,60vh)]">
            <CommandEmpty>Nenhuma tela encontrada.</CommandEmpty>
            {pinned.length > 0 && <CommandGroup heading="Favoritos">{pinned.map((s) => item(s, true))}</CommandGroup>}
            {[...groups].map(([group, screens]) => <CommandGroup key={group} heading={group}>{screens.map((s) => item(s))}</CommandGroup>)}
          </CommandList>
        </Command>
      </DialogContent>
    </Dialog>
  );
}
