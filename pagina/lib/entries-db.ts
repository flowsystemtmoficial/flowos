import fs from 'fs';
import path from 'path';
import { Entry, getTodayFortaleza, TIMEZONE, DiaryRole } from './diary-types';

export type { Entry, DiaryRole };
export { getTodayFortaleza, TIMEZONE };

const BACKEND_URL = process.env.FITFLOW_API_URL || 'https://api.fgaos.com.br';
const IS_SERVERLESS_PROD = process.env.VERCEL === '1' || process.env.NODE_ENV === 'production';

// Helper de query para o backend persistente da VPS
async function remoteQuery<T>(path: string, args: Record<string, unknown> = {}): Promise<T | null> {
  try {
    const res = await fetch(`${BACKEND_URL}/api/query`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ path, args }),
      cache: 'no-store',
    });
    if (!res.ok) return null;
    const data = await res.json();
    if (data.status === 'success') {
      return data.value as T;
    }
    return null;
  } catch (err) {
    console.warn(`[EntriesDB] Falha na query remota (${path}):`, err);
    return null;
  }
}

// Helper de mutação para o backend persistente da VPS
async function remoteMutation<T>(path: string, args: Record<string, unknown> = {}): Promise<T | null> {
  try {
    const res = await fetch(`${BACKEND_URL}/api/mutation`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ path, args }),
      cache: 'no-store',
    });
    if (!res.ok) return null;
    const data = await res.json();
    if (data.status === 'success') {
      return data.value as T;
    }
    return null;
  } catch (err) {
    console.warn(`[EntriesDB] Falha na mutação remota (${path}):`, err);
    return null;
  }
}

// ── Fallback em Arquivo JSON Local / Memória ──────────────────────────────────
const dataDir = path.join(process.cwd(), 'data');
const jsonFilePath = path.join(dataDir, 'entries.json');

const INITIAL_ENTRIES: Entry[] = [
  {
    id: 'entry_1795549664966_y4cjlia',
    title: 'Bom dia meu amor',
    content:
      'Amor, eu tava aqui pensando numa coisa. No meio da correria da semana, a gente troca um monte de mensagem e, quase nunca dá pra eu lhe dizer tudo que tô sentindo. O cansaço bate, o dia corre, e eu acabo guardando um monte de pensamento bom só na minha cabeça.   \n\nEntão resolvi abrir este cantinho aqui só pra nós dois. Todo dia vai ter algo novo pra você ler. Não é textão chato não, viu? \n\nÉ só o meu jeito de deixar guardado o que eu não quero esquecer, porque você sabe que eu presto atenção em cada detalhe seu. Em vez de ficar só na minha cabeça, vai ficar aqui na sua tela, num lugar que não some.  \n\nEu penso em você nos momentos mais aleatórios, no trabalho, em casa, quando acordo cedo e antes de dormir. Sei que você vive cansada nessa correria de acordar às quatro da manhã, trabalhar, estudar e ainda fazer suas telas, então queria lhe dar uma pausa boa no meio disso tudo.\n\nA verdade é que eu sou completamente apaixonado por você. Você me faz um bem danado, muda o meu dia inteiro só de aparecer, e eu quero cuidar de você desse jeitinho todos os dias. Quero que você leia isso e lembre sempre que, aconteça o que acontecer lá fora, você tem pra onde voltar: eu tô aqui por você\n\nLeia sem compromisso, meu bem. E não precisa responder nada não. A primeira página já tá aberta. Amanhã tem mais, viu?\n\nUm beijo, meu amor. Te amo muito.',
    publish_date: getTodayFortaleza(),
    status: 'published',
    author_role: 'owner',
    read_at: new Date().toISOString(),
    liked: true,
    created_at: new Date().toISOString(),
    updated_at: new Date().toISOString(),
    image_url: 'https://api.fgaos.com.br/uploads/upload_1795564748515_421b92558d413368ed7e2491f19b21c8.jpg',
  },
];

function readJsonFile(): Entry[] {
  try {
    if (!fs.existsSync(dataDir)) {
      fs.mkdirSync(dataDir, { recursive: true });
    }
    if (!fs.existsSync(jsonFilePath)) {
      fs.writeFileSync(jsonFilePath, JSON.stringify(INITIAL_ENTRIES, null, 2), 'utf-8');
      return INITIAL_ENTRIES;
    }
    const data = fs.readFileSync(jsonFilePath, 'utf-8');
    const parsed = JSON.parse(data);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return INITIAL_ENTRIES;
  }
}

