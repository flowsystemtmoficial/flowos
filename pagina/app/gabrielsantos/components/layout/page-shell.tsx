"use client";

import type { ReactNode } from "react";

import { DEFAULT_PORTRAIT_URL, type HubPublicProduct, type HubPublicProfile } from "../../data";
import { SiteFooter } from "./site-footer";
import { SiteNav } from "./site-nav";

type PageShellProps = {
  profile: HubPublicProfile;
  products?: HubPublicProduct[];
  children: ReactNode;
};

export function PageShell({ profile, products = [], children }: PageShellProps) {
  return (
    <div className="min-h-screen bg-neutral-950 text-neutral-300 font-sans antialiased selection:bg-amber-500/30 selection:text-white">
      <SiteNav
        name={profile.name}
        avatarUrl={profile.avatarUrl ?? DEFAULT_PORTRAIT_URL}
      />
      <main id="top">{children}</main>
      <SiteFooter profile={profile} products={products} />
    </div>
  );
}
