import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: "Caderno de Notas",
  description: "Caderno de notas pessoais",
  robots: {
    index: false,
    follow: false,
    nocache: true,
    googleBot: {
      index: false,
      follow: false,
      noimageindex: true,
    },
  },
};

export default function CadernoLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <>
      <head>
        <meta name="robots" content="noindex, nofollow" />
      </head>
      <div className="font-serif min-h-screen bg-[#050A18] text-[#F2ECE1]">
        {children}
      </div>
    </>
  );
}
