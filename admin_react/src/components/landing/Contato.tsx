import { MapPin, Phone, Mail, Clock, Instagram, Youtube, Facebook } from "lucide-react";

interface ContatoProps {
  data?: {
    address?: string;
    phone?: string;
    email?: string;
    schedule?: string;
    instagram?: string;
    facebook?: string;
    youtube?: string;
    googleMapsUrl?: string;
  };
}

export function Contato({ data }: ContatoProps) {
  const address = data?.address || "Av. dos Lutadores, 1234 — Vila Combate, São Paulo · SP";
  const phone = data?.phone || "(11) 99999-1234";
  const email = data?.email || "contato@ctvanguarda.com.br";

  const socialLinks = [
    {
      icon: Instagram,
      href: data?.instagram ? `https://instagram.com/${data.instagram.replace("@", "")}` : null,
    },
    {
      icon: Youtube,
      href: data?.youtube
        ? data.youtube.startsWith("http")
          ? data.youtube
          : `https://youtube.com/${data.youtube.startsWith("@") ? data.youtube : `@${data.youtube}`}`
        : null,
    },
    {
      icon: Facebook,
      href: data?.facebook
        ? data.facebook.startsWith("http")
          ? data.facebook
          : `https://facebook.com/${data.facebook}`
        : null,
    },
  ].filter((link) => link.href !== null);

  return (
    <section id="contato" className="relative py-24 lg:py-32 bg-card/40">
      <div className="container mx-auto px-6 grid lg:grid-cols-2 gap-12 items-start">
        <div>
          <span className="text-xs uppercase tracking-[0.3em] text-primary">Contato</span>
          <h2 className="font-display text-5xl lg:text-7xl mt-3 uppercase leading-none">
            Venha nos <span className="text-gradient-gold">conhecer.</span>
          </h2>

          <div className="mt-10 space-y-6">
            {[
              { icon: MapPin, t: "Endereço", d: address },
              { icon: Phone, t: "Telefone", d: phone },
              { icon: Mail, t: "E-mail", d: email },
            ].map((it) => (
              <div key={it.t} className="flex items-start gap-4">
                <span className="grid place-items-center w-11 h-11 rounded-lg bg-primary/10 text-primary border border-primary/20 shrink-0">
                  <it.icon className="w-5 h-5" />
                </span>
                <div>
                  <div className="text-xs uppercase tracking-widest text-muted-foreground">
                    {it.t}
                  </div>
                  <div className="mt-1 text-foreground">{it.d}</div>
                </div>
              </div>
            ))}
          </div>

          <div className="mt-10 flex gap-3">
            {socialLinks.map((item, i) => (
              <a
                key={i}
                href={item.href || "#"}
                target="_blank"
                rel="noopener noreferrer"
                aria-label="Rede social"
                className="grid place-items-center w-11 h-11 rounded-lg border border-border hover:border-primary hover:text-primary transition"
              >
                <item.icon className="w-5 h-5" />
              </a>
            ))}
          </div>
        </div>

        <div className="aspect-[4/3] lg:aspect-auto lg:h-[520px] rounded-2xl overflow-hidden border border-border/60 shadow-elegant">
          <iframe
            title="Localização do Unidade"
            src={
              data?.googleMapsUrl ||
              "https://www.openstreetmap.org/export/embed.html?bbox=-46.66%2C-23.57%2C-46.62%2C-23.55&amp;layer=mapnik"
            }
            className="w-full h-full grayscale contrast-125"
            loading="lazy"
          />
        </div>
      </div>
    </section>
  );
}
