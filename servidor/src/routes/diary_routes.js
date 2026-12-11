import { pool } from '../db.js';

export async function ensureDiarySchema() {
  await pool.query(`
    CREATE TABLE IF NOT EXISTS gt_diary_entries (
      id VARCHAR(100) PRIMARY KEY,
      title VARCHAR(255),
      content TEXT NOT NULL,
      image_url TEXT,
      publish_date DATE NOT NULL DEFAULT CURRENT_DATE,
      status VARCHAR(20) NOT NULL DEFAULT 'published',
      read_at TIMESTAMPTZ,
      liked BOOLEAN NOT NULL DEFAULT FALSE,
      created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
    );
    ALTER TABLE gt_diary_entries ADD COLUMN IF NOT EXISTS author_role VARCHAR(20) NOT NULL DEFAULT 'owner';
    ALTER TABLE gt_diary_entries ADD COLUMN IF NOT EXISTS notes JSONB NOT NULL DEFAULT '[]'::jsonb;
    ALTER TABLE gt_diary_entries ADD COLUMN IF NOT EXISTS audio_url TEXT;
    ALTER TABLE gt_diary_entries ADD COLUMN IF NOT EXISTS mood VARCHAR(40);
    ALTER TABLE gt_diary_entries ADD COLUMN IF NOT EXISTS reaction VARCHAR(20);
    ALTER TABLE gt_diary_entries ADD COLUMN IF NOT EXISTS image_urls JSONB NOT NULL DEFAULT '[]'::jsonb;
    ALTER TABLE gt_diary_entries ADD COLUMN IF NOT EXISTS video_links JSONB NOT NULL DEFAULT '[]'::jsonb;
    UPDATE gt_diary_entries SET author_role = 'owner' WHERE author_role IS NULL;
    CREATE INDEX IF NOT EXISTS idx_gt_diary_publish_date ON gt_diary_entries (publish_date);
    CREATE INDEX IF NOT EXISTS idx_gt_diary_status ON gt_diary_entries (status);
    CREATE INDEX IF NOT EXISTS idx_gt_diary_author_role ON gt_diary_entries (author_role);
  `);

  const countRes = await pool.query(`SELECT COUNT(*)::int as count FROM gt_diary_entries`);
  if (countRes.rows[0].count === 0) {
    await pool.query(
      `INSERT INTO gt_diary_entries (id, title, content, image_url, publish_date, status, liked, read_at, author_role)
       VALUES ($1, $2, $3, $4, $5::date, $6, true, NOW(), 'owner')`,
      [
        'entry_1795549664966_y4cjlia',
        'Bom dia meu amor',
        `Amor, eu tava aqui pensando numa coisa. No meio da correria da semana, a gente troca um monte de mensagem e, quase nunca dá pra eu lhe dizer tudo que tô sentindo. O cansaço bate, o dia corre, e eu acabo guardando um monte de pensamento bom só na minha cabeça.   \n\nEntão resolvi abrir este cantinho aqui só pra nós dois. Todo dia vai ter algo novo pra você ler. Não é textão chato não, viu? \n\nÉ só o meu jeito de deixar guardado o que eu não quero esquecer, porque você sabe que eu presto atenção em cada detalhe seu. Em vez de ficar só na minha cabeça, vai ficar aqui na sua tela, num lugar que não some.  \n\nEu penso em você nos momentos mais aleatórios, no trabalho, em casa, quando acordo cedo e antes de dormir. Sei que você vive cansada nessa correria de acordar às quatro da manhã, trabalhar, estudar e ainda fazer suas telas, então queria lhe dar uma pausa boa no meio disso tudo.\n\nA verdade é que eu sou completamente apaixonado por você. Você me faz um bem danado, muda o meu dia inteiro só de aparecer, e eu quero cuidar de você desse jeitinho todos os dias. Quero que você leia isso e lembre sempre que, aconteça o que acontecer lá fora, você tem pra onde voltar: eu tô aqui por você\n\nLeia sem compromisso, meu bem. E não precisa responder nada não. A primeira página já tá aberta. Amanhã tem mais, viu?\n\nUm beijo, meu amor. Te amo muito.`,
        'https://api.fgaos.com.br/uploads/upload_1795564748515_421b92558d413368ed7e2491f19b21c8.jpg',
        '2026-11-24',
        'published'
      ]
    );
  }
}

