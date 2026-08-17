import { useEffect, useState } from "react";
import { Fingerprint } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { useToast } from "@/hooks/use-toast";
import { useAuth } from "@/hooks/use-auth";
import { isNativeApp } from "@/lib/platform";
import {
  disableBiometricLogin,
  enableBiometricLogin,
  isBiometricAvailable,
  isBiometricLoginEnabled,
  updateBiometricSessionToken,
} from "@/lib/biometric-auth";

const profileCardClass = "border-card-border bg-card/50 backdrop-blur-sm shadow-sm";

export function BiometricSettingsCard() {
  const { token } = useAuth();
  const { toast } = useToast();
  const [available, setAvailable] = useState(false);
  const [enabled, setEnabled] = useState(false);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!isNativeApp()) return;
    void Promise.all([isBiometricAvailable(), isBiometricLoginEnabled()]).then(
      ([isAvailable, isEnabled]) => {
        setAvailable(isAvailable);
        setEnabled(isEnabled);
      },
    );
  }, []);

  useEffect(() => {
    if (!token || !enabled) return;
    void updateBiometricSessionToken(token);
  }, [token, enabled]);

  if (!isNativeApp() || !available) return null;

  const handleToggle = async () => {
    if (!token) return;
    setLoading(true);
    try {
      if (enabled) {
        await disableBiometricLogin();
        setEnabled(false);
        toast({ title: "Login biométrico desativado" });
      } else {
        const ok = await enableBiometricLogin(token);
        if (ok) {
          setEnabled(true);
          toast({
            title: "Login biométrico ativado",
            description: "Use sua biometria na tela de login.",
          });
        }
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <Card className={profileCardClass}>
      <CardHeader className="pb-3">
        <CardTitle className="text-sm font-bold text-foreground flex items-center gap-2">
          <div className="p-1.5 rounded-lg bg-orange-500/10 border border-orange-500/20">
            <Fingerprint className="w-3.5 h-3.5 text-orange-500" />
          </div>
          Login biométrico
        </CardTitle>
        <CardDescription className="text-xs text-muted-foreground">
          Entre no app com impressão digital ou reconhecimento facial do celular.
        </CardDescription>
      </CardHeader>
      <CardContent>
        <Button
          variant="outline"
          size="sm"
          className="h-8 text-xs border-card-border"
          disabled={loading}
          onClick={() => void handleToggle()}
        >
          {enabled ? "Desativar biometria" : "Ativar biometria"}
        </Button>
      </CardContent>
    </Card>
  );
}
