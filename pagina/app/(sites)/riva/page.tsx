import type { Metadata } from "next";
import RivaClientPage from "./RivaClientPage";
import { DESCRIPTION, TITLE, images } from "@/components/riva/site-data";

export const metadata: Metadata = {
  title: TITLE,
  description: DESCRIPTION,
  openGraph: {
    title: TITLE,
    description: DESCRIPTION,
    type: "website",
    images: [{ url: images.salaoFesta }],
  },
  twitter: {
    card: "summary_large_image",
    title: TITLE,
    description: DESCRIPTION,
    images: [images.salaoFesta],
  },
};

export default function RivaPage() {
  return <RivaClientPage />;
}
