import React, { createContext, useContext, useEffect, useState, useCallback } from "react";
import { useLocation } from "wouter";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";

interface AdminAuthContextType {
  isAdminAuthenticated: boolean;
  login: (password: string) => Promise<boolean>;
  logout: () => void;
  isLoading: boolean;
  /** Token de sessão admin (nunca a senha em texto). */
  adminPassword: string | null;
}

const AdminAuthContext = createContext<AdminAuthContextType | undefined>(undefined);

const SESSION_KEY = "fightflow_admin_session_token";

export function AdminAuthProvider({ children }: { children: React.ReactNode }) {
  const [adminSessionToken, setAdminSessionToken] = useState<string | null>(null);
  const [isLoading, setIsLoading] = useState(true);
  const [, setLocation] = useLocation();
  const createSession = useMutation(api.crm.createAdminSession);

  const storedToken =
    typeof window !== "undefined" ? localStorage.getItem(SESSION_KEY) : null;

  const sessionValid = useQuery(
    api.crm.verifyAdminSession,
    storedToken && !adminSessionToken ? { sessionToken: storedToken } : "skip",
  );

  useEffect(() => {
    if (adminSessionToken) {
      setIsLoading(false);
      return;
    }
    if (storedToken === null) {
      setIsLoading(false);
      return;
    }
    if (sessionValid === undefined) return;
    if (sessionValid) {
      setAdminSessionToken(storedToken);
    } else {
      localStorage.removeItem(SESSION_KEY);
    }
    setIsLoading(false);
  }, [adminSessionToken, storedToken, sessionValid]);

  const login = useCallback(
    async (password: string) => {
      try {
        const { sessionToken } = await createSession({ password });
        localStorage.setItem(SESSION_KEY, sessionToken);
        setAdminSessionToken(sessionToken);
        return true;
      } catch {
        return false;
      }
    },
    [createSession],
  );

  const logout = () => {
    localStorage.removeItem(SESSION_KEY);
    setAdminSessionToken(null);
    setLocation("/login");
  };

  return (
    <AdminAuthContext.Provider
      value={{
        isAdminAuthenticated: !!adminSessionToken,
        login,
        logout,
        isLoading,
        adminPassword: adminSessionToken,
      }}
    >
      {children}
    </AdminAuthContext.Provider>
  );
}

export function useAdminAuth() {
  const context = useContext(AdminAuthContext);
  if (context === undefined) {
    throw new Error("useAdminAuth must be used within an AdminAuthProvider");
  }
  return context;
}
