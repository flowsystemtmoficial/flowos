import { motion } from "framer-motion";
import { ChevronLeft } from "lucide-react";
import { useEffect } from "react";
import { Link } from "wouter";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import type { LegalSection } from "@/content/legal/types";
import { LEGAL_SUPPORT_EMAIL } from "@/content/legal/types";

type LegalDocumentPageProps = {
  title: string;
  icon: React.ReactNode;
  lastUpdated: string;
  sections: LegalSection[];
  footerNote: string;
  relatedLink?: { href: string; label: string };
};

export function LegalDocumentPage({
  title,
  icon,
  lastUpdated,
  sections,
  footerNote,
  relatedLink,
}: LegalDocumentPageProps) {
  useEffect(() => {
    const hash = window.location.hash.replace(/^#/, "");
    if (!hash) return;

    const scrollToSection = () => {
      const element = document.getElementById(hash);
      if (element) {
        element.scrollIntoView({ behavior: "smooth", block: "start" });
      }
    };

    const frame = window.requestAnimationFrame(scrollToSection);
    return () => window.cancelAnimationFrame(frame);
  }, []);

  return (
    <div className="min-h-screen bg-[#050505] py-12 px-4">
      <motion.div
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        className="max-w-3xl mx-auto"
      >
        <Button
          variant="ghost"
          asChild
          className="mb-8 text-muted-foreground hover:text-white transition-colors"
        >
          <Link href="/">
            <ChevronLeft className="w-4 h-4 mr-2" /> Voltar para o site
          </Link>
        </Button>

        <div className="mb-12 text-center">
          <div className="w-16 h-16 bg-orange-500/10 rounded-2xl flex items-center justify-center mx-auto mb-6 border border-orange-500/20">
            {icon}
          </div>
          <h1 className="text-4xl font-black text-white mb-4 uppercase italic tracking-tighter">
            {title}
          </h1>
          <p className="text-muted-foreground">Última atualização: {lastUpdated}</p>
        </div>

        <div className="space-y-6">
          {sections.map((section, index) => (
            <motion.div
              key={section.id}
              initial={{ opacity: 0, x: -20 }}
              animate={{ opacity: 1, x: 0 }}
              transition={{ delay: Math.min(index * 0.05, 0.5) }}
            >
              <Card
                id={section.id}
                className="bg-[#0F0F0F] border-white/5 overflow-hidden scroll-mt-24"
              >
                <CardContent className="p-6">
                  <h2 className="text-lg font-bold text-white uppercase tracking-tight mb-4">
                    {section.title}
                  </h2>
                  <div className="space-y-3 text-muted-foreground leading-relaxed text-sm">
                    {section.paragraphs.map((paragraph, pIndex) => (
                      <p key={pIndex}>{paragraph}</p>
                    ))}
                    {section.bullets && section.bullets.length > 0 && (
                      <ul className="list-disc pl-5 space-y-2">
                        {section.bullets.map((item, bIndex) => (
                          <li key={bIndex}>{item}</li>
                        ))}
                      </ul>
                    )}
                  </div>
                </CardContent>
              </Card>
            </motion.div>
          ))}
        </div>

        <div className="mt-12 p-8 rounded-3xl bg-orange-500/5 border border-orange-500/10 text-center space-y-4">
          <p className="text-sm text-muted-foreground leading-relaxed">{footerNote}</p>
          <p className="text-sm text-muted-foreground leading-relaxed">
            Contato:{" "}
            <a
              href={`mailto:${LEGAL_SUPPORT_EMAIL}`}
              className="text-orange-500 hover:underline font-medium"
            >
              {LEGAL_SUPPORT_EMAIL}
            </a>
          </p>
          {relatedLink && (
            <p className="text-sm">
              <Link href={relatedLink.href} className="text-orange-500 hover:underline font-medium">
                {relatedLink.label}
              </Link>
            </p>
          )}
        </div>
      </motion.div>
    </div>
  );
}
