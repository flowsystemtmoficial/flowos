export type LoginCtInfo = {
  subdomain: string;
  customDomain?: string;
  customDomainStatus?: "pending" | "active" | "none";
};

export type AuthSessionResponse = {
  token: string;
  userId: string;
  unidade: LoginCtInfo | null;
  mustChangePassword?: boolean;
};