function writeJsonFile(entries: Entry[]) {
  if (IS_SERVERLESS_PROD) return; // Filesystem efêmero/read-only na Vercel
  try {
    if (!fs.existsSync(dataDir)) {
      fs.mkdirSync(dataDir, { recursive: true });
    }
    fs.writeFileSync(jsonFilePath, JSON.stringify(entries, null, 2), 'utf-8');
  } catch {
    // Ignora em ambientes somente leitura
  }
}

function assertRemoteOrDev(context: string): void {
  if (IS_SERVERLESS_PROD) {
    throw new Error(`Falha ao persistir no servidor remoto (${context}).`);
  }
}

// ── Métodos Públicos do Repositório ─────────────────────────────────────────

export async function getPublishedEntries(role: DiaryRole = 'partner'): Promise<Entry[]> {
  const today = getTodayFortaleza();

  // 1. Tenta buscar no PostgreSQL persistente da VPS com filtro do papel
  const remote = await remoteQuery<Entry[]>('diary:getPublished', { today, role });
  if (remote && Array.isArray(remote)) {
    writeJsonFile(remote);
    return remote;
  }

  // 2. Fallback JSON local
  const all = readJsonFile();
  if (role === 'partner') {
    return all
      .filter(
        (e) =>
          (e.author_role === 'owner' && e.status === 'published' && e.publish_date <= today) ||
          e.author_role === 'partner'
      )
      .sort((a, b) => a.publish_date.localeCompare(b.publish_date));
  }

  return all
    .filter((e) => e.status === 'published' && e.publish_date <= today)
    .sort((a, b) => a.publish_date.localeCompare(b.publish_date));
}

export async function getAllEntriesForAuthor(): Promise<Entry[]> {
  // 1. Tenta buscar no PostgreSQL persistente da VPS
  const remote = await remoteQuery<Entry[]>('diary:getAll', {});
  if (remote && Array.isArray(remote)) {
    writeJsonFile(remote);
    return remote;
  }

  // 2. Fallback JSON local
  const all = readJsonFile();
  return all.sort((a, b) => b.publish_date.localeCompare(a.publish_date));
}

export async function getEntryById(id: string): Promise<Entry | null> {
  const remote = await remoteQuery<Entry>('diary:getById', { id });
  if (remote && remote.id) return remote;

  const all = readJsonFile();
  return all.find((e) => e.id === id) || null;
}

export async function createEntry(data: {
  title?: string;
  content: string;
  image_url?: string | null;
  image_urls?: string[];
  video_links?: string[];
  audio_url?: string | null;
  mood?: string | null;
  publish_date?: string;
  status?: 'draft' | 'published';
  author_role?: DiaryRole;
}): Promise<Entry> {
  const publishDate = data.publish_date || getTodayFortaleza();
  const status = data.status || 'published';
  const authorRole = data.author_role || 'owner';
  const title = data.title?.trim() || null;
  const content = (data.content || '').trim();
  const imageUrls = Array.isArray(data.image_urls)
    ? data.image_urls.map((u) => u.trim()).filter(Boolean)
    : (data.image_url?.trim() ? [data.image_url.trim()] : []);
  const imageUrl = imageUrls[0] || null;
  const videoLinks = Array.isArray(data.video_links)
    ? data.video_links.map((u) => u.trim()).filter(Boolean)
    : [];
  const audioUrl = data.audio_url?.trim() || null;
  const mood = data.mood?.trim() || null;
  const id = `entry_${Date.now()}_${Math.random().toString(36).substring(2, 9)}`;

  // 1. Persiste no banco remoto
  const remote = await remoteMutation<Entry>('diary:create', {
    id,
    title,
    content,
    image_url: imageUrl,
    image_urls: imageUrls,
    video_links: videoLinks,
    audio_url: audioUrl,
    mood,
    publish_date: publishDate,
    status,
    author_role: authorRole,
  });

  if (remote && remote.id) {
    const all = readJsonFile();
    all.unshift(remote);
    writeJsonFile(all);
    return remote;
  }

  assertRemoteOrDev('createEntry');
  // 2. Fallback local (apenas dev)
  const all = readJsonFile();
  const newEntry: Entry = {
    id,
    title,
    content,
    image_url: imageUrl,
    image_urls: imageUrls,
    video_links: videoLinks,
    audio_url: audioUrl,
    mood,
    publish_date: publishDate,
    status,
    author_role: authorRole,
    read_at: null,
    liked: false,
    created_at: new Date().toISOString(),
    updated_at: new Date().toISOString(),
  };
  all.unshift(newEntry);
  writeJsonFile(all);
  return newEntry;
}

