import { NextResponse } from 'next/server';
import { getCurrentRole } from '@/lib/diary-auth';
import { interactWithEntry, getEntryById } from '@/lib/entries-db';

export const dynamic = 'force-dynamic';

interface RouteContext {
  params: Promise<{ id: string }>;
}

export async function POST(req: Request, context: RouteContext) {
  const role = await getCurrentRole();
  if (!role) {
    return NextResponse.json({ error: 'Não autorizado' }, { status: 401 });
  }

  try {
    const { id } = await context.params;
    const existing = await getEntryById(id);
    if (!existing) {
      return NextResponse.json({ error: 'Página não encontrada' }, { status: 404 });
    }

    // Regra estrita: só pode curtir/ler cartas escritas pelo outro autor
    if (existing.author_role === role) {
      return NextResponse.json({ success: true, ignored: true });
    }

    const body = await req.json().catch(() => ({}));

    const updated = await interactWithEntry(
      id,
      {
        liked: body.liked !== undefined ? body.liked === true : undefined,
        reaction: body.reaction !== undefined ? (body.reaction ? String(body.reaction) : null) : undefined,
      },
      role
    );

    if (!updated) {
      return NextResponse.json({ error: 'Página não encontrada' }, { status: 404 });
    }

    return NextResponse.json({ success: true, entry: updated });
  } catch (err) {
    console.error('[API Interact] Erro:', err);
    return NextResponse.json({ error: 'Erro ao registrar interação' }, { status: 500 });
  }
}
