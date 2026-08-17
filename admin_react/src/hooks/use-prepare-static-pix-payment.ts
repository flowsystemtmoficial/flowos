import { useEffect, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";

type PrepareStaticPixState = {
  isLoading: boolean;
  amount: number;
  pixCode: string;
  pixError: string | null;
  loadError: string | null;
};

const INITIAL_STATE: PrepareStaticPixState = {
  isLoading: true,
  amount: 0,
  pixCode: "",
  pixError: null,
  loadError: null,
};

export function usePrepareStaticPixPayment(
  token: string | null | undefined,
  paymentId: Id<"payments"> | undefined,
) {
  const prepareStaticPix = useMutation(api.payments.prepareStaticPixForPayment);
  const [state, setState] = useState<PrepareStaticPixState>(INITIAL_STATE);

  useEffect(() => {
    if (!token || !paymentId) {
      setState({ ...INITIAL_STATE, isLoading: false, loadError: "Cobrança inválida." });
      return;
    }

    let cancelled = false;
    setState(INITIAL_STATE);

    void prepareStaticPix({ token, paymentId })
      .then((result) => {
        if (cancelled) return;
        setState({
          isLoading: false,
          amount: result.amount,
          pixCode: result.pixQrCode ?? "",
          pixError: result.pixError ?? null,
          loadError: null,
        });
      })
      .catch((error: unknown) => {
        if (cancelled) return;
        const message = error instanceof Error ? error.message : "Não foi possível gerar o Pix.";
        setState({
          isLoading: false,
          amount: 0,
          pixCode: "",
          pixError: null,
          loadError: message,
        });
      });

    return () => {
      cancelled = true;
    };
  }, [token, paymentId]);

  return state;
}
