import { notFound } from "next/navigation";
import { prisma } from "../../lib/db";
import { barberPool, guardianPool } from "../../lib/db_external";
import React from "react";

// Componentes Premium
import { Hero } from "@/components/premium-booking/hero";
import { ProfessionalsSection } from "@/components/premium-booking/professionals-section";
import { GallerySection } from "@/components/premium-booking/gallery-section";
import { BookingForm } from "@/components/premium-booking/booking-form";
import { SiteFooter } from "@/components/premium-booking/site-footer";

// Efeitos Visuais Premium
import { LenisProvider } from "@/components/ui/lenis-provider";
import { AuroraBackground } from "@/components/ui/aurora-background";
import { TracingBeam } from "@/components/ui/tracing-beam";

interface BarberOrganization {
  id: string;
  name: string;
  slug: string;
  businessType: 'barber' | 'tattoo';
}

interface BarberProfessional {
  id: string;
  name: string;
  role: string;
  photo_url: string | null;
}

interface BarberService {
  id: string;
  name: string;
  description: string;
  priceCents: number;
  durationMinutes: number;
}

export default async function OrganizationPage({
  params,
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;

  // 1. Tentar buscar a organização no banco do BarberFlow (Agenda OS)
  let orgBarber: BarberOrganization | null = null;
  let isPremium = false;
  let professionals: BarberProfessional[] = [];
  let services: BarberService[] = [];
  let isDemoMode = false;

  try {
    const orgRes = await barberPool.query(
      `SELECT id, name, slug, business_type as "businessType" FROM organizations WHERE slug = $1 LIMIT 1`,
      [slug]
    );

    if (orgRes.rows.length > 0) {
      const row = orgRes.rows[0];
      orgBarber = {
        id: row.id,
        name: row.name,
        slug: row.slug,
        businessType: row.businessType === "tattoo" ? "tattoo" : "barber",
      };

      // 2. Buscar os emails dos usuários associados a essa organização para validar premium
      const userRes = await barberPool.query(
        `SELECT email FROM users WHERE organization_id = $1`,
        [orgBarber.id]
      );
      const emails = userRes.rows.map((u) => u.email);

      if (emails.length > 0) {
        // Buscar se algum desses e-mails possui assinatura premium ativa no db_guardian
        const clientRes = await guardianPool.query(
          `SELECT id FROM gt_clients WHERE email = ANY($1) LIMIT 1`,
          [emails]
        );

        if (clientRes.rows.length > 0) {
          const clientId = clientRes.rows[0].id;
          const subRes = await guardianPool.query(
            `SELECT id FROM gt_subscriptions WHERE client_id = $1 AND status = 'active' AND plan = 'Premium' LIMIT 1`,
            [clientId]
          );
          if (subRes.rows.length > 0) {
            isPremium = true;
          }
        }
      }

      // Se for premium, busca profissionais e serviços
      if (isPremium) {
        const profsRes = await barberPool.query(
          `SELECT id, name, role, photo_url FROM members WHERE organization_id = $1 ORDER BY name ASC`,
          [orgBarber.id]
        );
        professionals = profsRes.rows;

        const servsRes = await barberPool.query(
          `SELECT id, name, description, price_cents as "priceCents", duration_minutes as "durationMinutes" FROM services WHERE organization_id = $1 AND active = true ORDER BY name ASC`,
          [orgBarber.id]
        );
        services = servsRes.rows;
      }
    }
  } catch (error) {
    console.warn(
      "[Next.js] Conexão com banco de dados indisponível (Rede Corporativa). Ativando Modo de Demonstração Local."
    );
    isDemoMode = true;
  }

  // Se a conexão falhou, ativamos o modo demo com dados mockados de alta fidelidade
  if (isDemoMode) {
    isPremium = true;
    const isTattooSlug =
      slug.includes("tattoo") ||
      slug.includes("tatuagem") ||
      slug.includes("corvo") ||
      slug.includes("studio") ||
      slug.includes("estudio");

    orgBarber = {
      id: "demo-org-id",
      name: isTattooSlug ? "Corvo Negro Estúdio" : "Navalha Barber Studio",
      slug: slug,
      businessType: isTattooSlug ? "tattoo" : "barber",
    };

    professionals = isTattooSlug
      ? [
          { id: "rafa", name: "Rafa Corvo", role: "Blackwork / Geométrico", photo_url: "/assets/tatuagem/artist-1.jpg" },
          { id: "nina", name: "Nina Vega", role: "Fine line / Botânico", photo_url: "/assets/tatuagem/artist-2.jpg" },
          { id: "boris", name: "Boris Kane", role: "Old school / Realismo P&B", photo_url: "/assets/tatuagem/artist-3.jpg" },
        ]
      : [
          { id: "enzo", name: "Enzo Cavalcanti", role: "Master Barber", photo_url: "/assets/barbearia/barber-1.jpg" },
          { id: "victor", name: "Victor Hugo", role: "Fade Specialist", photo_url: "/assets/barbearia/barber-2.jpg" },
          { id: "sofia", name: "Sofia Martins", role: "Visagista & Stylist", photo_url: "/assets/barbearia/barber-3.jpg" },
        ];

    services = isTattooSlug
      ? [
          { id: "s1", name: "Tatuagem Blackwork", description: "Composições simétricas e linhas marcantes.", priceCents: 35000, durationMinutes: 120 },
          { id: "s2", name: "Tatuagem Fine Line", description: "Traço fino, delicado e de alta precisão.", priceCents: 20000, durationMinutes: 60 },
          { id: "s3", name: "Tatuagem Old School", description: "Estilo clássico americano com cores sólidas.", priceCents: 40000, durationMinutes: 90 },
        ]
      : [
          { id: "s1", name: "Corte Premium", description: "Corte personalizado com lavagem premium e finalização com pomada modeladora.", priceCents: 9000, durationMinutes: 45 },
          { id: "s2", name: "Barba Toalha Quente", description: "Barba clássica feita à navalha clássica, espuma aquecida e toalha aromática.", priceCents: 7000, durationMinutes: 30 },
          { id: "s3", name: "Corte & Barba VIP", description: "Corte Premium + Barba na Toalha Quente + Massagem capilar relaxante.", priceCents: 15000, durationMinutes: 80 },
        ];
  }

  // 3. Fallback para GrillFlow se não for do BarberFlow
  if (!orgBarber) {
    let orgGrill = null;
    try {
      orgGrill = await prisma.organization.findUnique({
        where: { slug },
      });
    } catch (e) {
      console.error("[Next.js] Erro ao conectar ao banco db_grillflow:", e);
    }

    if (!orgGrill) {
      return notFound();
    }

    // Exibe layout simples do GrillFlow
    const config = {
      primaryColor: "#00F0FF",
      shopName: orgGrill.name,
      welcomeText: `Bem-vindo ao ${orgGrill.name}! Faça seus pedidos aqui.`,
    };

    return (
      <div className="min-h-screen bg-gray-900 text-white flex flex-col items-center justify-center relative p-6">
        <div className="bg-gray-800 p-10 rounded-2xl shadow-xl max-w-md w-full text-center border border-gray-700">
          <h1 className="text-4xl font-extrabold mb-2" style={{ color: config.primaryColor }}>
            {config.shopName}
          </h1>
          <p className="text-gray-400 text-lg mb-8">{config.welcomeText}</p>
          <button className="w-full py-4 rounded-xl font-bold text-gray-900 bg-cyan-400 hover:bg-cyan-300 transition-colors shadow-lg shadow-cyan-400/20">
            Acessar Cardápio
          </button>
          <p className="text-sm text-gray-500 mt-6">
            Página da organização: <span className="font-semibold">{slug}</span>
          </p>
        </div>
      </div>
    );
  }

  // 4. Se for organização do BarberFlow mas NÃO for premium
  if (!isPremium) {
    return (
      <div className="min-h-screen bg-gray-950 text-white flex flex-col items-center justify-center relative p-6">
        <div className="bg-gray-900 p-10 rounded-2xl shadow-2xl max-w-md w-full text-center border border-gray-800">
          <div className="w-16 h-16 bg-yellow-500/10 border border-yellow-500/30 rounded-full flex items-center justify-center mx-auto mb-6">
            <span className="text-2xl text-yellow-500">⭐</span>
          </div>
          <h1 className="text-2xl font-bold mb-4 text-white uppercase tracking-wider">
            {orgBarber.name}
          </h1>
          <p className="text-gray-400 text-sm mb-8 leading-relaxed">
            Esta barbearia/estúdio ainda não possui o **Plano Premium** ativo para habilitar a página de agendamentos online para clientes externos.
          </p>
          <div className="p-4 bg-black/30 rounded-lg text-xs text-muted-foreground text-left font-mono">
            Dica para o administrador:
            <br />
            Acesse seu painel financeiro no app e faça o upgrade para o Plano Premium.
          </div>
        </div>
      </div>
    );
  }

  // 5. Se for premium, renderiza o layout sofisticado adaptado
  const isBarber = orgBarber.businessType === "barber";

  // Variáveis CSS inline injetando os tokens de tema no DOM local
  const dynamicStyles = {
    "--primary": isBarber ? "oklch(0.65 0.25 280.0)" : "oklch(0.505 0.212 27.3)",
    "--primary-glow": isBarber ? "oklch(0.75 0.22 280.0)" : "oklch(0.62 0.225 27.3)",
    "--background": "oklch(0.145 0 0)",
    "--foreground": "oklch(0.925 0 0)",
    "--card": "oklch(0.185 0 0)",
    "--card-foreground": "oklch(0.925 0 0)",
    "--popover": "oklch(0.185 0 0)",
    "--popover-foreground": "oklch(0.925 0 0)",
    "--secondary": "oklch(0.225 0 0)",
    "--secondary-foreground": "oklch(0.925 0 0)",
    "--muted": "oklch(0.225 0 0)",
    "--muted-foreground": "oklch(0.66 0 0)",
    "--accent": isBarber ? "oklch(0.25 0.05 280.0)" : "oklch(0.26 0.03 27.3)",
    "--accent-foreground": "oklch(0.95 0 0)",
    "--destructive": "oklch(0.62 0.225 27.3)",
    "--destructive-foreground": "oklch(0.98 0 0)",
    "--border": "oklch(1 0 0 / 12%)",
    "--input": "oklch(1 0 0 / 16%)",
    "--ring": isBarber ? "oklch(0.65 0.25 280.0)" : "oklch(0.505 0.212 27.3)",
    "--font-display": "Oswald, sans-serif",
    "--font-body": "Inter, sans-serif",
    "--shadow-blood": `0 12px 40px -12px color-mix(in oklab, ${isBarber ? "oklch(0.65 0.25 280.0)" : "oklch(0.505 0.212 27.3)"} 60%, transparent)`
  } as React.CSSProperties;

  return (
    <LenisProvider>
      <div style={dynamicStyles} className="premium-page min-h-screen bg-background text-foreground font-sans relative antialiased">
        {/* Carrega fontes elegantes do Google Fonts */}
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&family=Oswald:wght@400;600;700&display=swap" rel="stylesheet" />

        {/* Estilos específicos que sobrescrevem o global do Next para esta página */}
        <style dangerouslySetInnerHTML={{ __html: `
          :root {
            --primary: ${isBarber ? "oklch(0.65 0.25 280.0)" : "oklch(0.505 0.212 27.3)"};
            --primary-glow: ${isBarber ? "oklch(0.75 0.22 280.0)" : "oklch(0.62 0.225 27.3)"};
            --background: oklch(0.145 0 0);
            --foreground: oklch(0.925 0 0);
            --border: oklch(1 0 0 / 12%);
            --card: oklch(0.185 0 0);
            --input: oklch(1 0 0 / 16%);
          }
          
          /* Forçar cores do background e texto na página premium */
          body, html, .premium-page {
            background-color: oklch(0.145 0 0) !important;
            color: oklch(0.925 0 0) !important;
            font-family: Inter, system-ui, sans-serif !important;
          }

          /* Fontes display para títulos */
          h1, h2, h3, h4 {
            font-family: Oswald, sans-serif !important;
            text-transform: uppercase;
            letter-spacing: 0.02em;
          }

          /* Cantos brutalistas retos do template */
          .premium-page, 
          .premium-page * {
            border-radius: 0.125rem !important;
          }

          /* Forçar card e border */
          .premium-page .bg-card {
            background-color: oklch(0.185 0 0) !important;
          }
          .premium-page .border-border,
          .premium-page .border {
            border-color: oklch(1 0 0 / 12%) !important;
          }
          .premium-page .text-muted-foreground {
            color: oklch(0.66 0 0) !important;
          }

          /* Calendário */
          .premium-page [data-slot="calendar"] {
            background-color: oklch(0.185 0 0) !important;
            border-color: oklch(1 0 0 / 12%) !important;
            color: oklch(0.925 0 0) !important;
          }

          /* Botão principal do Hero e botões de ação */
          .premium-page .bg-primary {
            background-color: var(--primary) !important;
            color: oklch(0.98 0 0) !important;
          }
          .premium-page .text-primary {
            color: var(--primary) !important;
          }
        `}} />

        {isDemoMode && (
          <div className="bg-yellow-500 text-black text-center text-xs py-1 font-mono font-bold z-50 relative">
            ⚠️ Modo Demonstração Local Ativo (Conexão de Banco Mapeada para Fallback)
          </div>
        )}

        <AuroraBackground>
          <main className="min-h-screen">
            <TracingBeam>
              <Hero organizationName={orgBarber.name} businessType={orgBarber.businessType} />
              
              <ProfessionalsSection 
                professionals={professionals} 
                businessType={orgBarber.businessType} 
              />
              
              <GallerySection businessType={orgBarber.businessType} />
              
              <BookingForm 
                organizationId={orgBarber.id}
                services={services}
                professionals={professionals}
                businessType={orgBarber.businessType}
              />
              
              <SiteFooter organizationName={orgBarber.name} businessType={orgBarber.businessType} />
            </TracingBeam>
          </main>
        </AuroraBackground>
      </div>
    </LenisProvider>
  );
}
