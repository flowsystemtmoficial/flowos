// Tipos e helpers puros compartilhados entre Cliente e Servidor

export type DiaryRole = 'owner' | 'partner';

export interface DiaryNote {
  id: string;
  author_role: DiaryRole;
  content: string;
  audio_url?: string | null;
  image_url?: string | null;
  likes?: DiaryRole[];
  reply_to_id?: string | null;
  reply_preview?: string | null;
  reply_author_role?: DiaryRole | null;
  seen_by?: DiaryRole[];
  created_at: string;
  edited_at?: string | null;
}

export interface Entry {
  id: string;
  title: string | null;
  content: string;
  image_url?: string | null;
  image_urls?: string[];
  video_links?: string[];
  audio_url?: string | null;
  mood?: string | null;
  reaction?: string | null;
  publish_date: string; // YYYY-MM-DD
  status: 'draft' | 'published';
  author_role: 'owner' | 'partner';
  read_at: string | null;
  liked: boolean;
  notes?: DiaryNote[];
  created_at: string;
  updated_at: string;
}

export const DIARY_MOODS = [
  { id: 'saudade', label: 'Saudade', emoji: '💭' },
  { id: 'gratidao', label: 'Gratidão', emoji: '✨' },
  { id: 'carinho', label: 'Carinho', emoji: '🤍' },
  { id: 'risada', label: 'Risada', emoji: '😊' },
  { id: 'orgulho', label: 'Orgulho', emoji: '🌟' },
  { id: 'dia_corrido', label: 'Dia Corrido', emoji: '🌙' },
] as const;

export const DIARY_REACTIONS = ['❤️', '🥹', '✨', '🔥', '🫂'] as const;

export const TIMEZONE = 'America/Fortaleza';

export function getTodayFortaleza(): string {
  try {
    const formatter = new Intl.DateTimeFormat('en-CA', {
      timeZone: TIMEZONE,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
    });
    return formatter.format(new Date()); // Formato YYYY-MM-DD
  } catch {
    return new Date().toISOString().split('T')[0];
  }
}
