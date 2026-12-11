const DEFAULT_BACKEND = "https://api.fgaos.com.br";

export function getFitflowApiUrls(): string[] {
  const configured = process.env.FITFLOW_API_URL?.trim();
  const urls = configured ? [configured, DEFAULT_BACKEND] : [DEFAULT_BACKEND];
  return [...new Set(urls.filter(Boolean))];
}

export async function fitflowQuery<T = unknown>(
  path: string,
  args: Record<string, unknown> = {}
): Promise<T> {
  const urls = getFitflowApiUrls();
  let lastError: unknown;

  for (const base of urls) {
    try {
      const response = await fetch(`${base}/api/query`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ path, args }),
        cache: "no-store",
      });

      const data = await response.json();
      if (!response.ok || data.status === "error") {
        throw new Error(data.errorMessage || `Erro no backend (${response.status})`);
      }

      return data.value as T;
    } catch (err) {
      lastError = err;
    }
  }

  throw lastError instanceof Error ? lastError : new Error("Não foi possível conectar ao backend FitFlow.");
}

export async function fitflowMutation<T = unknown>(
  path: string,
  args: Record<string, unknown> = {},
  token?: string
): Promise<T> {
  const urls = getFitflowApiUrls();
  let lastError: unknown;

  for (const base of urls) {
    try {
      const response = await fetch(`${base}/api/mutation`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          ...(token ? { Authorization: `Bearer ${token}` } : {}),
        },
        body: JSON.stringify({ path, args }),
        cache: "no-store",
      });

      const data = await response.json();
      if (!response.ok || data.status === "error") {
        throw new Error(data.errorMessage || `Erro no backend (${response.status})`);
      }

      return data.value as T;
    } catch (err) {
      lastError = err;
    }
  }

  throw lastError instanceof Error ? lastError : new Error("Não foi possível conectar ao backend FitFlow.");
}
