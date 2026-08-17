import { lazy, Suspense, useMemo } from "react";
import { Redirect, useLocation, useSearch } from "wouter";
import { AlertCircle } from "lucide-react";
import { useAuth } from "@/hooks/use-auth";
import { isNativeApp } from "@/lib/platform";
import { useMobileCtContext } from "@/providers/MobileCtProvider";
import { PageLoader } from "@/router/PageLoader";
import { Button } from "@/components/ui/button";

const MobileCtPicker = lazy(() => import("@/pages/MobileCtPicker"));

const CT_PICKER_PATH = "/selecionar-academia";

const PUBLIC_NATIVE_PATHS = new Set([
  CT_PICKER_PATH,
  "/bem-vindo",
  "/login",
  "/forgot-password",
  "/primeiro-acesso",
  "/termos",
  "/privacidade",
  "/autoatendimento",
  "/cadastrar",
]);

function getPathname(location: string): string {
  return location.split("?")[0] ?? location;
}

type NativeCtGateProps = {
  children: React.ReactNode;
};

function CtResolutionFailedScreen({ onLogout }: { onLogout: () => void }) {
  return (
    <div className="flex min-h-screen flex-col items-center justify-center bg-[#050505] px-6 py-10 text-center">
      <div className="mb-4 flex h-16 w-16 items-center justify-center rounded-full bg-red-500/10">
        <AlertCircle className="h-8 w-8 text-red-500" />
      </div>
      <h1 className="text-xl font-bold text-white">Conta sem academia</h1>
      <p className="mt-2 max-w-sm text-sm text-white/60">
        Sua conta não está vinculada a uma academia. Entre em contato com o suporte ou faça login
        com outra conta.
      </p>
      <Button className="mt-6 w-full max-w-xs" onClick={onLogout}>
        Sair e tentar novamente
      </Button>
    </div>
  );
}

export function NativeCtGate({ children }: NativeCtGateProps) {
  const [location, setLocation] = useLocation();
  const searchString = useSearch();
  const pathname = useMemo(() => getPathname(location), [location]);
  const { user, isLoading: authLoading, logout } = useAuth();
  const mobileCtx = useMobileCtContext();

  if (!isNativeApp()) {
    return <>{children}</>;
  }

  if (mobileCtx?.isLoading || authLoading) {
    return <PageLoader />;
  }

  if (user && mobileCtx?.isResolvingCt) {
    return <PageLoader />;
  }

  if (user && mobileCtx?.ctResolutionFailed) {
    return (
      <CtResolutionFailedScreen
        onLogout={() => {
          void mobileCtx?.clearCt().then(() => logout());
        }}
      />
    );
  }

  if (pathname === CT_PICKER_PATH) {
    if (user) {
      return <Redirect to="/" />;
    }

    if (!mobileCtx) {
      return <PageLoader />;
    }

    const intent = new URLSearchParams(searchString).get("intent");

    return (
      <Suspense fallback={<PageLoader />}>
        <MobileCtPicker
          intent={intent}
          onSelect={async (unidade) => {
            await mobileCtx.selectCt(unidade);
            if (intent === "criar-conta") {
              setLocation("/autoatendimento?action=matricula");
            } else {
              setLocation("/login");
            }
          }}
        />
      </Suspense>
    );
  }

  if (!user && !PUBLIC_NATIVE_PATHS.has(pathname)) {
    return <Redirect to="/login" />;
  }

  return <>{children}</>;
}

export { CT_PICKER_PATH };
