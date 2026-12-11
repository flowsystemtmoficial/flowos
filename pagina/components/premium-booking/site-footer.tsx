interface SiteFooterProps {
  organizationName: string;
  businessType: 'barber' | 'tattoo';
}

export function SiteFooter({ organizationName, businessType }: SiteFooterProps) {
  const currentYear = new Date().getFullYear();
  const isBarber = businessType === "barber";

  return (
    <footer className="border-t border-border bg-black py-12">
      <div className="mx-auto max-w-6xl px-6 flex flex-col md:flex-row justify-between items-center gap-6">
        <div className="text-center md:text-left">
          <p className="font-mono text-xs uppercase tracking-widest text-primary font-bold">
            {organizationName}
          </p>
          <p className="text-xs text-muted-foreground mt-2">
            {isBarber 
              ? "Corte, barba e estilo premium. O cuidado que você merece." 
              : "Arte autoral na pele, biossegurança e compromisso com o design."}
          </p>
        </div>
        <div className="text-center md:text-right">
          <p className="text-[10px] font-mono text-muted-foreground uppercase tracking-wider">
            &copy; {currentYear} {organizationName}. Todos os direitos reservados.
          </p>
          <p className="text-[9px] text-muted-foreground/50 mt-1">
            Plano Premium — FlowOS Ecosystem
          </p>
        </div>
      </div>
    </footer>
  );
}
