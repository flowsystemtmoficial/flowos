import type { Metadata } from "next";
import { StandbyScene } from "@/components/site-indisponivel/StandbyScene";

export const metadata: Metadata = {
  title: "Site em stand-by",
  description: "Este site está temporariamente fora do ar.",
};

export default function SiteIndisponivelPage() {
  return <StandbyScene />;
}
