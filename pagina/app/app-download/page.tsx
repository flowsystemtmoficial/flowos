import type { Metadata } from "next";
import AppDownloadClientPage from "./AppDownloadClientPage";
import { DESCRIPTION, TITLE, images } from "@/components/app-download/site-data";

export const metadata: Metadata = {
  title: TITLE,
  description: DESCRIPTION,
  openGraph: {
    title: TITLE,
    description: DESCRIPTION,
    type: "website",
    images: [{ url: images.logo }],
  },
  twitter: {
    card: "summary_large_image",
    title: TITLE,
    description: DESCRIPTION,
    images: [images.logo],
  },
};

export default function AppDownloadPage() {
  return <AppDownloadClientPage />;
}