export async function updateEntry(
  id: string,
  data: {
    title?: string | null;
    content?: string;
    image_url?: string | null;
    image_urls?: string[];
    video_links?: string[];
    audio_url?: string | null;
    mood?: string | null;
    publish_date?: string;
    status?: 'draft' | 'published';
    requester_role?: DiaryRole;
  }
): Promise<Entry | null> {
  // 1. Persiste no banco remoto
  const remote = await remoteMutation<Entry>('diary:update', {
    id,
    title: data.title !== undefined ? data.title : undefined,
    content: data.content !== undefined ? data.content : undefined,
    image_url: data.image_url !== undefined ? data.image_url : undefined,
    image_urls: data.image_urls !== undefined ? data.image_urls : undefined,
    video_links: data.video_links !== undefined ? data.video_links : undefined,
    audio_url: data.audio_url !== undefined ? data.audio_url : undefined,
    mood: data.mood !== undefined ? data.mood : undefined,
    publish_date: data.publish_date !== undefined ? data.publish_date : undefined,
    status: data.status !== undefined ? data.status : undefined,
    requester_role: data.requester_role,
  });

  if (remote && remote.id) {
    const all = readJsonFile().map((e) => (e.id === id ? remote : e));
    writeJsonFile(all);
    return remote;
  }

  assertRemoteOrDev('updateEntry');
  // 2. Fallback local (apenas dev)
  const all = readJsonFile();
  const idx = all.findIndex((e) => e.id === id);
  if (idx === -1) return null;

  // Validação local de autoria
  if (data.requester_role && all[idx].author_role !== data.requester_role) {
    throw new Error('Permissão negada');
  }

  all[idx] = {
    ...all[idx],
    ...(data.title !== undefined ? { title: data.title } : {}),
    ...(data.content !== undefined ? { content: data.content } : {}),
    ...(data.image_url !== undefined ? { image_url: data.image_url } : {}),
    ...(data.image_urls !== undefined ? { image_urls: data.image_urls, image_url: data.image_urls[0] || null } : {}),
    ...(data.video_links !== undefined ? { video_links: data.video_links } : {}),
    ...(data.audio_url !== undefined ? { audio_url: data.audio_url } : {}),
    ...(data.mood !== undefined ? { mood: data.mood } : {}),
    ...(data.publish_date ? { publish_date: data.publish_date } : {}),
    ...(data.status ? { status: data.status } : {}),
    updated_at: new Date().toISOString(),
  };
  writeJsonFile(all);
  return all[idx];
}

export async function addNoteToEntry(
  entryId: string,
  content: string,
  authorRole: DiaryRole,
  audioUrl?: string | null,
  imageUrl?: string | null,
  reply?: {
    reply_to_id?: string | null;
    reply_preview?: string | null;
    reply_author_role?: DiaryRole | null;
  }
): Promise<Entry | null> {
  const remote = await remoteMutation<{ entry: Entry }>('diary:addNote', {
    entry_id: entryId,
    content,
    audio_url: audioUrl || null,
    image_url: imageUrl || null,
    author_role: authorRole,
    reply_to_id: reply?.reply_to_id || null,
    reply_preview: reply?.reply_preview || null,
    reply_author_role: reply?.reply_author_role || null,
  });

  if (remote?.entry?.id) {
    const all = readJsonFile().map((e) => (e.id === entryId ? remote.entry : e));
    writeJsonFile(all);
    return remote.entry;
  }

  assertRemoteOrDev('addNoteToEntry');
  // Fallback local (apenas dev)
  const all = readJsonFile();
  const idx = all.findIndex((e) => e.id === entryId);
  if (idx === -1) return null;

  const note = {
    id: `note_${Date.now()}_${Math.random().toString(36).substring(2, 8)}`,
    author_role: authorRole,
    content,
    audio_url: audioUrl || null,
    image_url: imageUrl || null,
    reply_to_id: reply?.reply_to_id || null,
    reply_preview: reply?.reply_preview || null,
    reply_author_role: reply?.reply_author_role || null,
    seen_by: [authorRole],
    created_at: new Date().toISOString(),
  };

  const updatedNotes = [...(all[idx].notes || []), note];
  all[idx] = {
    ...all[idx],
    notes: updatedNotes,
    updated_at: new Date().toISOString(),
  };
  writeJsonFile(all);
  return all[idx];
}

