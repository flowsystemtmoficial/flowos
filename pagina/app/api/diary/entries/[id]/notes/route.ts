import { NextRequest, NextResponse } from 'next/server';
import { verifyToken } from '@/lib/diary-auth';
import { addNoteToEntry, deleteNoteFromEntry, updateNoteInEntry, transferNoteBetweenEntries, toggleNoteLikeInEntry, markNotesSeenInEntry } from '@/lib/entries-db';

export async function POST(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  const token = request.cookies.get('diary_session')?.value;
  const session = token ? verifyToken(token) : { valid: false };

  if (!session.valid || !session.role) {
    return NextResponse.json({ error: 'Não autorizado' }, { status: 401 });
  }
  const role = session.role;

  try {
    const body = await request.json();
    const content = (body.content || '').trim();
    const audioUrl = typeof body.audio_url === 'string' ? body.audio_url.trim() : '';
    const imageUrl = typeof body.image_url === 'string' ? body.image_url.trim() : '';
    if (!content && !audioUrl && !imageUrl) {
      return NextResponse.json({ error: 'Conteúdo, imagem ou áudio da anotação obrigatório' }, { status: 400 });
    }

    const replyToId = typeof body.reply_to_id === 'string' ? body.reply_to_id.trim() : '';
    const replyPreview = typeof body.reply_preview === 'string' ? body.reply_preview.trim() : '';
    const replyAuthorRole = body.reply_author_role === 'owner' || body.reply_author_role === 'partner'
      ? body.reply_author_role
      : null;

    const updated = await addNoteToEntry(id, content, role, audioUrl || null, imageUrl || null, {
      reply_to_id: replyToId || null,
      reply_preview: replyPreview || null,
      reply_author_role: replyAuthorRole,
    });
    if (!updated) {
      return NextResponse.json({ error: 'Carta não encontrada' }, { status: 404 });
    }

    return NextResponse.json({ success: true, entry: updated });
  } catch (err: any) {
    console.error('Erro ao adicionar anotação:', err);
    return NextResponse.json({ error: err.message || 'Erro interno' }, { status: 500 });
  }
}

export async function DELETE(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  const token = request.cookies.get('diary_session')?.value;
  const session = token ? verifyToken(token) : { valid: false };

  if (!session.valid || !session.role) {
    return NextResponse.json({ error: 'Não autorizado' }, { status: 401 });
  }
  const role = session.role;

  try {
    const { searchParams } = new URL(request.url);
    const noteId = searchParams.get('note_id');
    if (!noteId) {
      return NextResponse.json({ error: 'note_id obrigatório' }, { status: 400 });
    }

    const updated = await deleteNoteFromEntry(id, noteId, role);
    return NextResponse.json({ success: true, entry: updated });
  } catch (err: any) {
    console.error('Erro ao excluir anotação:', err);
    return NextResponse.json({ error: err.message || 'Erro interno' }, { status: 500 });
  }
}

export async function PUT(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  const token = request.cookies.get('diary_session')?.value;
  const session = token ? verifyToken(token) : { valid: false };

  if (!session.valid || !session.role) {
    return NextResponse.json({ error: 'Não autorizado' }, { status: 401 });
  }
  const role = session.role;

  try {
    const body = await request.json();
    const noteId = (body.note_id || '').trim();
    if (!noteId) {
      return NextResponse.json({ error: 'note_id obrigatório' }, { status: 400 });
    }
    const content = (body.content || '').trim();
    const audioUrl = typeof body.audio_url === 'string' ? body.audio_url.trim() : '';
    const imageUrl = typeof body.image_url === 'string' ? body.image_url.trim() : '';
    if (!content && !audioUrl && !imageUrl) {
      return NextResponse.json({ error: 'Conteúdo, imagem ou áudio da anotação obrigatório' }, { status: 400 });
    }

    const updated = await updateNoteInEntry(
      id,
      noteId,
      { content, audio_url: audioUrl || null, image_url: imageUrl || null },
      role
    );
    if (!updated) {
      return NextResponse.json({ error: 'Carta não encontrada' }, { status: 404 });
    }

    return NextResponse.json({ success: true, entry: updated });
  } catch (err: any) {
    console.error('Erro ao editar anotação:', err);
    return NextResponse.json({ error: err.message || 'Erro interno' }, { status: 500 });
  }
}

export async function PATCH(
  request: NextRequest,
  context: { params: Promise<{ id: string }> }
) {
  const { id } = await context.params;
  const token = request.cookies.get('diary_session')?.value;
  const session = token ? verifyToken(token) : { valid: false };

  if (!session.valid || !session.role) {
    return NextResponse.json({ error: 'Não autorizado' }, { status: 401 });
  }
  const role = session.role;

  try {
    const body = await request.json();
    const noteId = (body.note_id || '').trim();
    if (body.action === 'toggle_like') {
      if (!noteId) {
        return NextResponse.json({ error: 'note_id obrigatório' }, { status: 400 });
      }
      const entry = await toggleNoteLikeInEntry(id, noteId, role);
      if (!entry) {
        return NextResponse.json({ error: 'Carta ou anotação não encontrada' }, { status: 404 });
      }
      return NextResponse.json({ success: true, entry });
    }
    if (body.action === 'mark_seen') {
      const entry = await markNotesSeenInEntry(id, role);
      if (!entry) {
        return NextResponse.json({ error: 'Carta não encontrada' }, { status: 404 });
      }
      return NextResponse.json({ success: true, entry });
    }

    const targetEntryId = (body.target_entry_id || '').trim();
    if (!noteId || !targetEntryId) {
      return NextResponse.json({ error: 'note_id e target_entry_id obrigatórios' }, { status: 400 });
    }

    const result = await transferNoteBetweenEntries(id, targetEntryId, noteId, role);
    if (!result) {
      return NextResponse.json({ error: 'Carta ou anotação não encontrada' }, { status: 404 });
    }

    return NextResponse.json({ success: true, ...result });
  } catch (err: any) {
    console.error('Erro ao transferir anotação:', err);
    return NextResponse.json({ error: err.message || 'Erro interno' }, { status: 500 });
  }
}
