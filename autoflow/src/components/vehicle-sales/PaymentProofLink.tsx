import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { ExternalLink } from "lucide-react";

type PaymentProofLinkProps = {
  storageId: Id<"_storage">;
};

export function PaymentProofLink({ storageId }: PaymentProofLinkProps) {
  const { token } = useAuth();
  const url = useQuery(
    api.auth.getFileUrl,
    token ? { token, storageId } : "skip",
  );

  if (!url) return null;

  return (
    <a
      href={url}
      target="_blank"
      rel="noopener noreferrer"
      className="inline-flex items-center gap-1 text-xs text-primary hover:underline"
    >
      Ver comprovante
      <ExternalLink className="w-3 h-3" />
    </a>
  );
}
