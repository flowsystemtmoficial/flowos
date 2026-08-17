/** Base URL for face-api models — local bundle first, CDN fallback. */
const LOCAL_MODEL_URL = "/models/face-api";
const CDN_MODEL_URL = "https://cdn.jsdelivr.net/npm/@vladmandic/face-api@1.7.12/model";

let resolvedModelUrl: string | null = null;

async function probeModelUrl(baseUrl: string): Promise<boolean> {
  try {
    const response = await fetch(`${baseUrl}/tiny_face_detector_model-weights_manifest.json`, {
      method: "HEAD",
    });
    return response.ok;
  } catch {
    return false;
  }
}

export async function getFaceApiModelUrl(): Promise<string> {
  if (resolvedModelUrl) return resolvedModelUrl;

  const localOk = await probeModelUrl(LOCAL_MODEL_URL);
  resolvedModelUrl = localOk ? LOCAL_MODEL_URL : CDN_MODEL_URL;
  return resolvedModelUrl;
}
