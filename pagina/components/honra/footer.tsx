import { Facebook, Instagram, Youtube } from "lucide-react";
import { scrollToId } from "@/lib/lenis";

const NAV = [
  { label: "Modalidades", id: "modalidades" },
  { label: "O CT", id: "sobre" },
  { label: "Equipe", id: "equipe" },
  { label: "Horários", id: "horarios" },
  { label: "Contato", id: "contato" },
];

const SOCIALS = [
  { icon: Instagram, label: "Instagram do HONRA CT" },
  { icon: Youtube, label: "YouTube do HONRA CT" },
  { icon: Facebook, label: "Facebook do HONRA CT" },
];

export function Footer() {
  return (
    <footer className="border-t border-border bg-secondary/30">
      <div className="mx-auto grid max-w-7xl gap-12 px-5 py-16 md:grid-cols-3 md:px-8">
        <div>
          <p className="font-display text-3xl tracking-widest uppercase">
            <span className="text-foreground">Honra</span>{" "}
            <span className="text-primary">CT</span>
          </p>
          <p className="mt-4 max-w-xs text-sm leading-relaxed text-muted-foreground">
            Centro de treinamento de artes marciais em Fortaleza. Disciplina,
            suor e honra desde 2009.
          </p>
        </div>

        <div>
          <p className="text-xs font-semibold tracking-[0.3em] text-foreground uppercase">
            Navegação
          </p>
          <ul className="mt-5 space-y-3">
            {NAV.map((item) => (
              <li key={item.id}>
                <button
                  onClick={() => scrollToId(item.id)}
                  className="text-sm text-muted-foreground transition-colors duration-300 hover:text-primary"
                >
                  {item.label}
                </button>
              </li>
            ))}
          </ul>
        </div>

        <div>
          <p className="text-xs font-semibold tracking-[0.3em] text-foreground uppercase">
            Siga o CT
          </p>
          <div className="mt-5 flex gap-3">
            {SOCIALS.map((social) => (
              <a
                key={social.label}
                href="#contato"
                onClick={(e) => {
                  e.preventDefault();
                  scrollToId("contato");
                }}
                aria-label={social.label}
                className="flex h-11 w-11 items-center justify-center rounded-full border border-border text-muted-foreground transition-all duration-300 hover:border-primary hover:text-primary hover:glow-primary"
              >
                <social.icon className="h-4.5 w-4.5" />
              </a>
            ))}
          </div>
          <p className="mt-6 text-sm text-muted-foreground">
            Av. Bezerra de Menezes, 2450
            <br />
            Fortaleza — Ceará
          </p>
        </div>
      </div>

      <div className="border-t border-border">
        <div className="mx-auto flex max-w-7xl flex-wrap items-center justify-between gap-3 px-5 py-6 md:px-8">
          <p className="text-xs text-muted-foreground">
            © 2026 HONRA CT. Todos os direitos reservados.
          </p>
          <p className="text-xs tracking-[0.2em] text-muted-foreground uppercase">
            Forjado com disciplina em Fortaleza <span className="text-primary">• 武 •</span>
          </p>
        </div>
      </div>
    </footer>
  );
}
