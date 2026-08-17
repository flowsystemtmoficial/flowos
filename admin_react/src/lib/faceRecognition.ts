import type * as FaceApi from "@vladmandic/face-api";
import type { Id } from "@convex/_generated/dataModel";

export const MODEL_URL = "https://cdn.jsdelivr.net/npm/@vladmandic/face-api@1.7.12/model";

/** Presença ao vivo (câmera, rosto perto). */
export const FACE_MATCHER_THRESHOLD = 0.55;
export const LOW_CONFIDENCE_DISTANCE = 0.45;

/** Foto de treino: rostos menores/ângulos diferentes do cadastro facial. */
export const PHOTO_GROUP_MATCHER_THRESHOLD = 0.68;
export const PHOTO_LOW_CONFIDENCE_DISTANCE = 0.52;
export const MAX_IMAGE_BYTES = 10 * 1024 * 1024;

/** Passes progressivos para fotos de treino (rostos pequenos / longe). */
const GROUP_PHOTO_DETECTOR_CONFIGS: Array<{
  inputSize: number;
  scoreThreshold: number;
}> = [
  { inputSize: 608, scoreThreshold: 0.35 },
  { inputSize: 608, scoreThreshold: 0.25 },
  { inputSize: 608, scoreThreshold: 0.15 },
];

type FaceApiModule = typeof import("@vladmandic/face-api");

type FaceDetectionWithDescriptor = FaceApi.WithFaceDescriptor<
  FaceApi.WithFaceLandmarks<{ detection: FaceApi.FaceDetection }>
>;

let faceApiModule: FaceApiModule | null = null;
let modelsLoadPromise: Promise<void> | null = null;

async function getFaceApi(): Promise<FaceApiModule> {
  if (!faceApiModule) {
    faceApiModule = await import("@vladmandic/face-api");
  }
  return faceApiModule;
}

export type StudentForRecognition = {
  _id: Id<"members">;
  name: string;
  paymentStatus: string;
  faceDescriptors: number[][];
};

export type FaceMatchResult = {
  studentId: Id<"members">;
  name: string;
  paymentStatus: string;
  distance: number;
  confidencePercent: number;
  lowConfidence: boolean;
};

export type PhotoAnalysisResult = {
  faceCount: number;
  unmatchedFaceCount: number;
  matches: FaceMatchResult[];
  detection: FaceApi.WithFaceDescriptor<
    FaceApi.WithFaceLandmarks<{ detection: FaceApi.FaceDetection }>
  >[];
};

export async function loadFaceApiModels(): Promise<void> {
  if (!modelsLoadPromise) {
    modelsLoadPromise = (async () => {
      const faceapi = await getFaceApi();
      await Promise.all([
        faceapi.nets.tinyFaceDetector.loadFromUri(MODEL_URL),
        faceapi.nets.faceLandmark68Net.loadFromUri(MODEL_URL),
        faceapi.nets.faceRecognitionNet.loadFromUri(MODEL_URL),
      ]);
    })();
  }
  await modelsLoadPromise;
}

export async function buildFaceMatcher(
  students: StudentForRecognition[],
  threshold = FACE_MATCHER_THRESHOLD,
): Promise<FaceApi.FaceMatcher | null> {
  const faceapi = await getFaceApi();
  const labeledDescriptors = students
    .map((s) => {
      if (!s.faceDescriptors?.length) return null;
      const descriptors = s.faceDescriptors.map((d) => new Float32Array(d));
      return new faceapi.LabeledFaceDescriptors(s._id, descriptors);
    })
    .filter((ld): ld is FaceApi.LabeledFaceDescriptors => ld !== null);

  if (labeledDescriptors.length === 0) return null;
  return new faceapi.FaceMatcher(labeledDescriptors, threshold);
}

