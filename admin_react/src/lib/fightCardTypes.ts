/**
 * Forma mínima da inscrição esperada (subset de `api.events.listRegistrations`).
 * Mantemos tipagem leve para permitir reuso a partir do bracket e da seleção
 * manual em Inscritos sem amarrar a contratos pesados.
 */
export type FightCardRegistration = {
  _id: string;
  guestName?: string | null;
  competitionDivision?: string | null;
  competitionWeightKg?: number | null;
  /** Faixa/graduação informada na inscrição (ex.: "BRANCA"). */
  belt?: string | null;
  /** Equipe/time/Unidade do inscrito. */
  team?: string | null;
  /** Cidade/UF (texto livre) do inscrito. */
  city?: string | null;
  /** Data de nascimento (YYYY-MM-DD) — usada para calcular a idade. */
  birthDate?: string | null;
  /** Altura em cm (ex.: 172 → 1,72 M no card paisagem). */
  competitionHeightCm?: number | null;
  photoUrl?: string | null;
  student?: {
    name?: string | null;
    birthDate?: string | null;
  } | null;
};

export type FightCardEvent = {
  title: string;
  startsAt: number;
  location?: string | null;
  /** Subtítulo do card (ex.: "2ª edição"). */
  cardEdition?: string | null;
};

export type FightCardCT = {
  name: string;
  logoUrl?: string | null;
};

export type FightCardSponsor = {
  name?: string;
  url: string | null;
};

export type CompetitorInput = {
  name: string;
  photoUrl?: string | null;
  weightKg?: number;
  division?: string;
  team?: string;
  city?: string;
  ageYears?: number;
  belt?: string;
  /** Altura em cm (card paisagem). */
  heightCm?: number;
};