function parseJsonArray(val) {
  if (Array.isArray(val)) return val;
  if (typeof val === 'string') {
    try {
      const p = JSON.parse(val);
      return Array.isArray(p) ? p : [];
    } catch {
      return [];
    }
  }
  return [];
}

function mapEntryRow(row) {
  if (!row) return null;
  const parsedNotes = parseJsonArray(row.notes);
  const rawImageUrls = parseJsonArray(row.image_urls).filter((u) => typeof u === 'string' && u.trim());
  const imageUrl = row.image_url || rawImageUrls[0] || null;
  const imageUrls = rawImageUrls.length > 0 ? rawImageUrls : (imageUrl ? [imageUrl] : []);
  const videoLinks = parseJsonArray(row.video_links).filter((u) => typeof u === 'string' && u.trim());
  return {
    id: row.id,
    title: row.title || null,
    content: row.content,
    image_url: imageUrl,
    image_urls: imageUrls,
    video_links: videoLinks,
    audio_url: row.audio_url || null,
    mood: row.mood || null,
    reaction: row.reaction || null,
    publish_date: row.publish_date,
    status: row.status,
    author_role: row.author_role || 'owner',
    read_at: row.read_at ? new Date(row.read_at).toISOString() : null,
    liked: !!row.liked,
    notes: parsedNotes,
    created_at: new Date(row.created_at).toISOString(),
    updated_at: new Date(row.updated_at).toISOString(),
  };
}

export const diaryQueries = {
  // Retorna cartas publicadas para leitura geral (filtrando regras por papel)
  'diary:getPublished': async (_req, args) => {
    const today = (args?.today || new Date().toISOString().slice(0, 10)).trim();
    const role = args?.role === 'partner' ? 'partner' : 'owner';

    let res;
    if (role === 'partner') {
      // Sessão Partner (leitora):
      // - Cartas publicadas do owner até a data de hoje
      // - Todas as cartas da própria partner (inclusive rascunhos para ela poder editar)
      res = await pool.query(
        `SELECT id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                status, author_role, read_at, liked, notes, created_at, updated_at
         FROM gt_diary_entries
         WHERE (author_role = 'owner' AND status = 'published' AND publish_date <= $1::date)
            OR (author_role = 'partner')
         ORDER BY publish_date ASC, created_at ASC`,
        [today]
      );
    } else {
      // Sessão Owner (autor):
      // - Todas as cartas do owner publicadas até a data de hoje
      // - Todas as cartas da partner que estejam publicadas (com publish_date <= hoje)
      res = await pool.query(
        `SELECT id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                status, author_role, read_at, liked, notes, created_at, updated_at
         FROM gt_diary_entries
         WHERE (status = 'published' AND publish_date <= $1::date)
         ORDER BY publish_date ASC, created_at ASC`,
        [today]
      );
    }
    return res.rows.map(mapEntryRow);
  },

  // Retorna todas as entradas para o estúdio do Owner
  'diary:getAll': async () => {
    const res = await pool.query(
      `SELECT id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
              status, author_role, read_at, liked, notes, created_at, updated_at
       FROM gt_diary_entries
       ORDER BY publish_date DESC, created_at DESC`
    );
    return res.rows.map(mapEntryRow);
  },

  'diary:getById': async (_req, args) => {
    const id = args?.id;
    if (!id) return null;
    const res = await pool.query(
      `SELECT id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
              status, author_role, read_at, liked, notes, created_at, updated_at
       FROM gt_diary_entries WHERE id = $1`,
      [id]
    );
    return res.rows.length > 0 ? mapEntryRow(res.rows[0]) : null;
  },
};

