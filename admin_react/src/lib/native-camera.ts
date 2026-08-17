import { Camera, CameraResultType, CameraSource } from "@capacitor/camera";
import { isNativeApp } from "@/lib/platform";

/**
 * Requests camera permission on native before getUserMedia.
 * Returns true when the app may proceed with WebView camera access.
 */
export async function ensureCameraPermission(): Promise<boolean> {
  if (!isNativeApp()) {
    if (!navigator.mediaDevices?.getUserMedia) return false;
    return true;
  }

  try {
    const status = await Camera.checkPermissions();
    if (status.camera === "granted") return true;
    if (status.camera === "denied") return false;

    const requested = await Camera.requestPermissions({ permissions: ["camera"] });
    return requested.camera === "granted";
  } catch {
    return false;
  }
}

export async function requestCameraAccess(
  constraints: MediaStreamConstraints = {
    video: {
      facingMode: "user",
      width: { ideal: 720 },
      height: { ideal: 960 },
      frameRate: { ideal: 24 },
    },
  },
): Promise<MediaStream | null> {
  const permitted = await ensureCameraPermission();
  if (!permitted || !navigator.mediaDevices?.getUserMedia) {
    return null;
  }

  return navigator.mediaDevices.getUserMedia(constraints);
}

/** Single-frame capture via native camera (fallback for still photos). */
export async function captureNativePhoto(): Promise<string | null> {
  if (!isNativeApp()) return null;

  try {
    const photo = await Camera.getPhoto({
      quality: 90,
      allowEditing: false,
      resultType: CameraResultType.DataUrl,
      source: CameraSource.Camera,
      saveToGallery: false,
    });
    return photo.dataUrl ?? null;
  } catch {
    return null;
  }
}
