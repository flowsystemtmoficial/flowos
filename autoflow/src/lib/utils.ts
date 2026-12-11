import { clsx, type ClassValue } from "clsx"
import { twMerge } from "tailwind-merge"

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}

export function formatCurrency(value: number): string {
  return new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' }).format(value)
}

export function formatError(error: any): string {
  const message = error?.message || "";
  if (message.includes("Uncaught Error: ")) {
    return message.split("Uncaught Error: ")[1].split("\n")[0].split(" at ")[0];
  }
  return message;
}
