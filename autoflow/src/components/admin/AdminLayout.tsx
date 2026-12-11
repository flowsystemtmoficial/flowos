import * as React from "react";
import { useLocation } from "wouter";
import { AdminSidebar } from "./AdminSidebar";
import { SidebarProvider, SidebarInset, SidebarTrigger } from "@/components/ui/sidebar";
import { PlatformLogo } from "@/components/brand/PlatformLogo";

interface AdminLayoutProps {
  children: React.ReactNode;
}

export function AdminLayout({ children }: AdminLayoutProps) {
  const [location] = useLocation();
  const mainScrollRef = React.useRef<HTMLElement>(null);

  React.useEffect(() => {
    mainScrollRef.current?.scrollTo({ top: 0, left: 0 });
  }, [location]);

  return (
    <SidebarProvider>
      <div className="flex min-h-screen w-full bg-background">
        <AdminSidebar />
        <SidebarInset className="flex flex-col bg-background">
          {/* Header Mobile-only */}
          <header className="flex h-16 shrink-0 items-center gap-2 border-b border-border px-4 md:hidden bg-background/50 backdrop-blur-sm sticky top-0 z-30">
            <SidebarTrigger className="-ml-1 text-muted-foreground" />
            <div className="flex items-center gap-2 ml-2 min-w-0">
              <PlatformLogo variant="full" height={28} />
            </div>
          </header>
          
          <main ref={mainScrollRef} className="flex-1 overflow-y-auto">
            {children}
          </main>
        </SidebarInset>
      </div>
    </SidebarProvider>
  );
}
