import { FightFlowLogo } from "@/components/FightFlowLogo";
import { Instagram } from "lucide-react";
import {
  MAIN_LANDING_FOOTER_PRODUCT_LINKS,
  MAIN_LANDING_FOOTER_RESOURCE_LINKS,
  scrollToMainLandingSection,
} from "@/lib/mainLandingNav";
import { FIGHTFLOW_SUPPORT_WHATSAPP } from "@/lib/fightflowSupport";
import { getAppFlutterUrl } from "@/lib/appFlutterUrl";

function FooterLink({ href, label }: { href: string; label: string }) {
  const isAnchor = href.startsWith("#");

  if (isAnchor) {
    return (
      <a
        href={href}
        onClick={(e) => {
          e.preventDefault();
          scrollToMainLandingSection(href);
        }}
        className="hover:text-foreground transition-colors"
      >
        {label}
      </a>
    );
  }

  return (
    <a href={href} className="hover:text-foreground transition-colors">
      {label}
    </a>
  );
}

export function Footer() {
  const whatsappHref = FIGHTFLOW_SUPPORT_WHATSAPP
    ? `https://wa.me/${FIGHTFLOW_SUPPORT_WHATSAPP.replace(/\D/g, "")}?text=${encodeURIComponent("Olá! Gostaria de saber mais sobre o FitFlow.")}`
    : null;

  return (
    <footer>
      <div className="mx-auto max-w-7xl px-4 py-12 md:px-8 md:py-16">
        <div className="grid gap-10 md:grid-cols-4">
          <div className="md:col-span-2">
            <a
              href="/"
              onClick={(e) => {
                e.preventDefault();
                scrollToMainLandingSection("#top");
              }}
              className="flex items-center w-fit"
            >
              <FightFlowLogo className="h-14 md:h-16" alt="FitFlow Logo" />
            </a>
            <p className="mt-4 max-w-sm text-sm text-muted-foreground">
              A plataforma completa de gestão para academias de artes marciais. Profissionalize sua
              operação e foque no treino.
            </p>
            <div className="mt-5 flex gap-3">
              <a
                href="https://instagram.com/fightflowtm"
                target="_blank"
                rel="noopener noreferrer"
                className="grid h-9 w-9 place-items-center rounded-lg bg-card text-muted-foreground transition-colors hover:border-primary/50 hover:text-primary"
                aria-label="Instagram"
              >
                <Instagram className="h-4 w-4" />
              </a>
            </div>
          </div>

          <div>
            <h3 className="text-sm font-bold uppercase tracking-wider text-primary">Produto</h3>
            <ul className="mt-4 space-y-2 text-sm text-muted-foreground font-medium">
              {MAIN_LANDING_FOOTER_PRODUCT_LINKS.map((l) => (
                <li key={l.href}>
                  <FooterLink href={l.href} label={l.label} />
                </li>
              ))}
            </ul>
          </div>

          <div>
            <h3 className="text-sm font-bold uppercase tracking-wider text-primary">Recursos</h3>
            <ul className="mt-4 space-y-2 text-sm text-muted-foreground font-medium">
              {MAIN_LANDING_FOOTER_RESOURCE_LINKS.map((l) => (
                <li key={l.href}>
                  <FooterLink href={l.href} label={l.label} />
                </li>
              ))}
              <li>
                <a
                  href={getAppFlutterUrl("/login")}
                  className="hover:text-foreground transition-colors"
                >
                  Entrar no App
                </a>
              </li>
              {whatsappHref && (
                <li>
                  <a
                    href={whatsappHref}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="hover:text-foreground transition-colors"
                  >
                    WhatsApp
                  </a>
                </li>
              )}
              <li>
                <FooterLink href="/privacidade" label="Privacidade" />
              </li>
              <li>
                <FooterLink href="/termos" label="Termos" />
              </li>
            </ul>
          </div>
        </div>

        <div className="mt-12 border-t border-border pt-6 text-center text-xs text-muted-foreground">
          © {new Date().getFullYear()} FitFlow. Feito no modalidades ativas, pra quem vive o
          modalidades ativas.
        </div>
      </div>
    </footer>
  );
}
