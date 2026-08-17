export type MemberRoleFilter = "all" | "student" | "instructor" | "admin";

export type MemberPixRetorno = "inadimplentes";

export const MEMBERS_ROUTES = {
  base: "/membros",
  detail: (id: string) => `/membros/${id}`,
  alunos: "/membros?papel=student",
  alunoNovo: "/membros/alunos/novo",
  instrutores: "/membros?papel=instructor",
  instrutorNovo: "/membros/instrutores/novo",
  admins: "/membros?papel=admin",
  aluno: (id: string, referenceMonth?: string) =>
    referenceMonth ? `/membros/${id}?mes=${referenceMonth}` : `/membros/${id}`,
  alunoEdit: (id: string) => `/membros/${id}/edit`,
  instrutor: (id: string) => `/membros/${id}`,
  instrutorEdit: (id: string) => `/membros/${id}/edit`,
  pixPayment: (
    id: string,
    paymentId: string,
    opts?: { referenceMonth?: string; retorno?: MemberPixRetorno },
  ) => {
    const params = new URLSearchParams();
    if (opts?.referenceMonth) params.set("mes", opts.referenceMonth);
    if (opts?.retorno) params.set("retorno", opts.retorno);
    const query = params.toString();
    return `/membros/${id}/pix/${paymentId}${query ? `?${query}` : ""}`;
  },
} as const;

export function isMembersPixPath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return /^\/membros\/[^/]+\/pix\/[^/]+$/.test(pathname);
}

export function getMemberPixBackHref(memberId: string, search: string): string {
  const params = new URLSearchParams(search.startsWith("?") ? search.slice(1) : search);
  if (params.get("retorno") === "inadimplentes") {
    return "/financeiro/inadimplentes";
  }
  const mes = params.get("mes") ?? undefined;
  return MEMBERS_ROUTES.aluno(memberId, mes);
}

export type MembersTab = "alunos" | "instrutores";

export function getMemberRoleFromSearch(search: string): MemberRoleFilter {
  const params = new URLSearchParams(search.startsWith("?") ? search.slice(1) : search);
  const papel = params.get("papel");
  if (papel === "student" || papel === "aluno") return "student";
  if (papel === "instructor" || papel === "instrutor") return "instructor";
  if (papel === "admin" || papel === "administrador") return "admin";
  return "all";
}

export function memberRoleFilterToQuery(role: MemberRoleFilter): string {
  if (role === "all") return "";
  return `?papel=${role}`;
}

export function getMembersTabFromPath(path: string): MembersTab {
  const role = getMemberRoleFromSearch(path.includes("?") ? path.slice(path.indexOf("?")) : "");
  if (role === "instructor") return "instrutores";
  return "alunos";
}

export function isMembersPath(path: string): boolean {
  return path === MEMBERS_ROUTES.base || path.startsWith(`${MEMBERS_ROUTES.base}/`);
}

export function isMembersHubPath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return pathname === MEMBERS_ROUTES.base || pathname === `${MEMBERS_ROUTES.base}/`;
}

export function isMembersSubPagePath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return (
    pathname.startsWith(`${MEMBERS_ROUTES.base}/`) &&
    pathname !== MEMBERS_ROUTES.base &&
    pathname !== `${MEMBERS_ROUTES.base}/`
  );
}

export function memberRoleLabel(role: string): string {
  switch (role) {
    case "student":
      return "Aluno";
    case "instructor":
      return "Instrutor";
    case "admin":
      return "Admin";
    default:
      return role;
  }
}

/** Admin + instrutor (dono da academia) — isento de mensalidade. */
export function isAdminInstructorExempt(roles: string[] | undefined): boolean {
  return Boolean(roles?.includes("admin") && roles?.includes("instructor"));
}
