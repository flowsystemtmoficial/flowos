import { Component, type ErrorInfo, type ReactNode } from "react";
import { Button } from "@/components/ui/button";

type AppErrorBoundaryProps = {
  children: ReactNode;
};

type AppErrorBoundaryState = {
  hasError: boolean;
  error: Error | null;
};

export class AppErrorBoundary extends Component<AppErrorBoundaryProps, AppErrorBoundaryState> {
  state: AppErrorBoundaryState = {
    hasError: false,
    error: null,
  };

  static getDerivedStateFromError(error: Error): AppErrorBoundaryState {
    return { hasError: true, error };
  }

  componentDidCatch(error: Error, info: ErrorInfo) {
    console.error("[AppErrorBoundary]", error, info.componentStack);
  }

  private handleReload = () => {
    window.location.reload();
  };

  render() {
    if (!this.state.hasError) {
      return this.props.children;
    }

    return (
      <div className="flex min-h-screen flex-col items-center justify-center bg-[#050505] px-6 py-10 text-center">
        <h1 className="text-xl font-bold text-white">Algo deu errado</h1>
        <p className="mt-2 max-w-sm text-sm text-white/60">
          O app encontrou um erro inesperado. Tente recarregar ou reabrir o aplicativo.
        </p>
        {this.state.error?.message && (
          <p className="mt-4 max-w-md break-words text-xs text-white/40">
            {this.state.error.message}
          </p>
        )}
        <Button className="mt-6 w-full max-w-xs" onClick={this.handleReload}>
          Recarregar
        </Button>
      </div>
    );
  }
}
