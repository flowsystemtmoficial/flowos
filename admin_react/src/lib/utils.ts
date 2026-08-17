import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

export function formatCurrency(value: number): string {
  return new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" }).format(value);
}

export function formatError(error: any): string {
  if (!error) return "";

  if (error.data !== undefined) {
    return String(error.data);
  }

  const message = error.message || String(error);
  if (!message) return "";

  // Split by newline and get the first line (stripping stack traces)
  let firstLine = message.split("\n")[0].trim();

  // Remove common technical prefixes
  const prefixRegex =
    /^(uncaught\s+)?(error|exception|convexerror|typeerror|failed\s+to\s+execute\s+[^:]+):\s*/i;

  let cleanMessage = firstLine;
  let prevMessage;
  do {
    prevMessage = cleanMessage;
    cleanMessage = cleanMessage.replace(prefixRegex, "").trim();
  } while (cleanMessage !== prevMessage);

  if (!cleanMessage) {
    return "Ocorreu um erro ao processar a requisição.";
  }

  return cleanMessage;
}
