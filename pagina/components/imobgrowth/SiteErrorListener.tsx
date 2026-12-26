"use client";

import { useEffect } from "react";
import { reportSiteError, type ErrorSource } from "@/lib/report-site-error";

/** Captura erros globais do navegador nas páginas do ImobGrowth. */
export function SiteErrorListener({ source }: { source?: ErrorSource }) {
  useEffect(() => {
    const onError = (e: ErrorEvent) => reportSiteError(e.error ?? e.message, {}, "js", source);
    const onRejection = (e: PromiseRejectionEvent) =>
      reportSiteError(e.reason, { kind: "unhandledrejection" }, "js", source);
    window.addEventListener("error", onError);
    window.addEventListener("unhandledrejection", onRejection);
    return () => {
      window.removeEventListener("error", onError);
      window.removeEventListener("unhandledrejection", onRejection);
    };
  }, [source]);
  return null;
}
