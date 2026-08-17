import { useEffect } from "react";
import { useLocation } from "wouter";
import { useAdminAuth } from "@/hooks/use-admin-auth";

export function AdminProtectedRoute({ component: Component, ...rest }: any) {
  const [location, setLocation] = useLocation();
  const { isAdminAuthenticated, isLoading } = useAdminAuth();

  useEffect(() => {
    if (!isLoading && !isAdminAuthenticated && location !== "/login") {
      setLocation("/login");
    }
  }, [isAdminAuthenticated, isLoading, location, setLocation]);

  if (isLoading) {
    return (
      <div className="flex items-center justify-center min-h-screen bg-slate-950">
        <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-500"></div>
      </div>
    );
  }

  if (!isAdminAuthenticated) {
    return null;
  }

  return <Component {...rest} />;
}
