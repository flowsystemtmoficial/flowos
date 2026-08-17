import React, { createContext, useContext, useEffect, useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useLocation } from "wouter";

interface User {
  _id: string;
  name: string;
  email: string;
  role: "admin" | "user" | "instructor";
  ctId?: string;
  avatarUrl?: string;
  isVerified: boolean;
  mustChangePassword?: boolean;
  createdAt: number;
  sessionExpiresAt: number;
}

interface AuthContextType {
  user: User | null | undefined;
  token: string | null;
  login: (token: string) => void;
  logout: () => void;
  isLoading: boolean;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

function resolveInitialAuthToken(): string | null {
  const stored = localStorage.getItem("fightflow_token");
  if (stored) return stored;

  const params = new URLSearchParams(window.location.search);
  const urlToken = params.get("token");
  const isAutoLogin = params.get("autoLogin") === "true" || params.get("firstAccess") === "true";

  if (urlToken && isAutoLogin) {
    localStorage.setItem("fightflow_token", urlToken);
    const keepFirstAccess = params.get("firstAccess") === "true";
    const newUrl = keepFirstAccess
      ? `${window.location.pathname}?firstAccess=true`
      : window.location.pathname;
    window.history.replaceState({}, document.title, newUrl);
    return urlToken;
  }

  return null;
}

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [token, setToken] = useState<string | null>(resolveInitialAuthToken);
  const [isLoading, setIsLoading] = useState(true);
  const [, setLocation] = useLocation();

  const meResult = useQuery(api.auth.me, token ? { token } : "skip");
  const user = meResult && meResult.sessionExpiresAt > Date.now() ? meResult : null;
  const logoutMutation = useMutation(api.auth.logout);

  useEffect(() => {
    if (!token) {
      setIsLoading(false);
    } else if (meResult !== undefined) {
      setIsLoading(false);
    }
  }, [meResult, token]);

  const login = (newToken: string) => {
    setIsLoading(true);
    localStorage.setItem("fightflow_token", newToken);
    setToken(newToken);
  };

  const logout = async () => {
    if (token) {
      try {
        await logoutMutation({ token });
      } catch (e) {
        console.error("Logout failed", e);
      }
    }
    localStorage.removeItem("fightflow_token");
    setToken(null);
    setLocation("/login");
  };

  return (
    <AuthContext.Provider value={{ user, token, login, logout, isLoading }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (context === undefined) {
    throw new Error("useAuth must be used within an AuthProvider");
  }
  return context;
}
