"use client";

import { useEffect } from "react";
import { reportSiteError } from "@/lib/report-site-error";

/** Conteúdo compartilhado dos error.tsx do ImobGrowth: reporta e oferece nova tentativa. */
export function SiteErrorBoundaryPage({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  useEffect(() => {
    reportSiteError(error, { digest: error.digest }, "react");
  }, [error]);

  return (
    <div style={{ padding: "4rem 1.5rem", textAlign: "center" }}>
      <h1 style={{ fontSize: "1.25rem", fontWeight: 700 }}>Algo deu errado</h1>
      <p style={{ margin: "0.5rem 0 1.5rem", opacity: 0.7 }}>
        Já fomos avisados. Tente novamente em instantes.
      </p>
      <button
        onClick={reset}
        style={{ padding: "0.5rem 1rem", borderRadius: 8, border: "1px solid #888" }}
      >
        Tentar de novo
      </button>
    </div>
  );
}
