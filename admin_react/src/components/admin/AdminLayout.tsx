import * as React from "react";
import { useLocation } from "wouter";
import { AnimatePresence } from "framer-motion";
import { AdminSidebar } from "./AdminSidebar";
import { SidebarProvider, SidebarInset, SidebarTrigger } from "@/components/ui/sidebar";
import { RouteContent } from "@/components/layout/RouteContent";
import { getPageTitle } from "@/lib/page-titles";

interface AdminLayoutProps {
  children: React.ReactNode;
}

export function AdminLayout({ children }: AdminLayoutProps) {
  const [location] = useLocation();
  const mainScrollRef = React.useRef<HTMLElement>(null);
  const pageTitle = getPageTitle(location);

  React.useEffect(() => {
    mainScrollRef.current?.scrollTo({ top: 0, left: 0 });
  }, [location]);

  const [activeModule, setActiveModule] = React.useState<"martial_arts" | "gym">("martial_arts");

  return (
    <SidebarProvider>
      <div className="flex min-h-screen w-full bg-background">
        <AdminSidebar />
        <SidebarInset className="flex flex-col bg-background">
          <header className="flex h-16 shrink-0 items-center justify-between border-b border-border px-4 bg-background/50 backdrop-blur-sm sticky top-0 z-30">
            <div className="flex items-center gap-2">
              <SidebarTrigger className="-ml-1 text-muted-foreground md:hidden" />
              <div className="flex min-w-0 flex-col ml-1 md:hidden">
                <span className="text-sm font-bold text-foreground tracking-tight truncate">
                  {pageTitle ?? "FitFlow Admin"}
                </span>
                {pageTitle && (
                  <span className="text-[10px] uppercase tracking-widest text-muted-foreground">
                    Admin
                  </span>
                )}
              </div>
            </div>

            <div className="flex bg-[#09090B] p-1 rounded-xl border border-[rgba(255,255,255,0.08)] items-center gap-1 mx-auto md:mx-0">
              <button
                onClick={() => setActiveModule("martial_arts")}
                className={`px-3 md:px-4 py-1.5 text-xs md:text-sm font-semibold rounded-lg border transition-all ${activeModule === "martial_arts" ? "bg-[#00F0FF]/10 text-[#00F0FF] border-[#00F0FF]" : "text-muted-foreground border-transparent hover:text-foreground hover:bg-white/5"}`}
              >
                🥋 Artes Marciais
              </button>
              <button
                onClick={() => setActiveModule("gym")}
                className={`px-3 md:px-4 py-1.5 text-xs md:text-sm font-semibold rounded-lg border transition-all ${activeModule === "gym" ? "bg-[#00F0FF]/10 text-[#00F0FF] border-[#00F0FF]" : "text-muted-foreground border-transparent hover:text-foreground hover:bg-white/5"}`}
              >
                🏋️‍♂️ Musculação
              </button>
            </div>
          </header>

          <main ref={mainScrollRef} className="flex-1 overflow-y-auto">
            <AnimatePresence mode="wait">
              <RouteContent routeKey={location.split("?")[0] ?? location}>{children}</RouteContent>
            </AnimatePresence>
          </main>
        </SidebarInset>
      </div>
    </SidebarProvider>
  );
}
