import React from 'react';
import { CadernoDeNotasView } from '@/components/diary/CadernoDeNotasView';

interface CartaPageProps {
  params: Promise<{ id: string }>;
}

export default async function CartaPage({ params }: CartaPageProps) {
  const { id } = await params;
  return <CadernoDeNotasView initialEntryId={decodeURIComponent(id)} />;
}
