import { Flame, Instagram, Youtube, Facebook } from "lucide-react";

interface FooterProps {
  ctName?: string;
  logoUrl?: string;
  socials?: {
    instagram?: string;
    facebook?: string;
    youtube?: string;
  };
}

export function Footer({ ctName, logoUrl, socials }: FooterProps) {
  const name = ctName || "Unidade VANGUARDA";

  const socialLinks = [
    {
      icon: Instagram,
      href: socials?.instagram
        ? `https://instagram.com/${socials.instagram.replace("@", "")}`
        : null,
    },
    {
      icon: Youtube,
      href: socials?.youtube
        ? socials.youtube.startsWith("http")
          ? socials.youtube
          : `https://youtube.com/${socials.youtube.startsWith("@") ? socials.youtube : `@${socials.youtube}`}`
        : null,
    },
    {
      icon: Facebook,
      href: socials?.facebook
        ? socials.facebook.startsWith("http")
          ? socials.facebook
          : `https://facebook.com/${socials.facebook}`
        : null,
    },
  ].filter((link) => link.href !== null);

  return (
    <footer className="border-t border-border/60 py-10">
      <div className="container mx-auto px-6 flex flex-col md:flex-row items-center justify-between gap-6">
        <div className="flex items-center gap-2">
          {logoUrl ? (
            <img src={logoUrl} alt={name} className="h-8 w-auto object-contain" />
          ) : (
            <span className="grid place-items-center w-8 h-8 rounded-md bg-linear-to-br from-primary to-(--gold-glow) text-primary-foreground">
              <Flame className="w-4 h-4" />
            </span>
          )}
          <span className="font-display text-lg tracking-wider uppercase">{name}</span>
        </div>

        <div className="flex gap-4">
          {socialLinks.map((link, i) => (
            <a
              key={i}
              href={link.href!}
              target="_blank"
              rel="noopener noreferrer"
              className="text-muted-foreground hover:text-primary transition-colors"
            >
              <link.icon className="w-5 h-5" />
            </a>
          ))}
        </div>

        <p className="text-xs uppercase tracking-widest text-muted-foreground">
          © {new Date().getFullYear()} {name}. Todos os direitos reservados.
        </p>
      </div>
    </footer>
  );
}
