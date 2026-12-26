"use client";

import { SiteErrorBoundaryPage } from "@/components/imobgrowth/SiteErrorBoundaryPage";

export default function Error(props: { error: Error & { digest?: string }; reset: () => void }) {
  return <SiteErrorBoundaryPage {...props} source="imobgrowth_web" />;
}