export async function deleteNoteFromEntry(
  entryId: string,
  noteId: string,
  requesterRole?: DiaryRole
): Promise<Entry | null> {
  const remote = await remoteMutation<{ entry: Entry }>('diary:deleteNote', {
    entry_id: entryId,
    note_id: noteId,
    requester_role: requesterRole,
  });

  if (remote?.entry?.id) {
    const all = readJsonFile().map((e) => (e.id === entryId ? remote.entry : e));
    writeJsonFile(all);
    return remote.entry;
  }

  assertRemoteOrDev('addNoteToEntry');
  // Fallback local (apenas dev)
  const all = readJsonFile();
  const idx = all.findIndex((e) => e.id === entryId);
  if (idx === -1) return null;

  const updatedNotes = (all[idx].notes || []).filter((n) => {
    if (n.id === noteId) {
      if (requesterRole && n.author_role !== requesterRole) return true;
      return false;
    }
    return true;
  });

  all[idx] = {
    ...all[idx],
    notes: updatedNotes,
    updated_at: new Date().toISOString(),
  };
  writeJsonFile(all);
  return all[idx];
}

export async function updateNoteInEntry(
  entryId: string,
  noteId: string,
  data: { content: string; audio_url?: string | null; image_url?: string | null },
  requesterRole?: DiaryRole
): Promise<Entry | null> {
  const remote = await remoteMutation<{ entry: Entry }>('diary:updateNote', {
    entry_id: entryId,
    note_id: noteId,
    content: data.content,
    audio_url: data.audio_url || null,
    image_url: data.image_url || null,
    requester_role: requesterRole,
  });

  if (remote?.entry?.id) {
    const all = readJsonFile().map((e) => (e.id === entryId ? remote.entry : e));
    writeJsonFile(all);
    return remote.entry;
  }

  assertRemoteOrDev('addNoteToEntry');
  // Fallback local (apenas dev)
  const all = readJsonFile();
  const idx = all.findIndex((e) => e.id === entryId);
  if (idx === -1) return null;

  const updatedNotes = (all[idx].notes || []).map((n) => {
    if (n.id !== noteId) return n;
    if (requesterRole && n.author_role !== requesterRole) return n;
    return {
      ...n,
      content: data.content,
      audio_url: data.audio_url || null,
      image_url: data.image_url || null,
      edited_at: new Date().toISOString(),
    };
  });

  all[idx] = {
    ...all[idx],
    notes: updatedNotes,
    updated_at: new Date().toISOString(),
  };
  writeJsonFile(all);
  return all[idx];
}

export async function toggleNoteLikeInEntry(
  entryId: string,
  noteId: string,
  role: DiaryRole
): Promise<Entry | null> {
  const remote = await remoteMutation<{ entry: Entry }>('diary:toggleNoteLike', {
    entry_id: entryId,
    note_id: noteId,
    role,
  });

  if (remote?.entry?.id) {
    const all = readJsonFile().map((e) => (e.id === entryId ? remote.entry : e));
    writeJsonFile(all);
    return remote.entry;
  }

  assertRemoteOrDev('toggleNoteLikeInEntry');
  const all = readJsonFile();
  const idx = all.findIndex((e) => e.id === entryId);
  if (idx === -1) return null;

  const updatedNotes = (all[idx].notes || []).map((n) => {
    if (n.id !== noteId) return n;
    const likes = Array.isArray(n.likes) ? n.likes : [];
    const nextLikes = likes.includes(role) ? likes.filter((r) => r !== role) : [...likes, role];
    return { ...n, likes: nextLikes };
  });

  all[idx] = {
    ...all[idx],
    notes: updatedNotes,
    updated_at: new Date().toISOString(),
  };
  writeJsonFile(all);
  return all[idx];
}

