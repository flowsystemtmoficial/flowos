import { NextResponse } from 'next/server';
import { getCurrentRole } from '@/lib/diary-auth';
import { updateEntry, deleteEntry, getEntryById, getTodayFortaleza } from '@/lib/entries-db';

export const dynamic = 'force-dynamic';

interface RouteContext {
  params: Promise<{ id: string }>;
}

export async function GET(req: Request, context: RouteContext) {
  const role = await getCurrentRole();
  if (!role) {
    return NextResponse.json({ error: 'Não autorizado' }, { status: 401 });
  }

  const { id } = await context.params;
  const entry = await getEntryById(id);

  if (!entry) {
    return NextResponse.json({ error: 'Página não encontrada' }, { status: 404 });
  }

  // Se for partner, não pode acessar rascunho nem agendada do owner
  if (role === 'partner' && entry.author_role === 'owner') {
    const today = getTodayFortaleza();
    if (entry.status !== 'published' || entry.publish_date > today) {
      return NextResponse.json({ error: 'Página não encontrada' }, { status: 404 });
    }
  }

  return NextResponse.json({ entry });
}

export async function PUT(req: Request, context: RouteContext) {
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

    // Regra estrita: cada papel só edita suas próprias cartas
    if (existing.author_role !== role) {
      return NextResponse.json(
        { error: 'Você só pode editar cartas escritas por você' },
        { status: 403 }
      );
    }

    const body = await req.json();

    const updated = await updateEntry(id, {
      title: body.title,
      content: body.content,
      image_url: body.image_url,
      image_urls: Array.isArray(body.image_urls) ? body.image_urls : undefined,
      video_links: Array.isArray(body.video_links) ? body.video_links : undefined,
      audio_url: body.audio_url,
      mood: body.mood,
      publish_date: role === 'partner' ? existing.publish_date : body.publish_date,
      status: body.status,
      requester_role: role,
    });

    if (!updated) {
      return NextResponse.json({ error: 'Página não encontrada' }, { status: 404 });
    }

    return NextResponse.json({ success: true, entry: updated });
  } catch (err) {
    console.error('[API Entry PUT] Erro:', err);
    return NextResponse.json({ error: 'Erro ao atualizar página' }, { status: 500 });
  }
}

export async function DELETE(req: Request, context: RouteContext) {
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

    // Regra estrita: cada papel só exclui suas próprias cartas
    if (existing.author_role !== role) {
      return NextResponse.json(
        { error: 'Você só pode excluir cartas escritas por você' },
        { status: 403 }
      );
    }

    await deleteEntry(id, role);
    return NextResponse.json({ success: true });
  } catch (err) {
    console.error('[API Entry DELETE] Erro:', err);
    return NextResponse.json({ error: 'Erro ao excluir página' }, { status: 500 });
  }
}
