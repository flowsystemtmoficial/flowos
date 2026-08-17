import type { ServiceAccount } from "firebase-admin";

const SERVICE_ACCOUNT_HINT =
  "No Convex Dashboard, use FCM_SERVICE_ACCOUNT_JSON com o arquivo JSON completo " +
  "(Firebase → Configurações do projeto → Contas de serviço → Gerar nova chave privada). " +
  "Alternativa: defina FCM_PROJECT_ID, FCM_CLIENT_EMAIL e FCM_PRIVATE_KEY.";

/** Formato do arquivo JSON baixado do Firebase (snake_case). */
type GoogleServiceAccountJson = {
  project_id?: string;
  client_email?: string;
  private_key?: string;
};

function validateServiceAccount(account: ServiceAccount): void {
  if (!account.projectId?.trim()) {
    throw new Error(`FCM: project_id ausente no JSON. ${SERVICE_ACCOUNT_HINT}`);
  }
  if (!account.clientEmail?.trim()) {
    throw new Error(`FCM: client_email ausente no JSON. ${SERVICE_ACCOUNT_HINT}`);
  }
  if (!account.privateKey?.trim()) {
    throw new Error(`FCM: private_key ausente no JSON. ${SERVICE_ACCOUNT_HINT}`);
  }
}

function toServiceAccount(raw: GoogleServiceAccountJson): ServiceAccount {
  return {
    projectId: raw.project_id?.trim(),
    clientEmail: raw.client_email?.trim(),
    privateKey: raw.private_key ? normalizePrivateKey(raw.private_key) : undefined,
  };
}

function normalizePrivateKey(value: string): string {
  return value.replace(/\\n/g, "\n").trim();
}

export function loadFcmServiceAccount(): ServiceAccount {
  const rawJson = process.env.FCM_SERVICE_ACCOUNT_JSON?.trim();
  if (rawJson) {
    if (!rawJson.startsWith("{")) {
      throw new Error(
        `FCM_SERVICE_ACCOUNT_JSON inválido: o valor deve começar com "{" (JSON completo da conta de serviço). ` +
          `Parece que foi colado apenas um trecho da chave (ex.: private_key_id). ${SERVICE_ACCOUNT_HINT}`,
      );
    }

    try {
      const parsed = JSON.parse(rawJson) as GoogleServiceAccountJson;
      const account = toServiceAccount(parsed);
      validateServiceAccount(account);
      return account;
    } catch (error) {
      const message = error instanceof Error ? error.message : "JSON inválido";
      throw new Error(
        `FCM_SERVICE_ACCOUNT_JSON não pôde ser interpretado: ${message}. ${SERVICE_ACCOUNT_HINT}`,
      );
    }
  }

  const projectId = process.env.FCM_PROJECT_ID?.trim();
  const clientEmail = process.env.FCM_CLIENT_EMAIL?.trim();
  const privateKeyRaw = process.env.FCM_PRIVATE_KEY?.trim();

  if (projectId && clientEmail && privateKeyRaw) {
    const account: ServiceAccount = {
      projectId,
      clientEmail,
      privateKey: normalizePrivateKey(privateKeyRaw),
    };
    validateServiceAccount(account);
    return account;
  }

  throw new Error(`Credenciais FCM não configuradas no Convex. ${SERVICE_ACCOUNT_HINT}`);
}