export const diaryMutations = {
  'diary:create': async (_req, args) => {
    const id = args.id || `entry_${Date.now()}_${Math.random().toString(36).substring(2, 9)}`;
    const title = args.title?.trim() || null;
    const content = (args.content || '').trim();
    const audioUrl = args.audio_url?.trim() || null;
    if (!content && !audioUrl) throw new Error('O conteúdo ou áudio da carta é obrigatório');
    const imageUrls = Array.isArray(args.image_urls)
      ? args.image_urls.map((u) => String(u || '').trim()).filter(Boolean)
      : (args.image_url?.trim() ? [args.image_url.trim()] : []);
    const imageUrl = imageUrls[0] || null;
    const videoLinks = Array.isArray(args.video_links)
      ? args.video_links.map((u) => String(u || '').trim()).filter(Boolean)
      : [];
    const mood = args.mood?.trim() || null;
    const publishDate = args.publish_date || new Date().toISOString().slice(0, 10);
    const status = args.status === 'draft' ? 'draft' : 'published';
    const authorRole = args.author_role === 'partner' ? 'partner' : 'owner';

    const res = await pool.query(
      `INSERT INTO gt_diary_entries (id, title, content, image_url, image_urls, video_links, audio_url, mood, publish_date, status, liked, read_at, author_role, notes)
       VALUES ($1, $2, $3, $4, $5::jsonb, $6::jsonb, $7, $8, $9::date, $10, false, null, $11, '[]'::jsonb)
       RETURNING id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [id, title, content, imageUrl, JSON.stringify(imageUrls), JSON.stringify(videoLinks), audioUrl, mood, publishDate, status, authorRole]
    );
    return mapEntryRow(res.rows[0]);
  },

  'diary:update': async (_req, args) => {
    const id = args.id;
    if (!id) throw new Error('id é obrigatório');

    // Validação estrita de autoria se fornecida a role do solicitante
    if (args.requester_role) {
      const existing = await pool.query(`SELECT author_role FROM gt_diary_entries WHERE id = $1`, [id]);
      if (existing.rows.length === 0) throw new Error('Carta não encontrada');
      const actualRole = existing.rows[0].author_role || 'owner';
      if (actualRole !== args.requester_role) {
        throw new Error('Permissão negada: você só pode editar suas próprias cartas');
      }
    }

    const title = args.title !== undefined ? (args.title?.trim() || null) : null;
    const content = args.content !== undefined ? args.content.trim() : null;
    const hasImages = args.image_urls !== undefined || args.image_url !== undefined;
    const imageUrls = Array.isArray(args.image_urls)
      ? args.image_urls.map((u) => String(u || '').trim()).filter(Boolean)
      : (args.image_url?.trim() ? [args.image_url.trim()] : []);
    const imageUrl = hasImages ? (imageUrls[0] || null) : null;
    const hasVideos = args.video_links !== undefined;
    const videoLinks = Array.isArray(args.video_links)
      ? args.video_links.map((u) => String(u || '').trim()).filter(Boolean)
      : [];
    const hasAudio = args.audio_url !== undefined;
    const audioUrl = hasAudio ? (args.audio_url?.trim() || null) : null;
    const hasMood = args.mood !== undefined;
    const mood = hasMood ? (args.mood?.trim() || null) : null;
    const publishDate = args.publish_date || null;
    const status = args.status || null;

    const res = await pool.query(
      `UPDATE gt_diary_entries
       SET title = COALESCE($2, title),
           content = COALESCE($3, content),
           image_url = CASE WHEN $4::boolean IS TRUE THEN $5 ELSE image_url END,
           image_urls = CASE WHEN $4::boolean IS TRUE THEN $6::jsonb ELSE image_urls END,
           video_links = CASE WHEN $7::boolean IS TRUE THEN $8::jsonb ELSE video_links END,
           audio_url = CASE WHEN $9::boolean IS TRUE THEN $10 ELSE audio_url END,
           mood = CASE WHEN $11::boolean IS TRUE THEN $12 ELSE mood END,
           publish_date = COALESCE($13::date, publish_date),
           status = COALESCE($14, status),
           updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [id, title, content, hasImages, imageUrl, JSON.stringify(imageUrls), hasVideos, JSON.stringify(videoLinks), hasAudio, audioUrl, hasMood, mood, publishDate, status]
    );

    if (res.rows.length === 0) {
      throw new Error('Carta não encontrada');
    }
    return mapEntryRow(res.rows[0]);
  },

  'diary:delete': async (_req, args) => {
    const id = args.id;
    if (!id) throw new Error('id é obrigatório');

    // Validação estrita de autoria se fornecida a role do solicitante
    if (args.requester_role) {
      const existing = await pool.query(`SELECT author_role FROM gt_diary_entries WHERE id = $1`, [id]);
      if (existing.rows.length === 0) throw new Error('Carta não encontrada');
      const actualRole = existing.rows[0].author_role || 'owner';
      if (actualRole !== args.requester_role) {
        throw new Error('Permissão negada: você só pode excluir suas próprias cartas');
      }
    }

    await pool.query(`DELETE FROM gt_diary_entries WHERE id = $1`, [id]);
    return { success: true };
  },

  'diary:interact': async (_req, args) => {
    const id = args.id;
    if (!id) throw new Error('id é obrigatório');
    const hasLiked = args.liked !== undefined;
    const liked = args.liked === true;
    const hasReaction = args.reaction !== undefined;
    const reaction = hasReaction ? (args.reaction?.trim() || null) : null;

    // Regra: cada pessoa só pode curtir/marcar lida cartas escritas pela outra
    if (args.requester_role) {
      const existing = await pool.query(`SELECT author_role FROM gt_diary_entries WHERE id = $1`, [id]);
      if (existing.rows.length > 0) {
        const actualRole = existing.rows[0].author_role || 'owner';
        if (actualRole === args.requester_role) {
          // Ignora ou impede curtir a própria carta
          return null;
        }
      }
    }

    const res = await pool.query(
      `UPDATE gt_diary_entries
       SET read_at = COALESCE(read_at, NOW()),
           liked = CASE WHEN $2::boolean IS TRUE THEN $3 ELSE liked END,
           reaction = CASE WHEN $4::boolean IS TRUE THEN $5 ELSE reaction END,
           updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [id, hasLiked, liked, hasReaction, reaction]
    );
    if (res.rows.length === 0) return null;
    return mapEntryRow(res.rows[0]);
  },

  'diary:addNote': async (_req, args) => {
    const entryId = args.entry_id;
    if (!entryId) throw new Error('entry_id é obrigatório');
    const content = (args.content || '').trim();
    const audioUrl = args.audio_url?.trim() || null;
    const imageUrl = args.image_url?.trim() || null;
    if (!content && !audioUrl && !imageUrl) throw new Error('Anotação, imagem ou áudio não podem ser vazios');
    const authorRole = args.author_role === 'partner' ? 'partner' : 'owner';

    const newNote = {
      id: `note_${Date.now()}_${Math.random().toString(36).substring(2, 8)}`,
      author_role: authorRole,
      content,
      audio_url: audioUrl,
      image_url: imageUrl,
      reply_to_id: args.reply_to_id || null,
      reply_preview: args.reply_preview ? String(args.reply_preview).trim().slice(0, 140) : null,
      reply_author_role: args.reply_author_role === 'owner' || args.reply_author_role === 'partner' ? args.reply_author_role : null,
      seen_by: [authorRole],
      created_at: new Date().toISOString(),
    };

    const res = await pool.query(
      `UPDATE gt_diary_entries
       SET notes = COALESCE(notes, '[]'::jsonb) || $2::jsonb,
           updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [entryId, JSON.stringify([newNote])]
    );

    if (res.rows.length === 0) throw new Error('Carta não encontrada');
    return {
      entry: mapEntryRow(res.rows[0]),
      note: newNote,
    };
  },

  'diary:deleteNote': async (_req, args) => {
    const entryId = args.entry_id;
    const noteId = args.note_id;
    if (!entryId || !noteId) throw new Error('entry_id e note_id são obrigatórios');

    const existing = await pool.query(`SELECT notes FROM gt_diary_entries WHERE id = $1`, [entryId]);
    if (existing.rows.length === 0) throw new Error('Carta não encontrada');

    let currentNotes = existing.rows[0].notes;
    if (typeof currentNotes === 'string') {
      try { currentNotes = JSON.parse(currentNotes); } catch { currentNotes = []; }
    }
    if (!Array.isArray(currentNotes)) currentNotes = [];

    const targetNote = currentNotes.find((n) => n.id === noteId);
    if (!targetNote) throw new Error('Anotação não encontrada');

    // Validação de autoria da anotação
    if (args.requester_role && targetNote.author_role !== args.requester_role) {
      throw new Error('Permissão negada: você só pode excluir suas próprias anotações');
    }

    const updatedNotes = currentNotes.filter((n) => n.id !== noteId);

    const res = await pool.query(
      `UPDATE gt_diary_entries
       SET notes = $2::jsonb,
           updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [entryId, JSON.stringify(updatedNotes)]
    );

    return {
      entry: mapEntryRow(res.rows[0]),
      deleted_note_id: noteId,
    };
  },

  'diary:updateNote': async (_req, args) => {
    const entryId = args.entry_id;
    const noteId = args.note_id;
    if (!entryId || !noteId) throw new Error('entry_id e note_id são obrigatórios');

    const content = (args.content || '').trim();
    const audioUrl = args.audio_url?.trim() || null;
    const imageUrl = args.image_url?.trim() || null;
    if (!content && !audioUrl && !imageUrl) {
      throw new Error('Anotação, imagem ou áudio não podem ser vazios');
    }

    const existing = await pool.query(`SELECT notes FROM gt_diary_entries WHERE id = $1`, [entryId]);
    if (existing.rows.length === 0) throw new Error('Carta não encontrada');

    let currentNotes = parseJsonArray(existing.rows[0].notes);
    const targetNote = currentNotes.find((n) => n.id === noteId);
    if (!targetNote) throw new Error('Anotação não encontrada');

    if (args.requester_role && targetNote.author_role !== args.requester_role) {
      throw new Error('Permissão negada: você só pode editar suas próprias anotações');
    }

    const updatedNotes = currentNotes.map((n) =>
      n.id === noteId
        ? {
            ...n,
            content,
            audio_url: audioUrl,
            image_url: imageUrl,
            edited_at: new Date().toISOString(),
          }
        : n
    );

    const res = await pool.query(
      `UPDATE gt_diary_entries
       SET notes = $2::jsonb,
           updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [entryId, JSON.stringify(updatedNotes)]
    );

    return {
      entry: mapEntryRow(res.rows[0]),
    };
  },

  'diary:toggleNoteLike': async (_req, args) => {
    const entryId = args.entry_id;
    const noteId = args.note_id;
    const role = args.role === 'owner' ? 'owner' : 'partner';
    if (!entryId || !noteId) throw new Error('entry_id e note_id são obrigatórios');

    const existing = await pool.query(`SELECT notes FROM gt_diary_entries WHERE id = $1`, [entryId]);
    if (existing.rows.length === 0) throw new Error('Carta não encontrada');

    const currentNotes = parseJsonArray(existing.rows[0].notes);
    if (!currentNotes.some((n) => n.id === noteId)) {
      throw new Error('Anotação não encontrada');
    }

    const updatedNotes = currentNotes.map((n) => {
      if (n.id !== noteId) return n;
      const likes = Array.isArray(n.likes) ? n.likes.filter((r) => r === 'owner' || r === 'partner') : [];
      const nextLikes = likes.includes(role) ? likes.filter((r) => r !== role) : [...likes, role];
      return { ...n, likes: nextLikes };
    });

    const res = await pool.query(
      `UPDATE gt_diary_entries
       SET notes = $2::jsonb,
           updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [entryId, JSON.stringify(updatedNotes)]
    );

    return {
      entry: mapEntryRow(res.rows[0]),
    };
  },

  'diary:markNotesSeen': async (_req, args) => {
    const entryId = args.entry_id;
    const role = args.role === 'owner' ? 'owner' : 'partner';
    if (!entryId) throw new Error('entry_id é obrigatório');

    const existing = await pool.query(`SELECT notes FROM gt_diary_entries WHERE id = $1`, [entryId]);
    if (existing.rows.length === 0) throw new Error('Carta não encontrada');

    const currentNotes = parseJsonArray(existing.rows[0].notes);
    let changed = false;
    const updatedNotes = currentNotes.map((n) => {
      const seen = Array.isArray(n.seen_by) ? n.seen_by : [n.author_role];
      if (!seen.includes(role)) {
        changed = true;
        return { ...n, seen_by: [...seen, role] };
      }
      return n;
    });

    if (!changed) {
      const row = await pool.query(
        `SELECT id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                status, author_role, read_at, liked, notes, created_at, updated_at
         FROM gt_diary_entries WHERE id = $1`,
        [entryId]
      );
      return { entry: mapEntryRow(row.rows[0]) };
    }

    const res = await pool.query(
      `UPDATE gt_diary_entries
       SET notes = $2::jsonb,
           updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [entryId, JSON.stringify(updatedNotes)]
    );

    return { entry: mapEntryRow(res.rows[0]) };
  },

  'diary:transferNote': async (_req, args) => {
    const sourceId = args.source_entry_id;
    const targetId = args.target_entry_id;
    const noteId = args.note_id;
    if (!sourceId || !targetId || !noteId) {
      throw new Error('source_entry_id, target_entry_id e note_id são obrigatórios');
    }
    if (sourceId === targetId) {
      throw new Error('Escolha uma carta diferente da atual.');
    }

    const sourceRes = await pool.query(`SELECT notes FROM gt_diary_entries WHERE id = $1`, [sourceId]);
    if (sourceRes.rows.length === 0) throw new Error('Carta de origem não encontrada');

    const targetRes = await pool.query(`SELECT id FROM gt_diary_entries WHERE id = $1`, [targetId]);
    if (targetRes.rows.length === 0) throw new Error('Carta de destino não encontrada');

    const sourceNotes = parseJsonArray(sourceRes.rows[0].notes);
    const noteToMove = sourceNotes.find((n) => n.id === noteId);
    if (!noteToMove) throw new Error('Anotação não encontrada');

    if (args.requester_role && noteToMove.author_role !== args.requester_role) {
      throw new Error('Permissão negada: você só pode transferir suas próprias anotações');
    }

    const remainingNotes = sourceNotes.filter((n) => n.id !== noteId);

    const updatedSource = await pool.query(
      `UPDATE gt_diary_entries
       SET notes = $2::jsonb, updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [sourceId, JSON.stringify(remainingNotes)]
    );

    const updatedTarget = await pool.query(
      `UPDATE gt_diary_entries
       SET notes = COALESCE(notes, '[]'::jsonb) || $2::jsonb, updated_at = NOW()
       WHERE id = $1
       RETURNING id, title, content, image_url, image_urls, video_links, audio_url, mood, reaction, TO_CHAR(publish_date, 'YYYY-MM-DD') as publish_date,
                 status, author_role, read_at, liked, notes, created_at, updated_at`,
      [targetId, JSON.stringify([noteToMove])]
    );

    return {
      source: mapEntryRow(updatedSource.rows[0]),
      target: mapEntryRow(updatedTarget.rows[0]),
    };
  },
};
