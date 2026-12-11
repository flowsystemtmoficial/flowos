import { useEffect } from "react";
import { useLocation } from "wouter";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { adminPath } from "@/lib/urls";

export function AdminProtectedRoute({ component: Component, ...rest }: any) {
  const [location, setLocation] = useLocation();
  const { isAdminAuthenticated, isLoading } = useAdminAuth();
  const loginPath = adminPath("/login");

  useEffect(() => {
    if (!isLoading && !isAdminAuthenticated && location !== loginPath) {
      setLocation(loginPath);
    }
  }, [isAdminAuthenticated, isLoading, location, setLocation, loginPath]);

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
