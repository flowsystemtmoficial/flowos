export function SiteFooter() {
  return (
    <footer className="border-t border-border py-14">
      <div className="mx-auto flex max-w-6xl flex-col gap-6 px-6 text-sm text-muted-foreground sm:flex-row sm:items-end sm:justify-between">
        <div>
          <p className="font-display text-lg uppercase tracking-[0.2em] text-foreground">
            Corvo Negro
          </p>
          <p className="mt-2">Rua das Oficinas, 128 — Fortaleza, CE</p>
          <p>Ter a Sáb · 10h às 20h</p>
        </div>
        <div className="flex gap-6">
          <a href="https://instagram.com" className="transition-colors hover:text-primary">
            Instagram
          </a>
          <a href="https://wa.me/5585900000000" className="transition-colors hover:text-primary">
            WhatsApp
          </a>
        </div>
      </div>
    </footer>
  );
}