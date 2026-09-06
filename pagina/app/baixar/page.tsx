import type { Metadata } from "next";
import BaixarClientPage from "./BaixarClientPage";

export const metadata: Metadata = {
  title: "Baixar apps — FGA OS",
  description: "Download dos APKs white-label FitFlow, GrillFlow e demais apps FGA.",
};

export default function BaixarPage() {
  return <BaixarClientPage />;
}