function boxIoU(
  a: { x: number; y: number; width: number; height: number },
  b: { x: number; y: number; width: number; height: number },
): number {
  const x1 = Math.max(a.x, b.x);
  const y1 = Math.max(a.y, b.y);
  const x2 = Math.min(a.x + a.width, b.x + b.width);
  const y2 = Math.min(a.y + a.height, b.y + b.height);
  const inter = Math.max(0, x2 - x1) * Math.max(0, y2 - y1);
  if (inter === 0) return 0;
  const union = a.width * a.height + b.width * b.height - inter;
  return inter / union;
}

function mergeDetections(
  existing: FaceDetectionWithDescriptor[],
  incoming: FaceDetectionWithDescriptor[],
): FaceDetectionWithDescriptor[] {
  const merged = [...existing];
  for (const det of incoming) {
    const idx = merged.findIndex((m) => boxIoU(m.detection.box, det.detection.box) > 0.35);
    if (idx === -1) {
      merged.push(det);
    } else if (det.detection.score > merged[idx].detection.score) {
      merged[idx] = det;
    }
  }
  return merged;
}

/** Aumenta a resolução para melhorar rostos pequenos em fotos de grupo. */
function prepareImageForGroupDetection(
  image: HTMLImageElement,
): HTMLImageElement | HTMLCanvasElement {
  const maxSide = Math.max(image.naturalWidth, image.naturalHeight);
  const upscaleFactor = maxSide <= 1400 ? 2 : maxSide <= 2200 ? 1.5 : 1;
  if (upscaleFactor <= 1) return image;

  const canvas = document.createElement("canvas");
  canvas.width = Math.round(image.naturalWidth * upscaleFactor);
  canvas.height = Math.round(image.naturalHeight * upscaleFactor);
  const ctx = canvas.getContext("2d");
  if (!ctx) return image;

  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
  return canvas;
}

function getInputDimensions(input: HTMLImageElement | HTMLCanvasElement): {
  width: number;
  height: number;
} {
  if (input instanceof HTMLCanvasElement) {
    return { width: input.width, height: input.height };
  }
  return { width: input.naturalWidth, height: input.naturalHeight };
}

function filterPlausibleFaces(
  detections: FaceDetectionWithDescriptor[],
  imageWidth: number,
  imageHeight: number,
): FaceDetectionWithDescriptor[] {
  const minSide = Math.min(imageWidth, imageHeight) * 0.006;
  return detections.filter(
    (d) => d.detection.box.width >= minSide && d.detection.box.height >= minSide,
  );
}

async function runGroupPhotoDetection(
  input: HTMLImageElement | HTMLCanvasElement,
): Promise<FaceDetectionWithDescriptor[]> {
  const faceapi = await getFaceApi();
  let merged: FaceDetectionWithDescriptor[] = [];

  for (const config of GROUP_PHOTO_DETECTOR_CONFIGS) {
    const options = new faceapi.TinyFaceDetectorOptions(config);
    const batch = await faceapi
      .detectAllFaces(input, options)
      .withFaceLandmarks()
      .withFaceDescriptors();
    merged = mergeDetections(merged, batch);
    if (merged.length >= 8) break;
  }

  return merged;
}

function loadImageFromFile(file: File): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => {
      URL.revokeObjectURL(url);
      resolve(img);
    };
    img.onerror = () => {
      URL.revokeObjectURL(url);
      reject(new Error("Não foi possível carregar a imagem."));
    };
    img.src = url;
  });
}

export async function detectFacesInImage(file: File): Promise<FaceDetectionWithDescriptor[]> {
  if (file.size > MAX_IMAGE_BYTES) {
    throw new Error("A imagem deve ter no máximo 10 MB.");
  }

  const allowed = ["image/jpeg", "image/png", "image/webp"];
  if (!allowed.includes(file.type)) {
    throw new Error("Formato inválido. Use JPEG, PNG ou WebP.");
  }

  await loadFaceApiModels();
  const faceapi = await getFaceApi();
  const image = await loadImageFromFile(file);
  const detectionInput = prepareImageForGroupDetection(image);
  const inputDims = getInputDimensions(detectionInput);

  let detections = await runGroupPhotoDetection(detectionInput);
  detections = filterPlausibleFaces(detections, inputDims.width, inputDims.height);

  if (detectionInput !== image && detections.length > 0) {
    detections = faceapi.resizeResults(detections, {
      width: image.naturalWidth,
      height: image.naturalHeight,
    }) as FaceDetectionWithDescriptor[];
  }

  return detections;
}

