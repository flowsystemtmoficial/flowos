"use client";

import { useEffect } from "react";
import { reportSiteError } from "@/lib/report-site-error";

/** Captura erros globais do navegador nas páginas do ImobGrowth. */
export function SiteErrorListener() {
  useEffect(() => {
    const onError = (e: ErrorEvent) => reportSiteError(e.error ?? e.message);
    const onRejection = (e: PromiseRejectionEvent) =>
      reportSiteError(e.reason, { kind: "unhandledrejection" });
    window.addEventListener("error", onError);
    window.addEventListener("unhandledrejection", onRejection);
    return () => {
      window.removeEventListener("error", onError);
      window.removeEventListener("unhandledrejection", onRejection);
    };
  }, []);
  return null;
}
