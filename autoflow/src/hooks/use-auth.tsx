import React, { createContext, useContext, useEffect, useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useLocation } from "wouter";
import type { AppRole } from "@/lib/roles";
import { AUTH_TOKEN_KEY, migrateAuthToken } from "@/lib/platform";

interface User {
  _id: string;
  name: string;
  email: string;
  role: AppRole;
  ctId?: string;
  avatarUrl?: string;
  isVerified: boolean;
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

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [token, setToken] = useState<string | null>(() => migrateAuthToken());
  const [isLoading, setIsLoading] = useState(true);
  const [, setLocation] = useLocation();

  const meResult = useQuery(api.auth.me, token ? { token } : "skip");
  const user =
    meResult && meResult.sessionExpiresAt > Date.now() ? meResult : null;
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
    localStorage.setItem(AUTH_TOKEN_KEY, newToken);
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
    localStorage.removeItem(AUTH_TOKEN_KEY);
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
  if (!context) {
    throw new Error("useAuth must be used within AuthProvider");
  }
  return context;
}