export async function markNotesSeenInEntry(
  entryId: string,
  role: DiaryRole
): Promise<Entry | null> {
  const remote = await remoteMutation<{ entry: Entry }>('diary:markNotesSeen', {
    entry_id: entryId,
    role,
  });

  if (remote?.entry?.id) {
    const all = readJsonFile().map((e) => (e.id === entryId ? remote.entry : e));
    writeJsonFile(all);
    return remote.entry;
  }

  assertRemoteOrDev('markNotesSeenInEntry');
  const all = readJsonFile();
  const idx = all.findIndex((e) => e.id === entryId);
  if (idx === -1) return null;

  const updatedNotes = (all[idx].notes || []).map((n) => {
    const seen = Array.isArray(n.seen_by) ? n.seen_by : [n.author_role];
    return seen.includes(role) ? n : { ...n, seen_by: [...seen, role] };
  });

  all[idx] = {
    ...all[idx],
    notes: updatedNotes,
    updated_at: new Date().toISOString(),
  };
  writeJsonFile(all);
  return all[idx];
}


export async function transferNoteBetweenEntries(
  sourceEntryId: string,
  targetEntryId: string,
  noteId: string,
  requesterRole?: DiaryRole
): Promise<{ source: Entry; target: Entry } | null> {
  const remote = await remoteMutation<{ source: Entry; target: Entry }>('diary:transferNote', {
    source_entry_id: sourceEntryId,
    target_entry_id: targetEntryId,
    note_id: noteId,
    requester_role: requesterRole,
  });

  if (remote?.source?.id && remote?.target?.id) {
    const all = readJsonFile().map((e) => {
      if (e.id === sourceEntryId) return remote.source;
      if (e.id === targetEntryId) return remote.target;
      return e;
    });
    writeJsonFile(all);
    return remote;
  }

  assertRemoteOrDev('transferNoteBetweenEntries');

  // Fallback local (apenas dev)
  const all = readJsonFile();
  const sIdx = all.findIndex((e) => e.id === sourceEntryId);
  const tIdx = all.findIndex((e) => e.id === targetEntryId);
  if (sIdx === -1 || tIdx === -1) return null;

  const noteToMove = (all[sIdx].notes || []).find((n) => n.id === noteId);
  if (!noteToMove) return null;
  if (requesterRole && noteToMove.author_role !== requesterRole) return null;

  all[sIdx] = {
    ...all[sIdx],
    notes: (all[sIdx].notes || []).filter((n) => n.id !== noteId),
    updated_at: new Date().toISOString(),
  };
  all[tIdx] = {
    ...all[tIdx],
    notes: [...(all[tIdx].notes || []), noteToMove],
    updated_at: new Date().toISOString(),
  };
  writeJsonFile(all);
  return { source: all[sIdx], target: all[tIdx] };
}

export async function deleteEntry(id: string, requester_role?: DiaryRole): Promise<boolean> {
  // 1. Remove no banco remoto
  await remoteMutation<{ success: boolean }>('diary:delete', { id, requester_role });

  // 2. Remove do fallback local
  const all = readJsonFile().filter((e) => {
    if (e.id === id) {
      if (requester_role && e.author_role !== requester_role) return true;
      return false;
    }
    return true;
  });
  writeJsonFile(all);
  return true;
}

export async function interactWithEntry(
  id: string,
  interaction: { liked?: boolean; reaction?: string | null },
  requester_role?: DiaryRole
): Promise<Entry | null> {
  // 1. Atualiza no banco remoto
  const remote = await remoteMutation<Entry>('diary:interact', {
    id,
    liked: interaction.liked,
    reaction: interaction.reaction,
    requester_role,
  });

  if (remote && remote.id) {
    const all = readJsonFile().map((e) => (e.id === id ? remote : e));
    writeJsonFile(all);
    return remote;
  }

  assertRemoteOrDev('updateEntry');
  // 2. Fallback local (apenas dev)
  const now = new Date();
  const all = readJsonFile();
  const idx = all.findIndex((e) => e.id === id);
  if (idx === -1) return null;

  if (requester_role && all[idx].author_role === requester_role) {
    return null; // Não pode curtir a própria carta
  }

  all[idx] = {
    ...all[idx],
    read_at: all[idx].read_at || now.toISOString(),
    liked: interaction.liked !== undefined ? interaction.liked : all[idx].liked,
    reaction: interaction.reaction !== undefined ? interaction.reaction : all[idx].reaction,
    updated_at: now.toISOString(),
  };
  writeJsonFile(all);
  return all[idx];
}

