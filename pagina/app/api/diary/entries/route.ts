import { NextResponse } from 'next/server';
import { getCurrentRole } from '@/lib/diary-auth';
import {
  getPublishedEntries,
  getAllEntriesForAuthor,
  createEntry,
  getTodayFortaleza,
} from '@/lib/entries-db';

export const dynamic = 'force-dynamic';

export async function GET() {
  const role = await getCurrentRole();
  if (!role) {
    return NextResponse.json({ error: 'Não autorizado' }, { status: 401 });
  }

  try {
    if (role === 'owner') {
      const entries = await getAllEntriesForAuthor();
      return NextResponse.json({ entries, role });
    } else {
      const entries = await getPublishedEntries('partner');
      return NextResponse.json({ entries, role });
    }
  } catch (err) {
    console.error('[API Entries] Erro ao listar:', err);
    return NextResponse.json({ error: 'Erro ao buscar páginas' }, { status: 500 });
  }
}

export async function POST(req: Request) {
  const role = await getCurrentRole();
  if (!role) {
    return NextResponse.json({ error: 'Não autorizado' }, { status: 401 });
  }

  try {
    const body = await req.json();
    const contentText = typeof body?.content === 'string' ? body.content.trim() : '';
    const audioUrl = typeof body?.audio_url === 'string' ? body.audio_url.trim() : '';
    const hasVideo = Array.isArray(body?.video_links) && body.video_links.length > 0;
    if (!contentText && !audioUrl && !hasVideo) {
      return NextResponse.json({ error: 'O conteúdo, áudio ou vídeo da carta é obrigatório' }, { status: 400 });
    }

    // Regra mandatória de isolamento:
    // O servidor SEMPRE força o author_role baseado na sessão autenticada.
    const authorRole = role;
    const publishDate =
      role === 'partner'
        ? getTodayFortaleza()
        : body.publish_date || getTodayFortaleza();

    const newEntry = await createEntry({
      title: body.title,
      content: contentText,
      image_url: body.image_url,
      image_urls: Array.isArray(body.image_urls) ? body.image_urls : undefined,
      video_links: Array.isArray(body.video_links) ? body.video_links : undefined,
      audio_url: audioUrl || null,
      mood: typeof body.mood === 'string' ? body.mood : null,
      publish_date: publishDate,
      status: body.status === 'draft' ? 'draft' : 'published',
      author_role: authorRole,
    });

    return NextResponse.json({ success: true, entry: newEntry });
  } catch (err) {
    console.error('[API Entries] Erro ao criar:', err);
    return NextResponse.json({ error: 'Erro ao salvar página' }, { status: 500 });
  }
}
