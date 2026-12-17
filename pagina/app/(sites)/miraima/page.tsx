import type { Metadata } from "next";
import MiraimaClientPage from "./MiraimaClientPage";
import { DESCRIPTION, TITLE, images } from "@/components/miraima/site-data";

export const metadata: Metadata = {
  title: TITLE,
  description: DESCRIPTION,
  openGraph: {
    title: TITLE,
    description: DESCRIPTION,
    type: "website",
    images: [{ url: images.fachadaNoite }],
  },
  twitter: {
    card: "summary_large_image",
    title: TITLE,
    description: DESCRIPTION,
    images: [images.fachadaNoite],
  },
};

export default function MiraimaPage() {
  return <MiraimaClientPage />;
}
