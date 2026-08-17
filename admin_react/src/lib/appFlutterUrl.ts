/**
 * Retorna a URL base ou com caminho do app Flutter (Web/Mobile).
 * Pode ser customizado pela variável de ambiente VITE_APP_FLUTTER_URL.
 */
export function getAppFlutterUrl(path = ""): string {
  const envUrl = import.meta.env.VITE_APP_FLUTTER_URL;
  if (envUrl) {
    const baseUrl = envUrl.replace(/\/$/, "");
    const cleanPath = path ? (path.startsWith("/") ? path : `/${path}`) : "";
    return `${baseUrl}${cleanPath}`;
  }

  if (typeof window !== "undefined") {
    const hostname = window.location.hostname;
    const protocol = window.location.protocol;

    if (hostname === "localhost" || hostname.endsWith(".localhost") || hostname === "127.0.0.1") {
      const cleanPath = path ? (path.startsWith("/") ? path : `/${path}`) : "";
      return `${protocol}//${hostname}:3000${cleanPath}`;
    }
  }

  const cleanPath = path ? (path.startsWith("/") ? path : `/${path}`) : "";
  return `https://app.fightflowtm.com.br${cleanPath}`;
}

export function navigateToAppFlutter(path = ""): void {
  const url = getAppFlutterUrl(path);
  window.location.href = url;
}
