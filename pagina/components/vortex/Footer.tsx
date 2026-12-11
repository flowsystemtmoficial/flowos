export function Footer() {
  return (
    <footer
      id="horarios"
      className="flex flex-col items-center justify-between gap-6 border-t border-border px-6 py-12 text-[10px] uppercase tracking-widest text-muted-foreground md:flex-row md:px-8"
    >
      <div>© 2026 Vortex Lab Academia. Todos os direitos reservados.</div>
      <div className="flex gap-8">
        <span>Seg a Sex 05h — 23h</span>
        <a href="#topo" className="transition-colors hover:text-foreground">
          Instagram
        </a>
      </div>
    </footer>
  );
}
