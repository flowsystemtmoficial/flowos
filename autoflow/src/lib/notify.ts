import { toast as radixToast } from "@/hooks/use-toast";

/** API compatível com Sonner, usando o toaster Radix do app. */
export const toast = {
  success(message: string, _options?: { id?: string | number }) {
    radixToast({ title: message });
  },
  error(message: string, _options?: { id?: string | number }) {
    radixToast({ variant: "destructive", title: message });
  },
  info(message: string) {
    radixToast({ title: message });
  },
};