export function matchFacesToStudents(
  detections: FaceApi.WithFaceDescriptor<
    FaceApi.WithFaceLandmarks<{ detection: FaceApi.FaceDetection }>
  >[],
  matcher: FaceApi.FaceMatcher,
  studentsById: Map<Id<"members">, StudentForRecognition>,
  lowConfidenceDistance = LOW_CONFIDENCE_DISTANCE,
): PhotoAnalysisResult {
  const bestByStudent = new Map<Id<"members">, FaceMatchResult>();
  let unmatchedFaceCount = 0;

  for (const detection of detections) {
    const match = matcher.findBestMatch(detection.descriptor);
    if (match.label === "unknown") {
      unmatchedFaceCount += 1;
      continue;
    }

    const studentId = match.label as Id<"members">;
    const student = studentsById.get(studentId);
    if (!student) {
      unmatchedFaceCount += 1;
      continue;
    }

    const confidencePercent = Math.round((1 - match.distance) * 100);
    const candidate: FaceMatchResult = {
      studentId,
      name: student.name,
      paymentStatus: student.paymentStatus,
      distance: match.distance,
      confidencePercent,
      lowConfidence: match.distance > lowConfidenceDistance,
    };

    const existing = bestByStudent.get(studentId);
    if (!existing || match.distance < existing.distance) {
      bestByStudent.set(studentId, candidate);
    }
  }

  const matches = [...bestByStudent.values()].sort(
    (a, b) => b.confidencePercent - a.confidencePercent,
  );

  return {
    faceCount: detections.length,
    unmatchedFaceCount,
    matches,
    detection: detections,
  };
}

export async function analyzePhotoAttendance(
  file: File,
  students: StudentForRecognition[],
): Promise<PhotoAnalysisResult> {
  const detections = await detectFacesInImage(file);
  if (detections.length === 0) {
    throw new Error(
      "Nenhum rosto detectado na foto. Em fotos de grupo, aproxime o rosto ou use uma imagem em que os alunos apareçam maiores (peito para cima).",
    );
  }

  const matcher = await buildFaceMatcher(students, PHOTO_GROUP_MATCHER_THRESHOLD);
  if (!matcher) {
    throw new Error(
      "Nenhum aluno com Face ID cadastrado. Cadastre a biometria antes de usar este recurso.",
    );
  }

  const studentsById = new Map(students.map((s) => [s._id, s]));
  return matchFacesToStudents(detections, matcher, studentsById, PHOTO_LOW_CONFIDENCE_DISTANCE);
}

export async function drawFaceBoxesOnCanvas(
  canvas: HTMLCanvasElement,
  image: HTMLImageElement,
  detections: FaceApi.WithFaceDescriptor<
    FaceApi.WithFaceLandmarks<{ detection: FaceApi.FaceDetection }>
  >[],
  matchedStudentIds: Set<string>,
  matcher: FaceApi.FaceMatcher,
): Promise<void> {
  const faceapi = await getFaceApi();
  const ctx = canvas.getContext("2d");
  if (!ctx) return;

  canvas.width = image.naturalWidth;
  canvas.height = image.naturalHeight;
  ctx.drawImage(image, 0, 0);

  const displaySize = { width: canvas.width, height: canvas.height };
  const resized = faceapi.resizeResults(detections, displaySize);

  for (const result of resized) {
    const match = matcher.findBestMatch(result.descriptor);
    const isKnown = match.label !== "unknown" && matchedStudentIds.has(match.label);

    const box = result.detection.box;
    ctx.strokeStyle = isKnown ? "#22c55e" : "#ef4444";
    ctx.lineWidth = 3;
    ctx.strokeRect(box.x, box.y, box.width, box.height);
  }
}
