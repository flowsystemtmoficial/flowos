import { useEffect } from "react";
import { motion } from "framer-motion";
import { ArrowLeft, CreditCard } from "lucide-react";
import { Link, useLocation } from "wouter";
import { Card, CardContent } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { InfinityPaySetupWizard } from "@/components/integrations/InfinityPaySetupWizard";
import { useAuth } from "@/hooks/use-auth";
import { settingsRoutes } from "@/lib/settingsRoutes";

const profileCardClass =
  "bg-card border-card-border rounded-2xl shadow-card card-accent-top overflow-hidden";

export default function InfinityPayIntegracao() {
  const { user } = useAuth();
  const [, setLocation] = useLocation();

  useEffect(() => {
    if (user && user.role !== "admin") {
      setLocation(settingsRoutes.perfil);
    }
  }, [user, setLocation]);

  if (user?.role !== "admin") {
    return null;
  }

  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.35, ease: "easeOut" }}
      className="min-h-full flex flex-col ambient-glow pb-32 md:pb-10"
    >
      <div className="pb-5 w-full space-y-3">
        <Button
          variant="ghost"
          size="sm"
          className="h-8 -ml-2 text-muted-foreground hover:text-foreground"
          asChild
        >
          <Link href={settingsRoutes.integracoes}>
            <ArrowLeft className="w-4 h-4 mr-1.5" />
            Voltar para integrações
          </Link>
        </Button>
        <div className="space-y-3">
          <h1 className="text-2xl font-bold text-foreground flex items-center gap-3">
            <div className="p-2 icon-gradient-orange rounded-xl border border-primary/20 shrink-0">
              <CreditCard className="w-5 h-5 text-primary" />
            </div>
            Infinity Pay
          </h1>
          <p className="text-sm text-muted-foreground max-w-xl">
            Siga os passos abaixo para conectar sua conta e receber Pix nas parcelas de vendas.
          </p>
        </div>
      </div>

      <div className="pb-8 w-full max-w-3xl">
        <Card className={profileCardClass}>
          <CardContent className="pt-6">
            <InfinityPaySetupWizard />
          </CardContent>
        </Card>
      </div>
    </motion.div>
  );
}
