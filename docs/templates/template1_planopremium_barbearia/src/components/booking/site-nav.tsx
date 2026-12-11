export function SiteNav() {
  return (
    <header className="fixed inset-x-0 top-0 z-50 border-b border-border/60 bg-background/80 backdrop-blur-xl">
      <nav className="mx-auto flex max-w-6xl items-center justify-between px-6 py-4">
        <a href="#topo" className="font-display text-lg tracking-[0.3em] text-primary uppercase">
          Navalha
        </a>
        <a
          href="#agendar"
          className="rounded-sm border border-primary/40 px-4 py-2 text-xs font-semibold tracking-[0.2em] text-primary uppercase transition-colors hover:bg-primary hover:text-primary-foreground"
        >
          Agendar
        </a>
      </nav>
    </header>
  );
}