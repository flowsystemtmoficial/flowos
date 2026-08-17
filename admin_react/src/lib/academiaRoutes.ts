export const ACADEMIA_ROUTES = {
  base: "/academia",
  turmas: "/academia/turmas",
  turmaNovo: "/academia/turmas/novo",
  turmaDetail: (id: string) => `/academia/turmas/${id}`,
  turmaEdit: (id: string) => `/academia/turmas/${id}/edit`,
  modalidades: "/academia/modalidades",
  modalityNovo: "/academia/modalidades/novo",
  modalityDetail: (key: string) => `/academia/modalidades/${encodeURIComponent(key)}`,
  modalityEdit: (key: string) => `/academia/modalidades/${encodeURIComponent(key)}/edit`,
} as const;

export type AcademiaTab = "overview" | "turmas" | "modalidades";

export function getAcademiaTabFromPath(path: string): AcademiaTab {
  const base = path.split("?")[0] ?? path;
  if (base.startsWith(ACADEMIA_ROUTES.turmas)) return "turmas";
  if (base.startsWith(ACADEMIA_ROUTES.modalidades)) return "modalidades";
  return "overview";
}

export function isAcademiaPath(path: string): boolean {
  const base = path.split("?")[0] ?? path;
  return base === ACADEMIA_ROUTES.base || base.startsWith(`${ACADEMIA_ROUTES.base}/`);
}

export function isAcademiaHubPath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return (
    pathname === ACADEMIA_ROUTES.base ||
    pathname === `${ACADEMIA_ROUTES.base}/` ||
    pathname.startsWith(`${ACADEMIA_ROUTES.base}/`)
  );
}

export function isAcademiaSubPagePath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  const isTurmaDetail =
    pathname.startsWith(`${ACADEMIA_ROUTES.turmas}/`) &&
    pathname !== ACADEMIA_ROUTES.turmas &&
    pathname !== `${ACADEMIA_ROUTES.turmas}/`;
  const isModalityDetail =
    pathname.startsWith(`${ACADEMIA_ROUTES.modalidades}/`) &&
    pathname !== ACADEMIA_ROUTES.modalidades &&
    pathname !== `${ACADEMIA_ROUTES.modalidades}/`;
  return isTurmaDetail || isModalityDetail;
}
