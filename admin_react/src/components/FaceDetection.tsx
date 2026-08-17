import React, { useEffect, useRef, useState } from "react";
import * as faceapi from "@vladmandic/face-api";
import { Camera, CameraOff, Loader2 } from "lucide-react";
import { Button } from "./ui/button";
import { Badge } from "./ui/badge";
import { Card, CardContent, CardHeader, CardTitle } from "./ui/card";
import { toast } from "@/hooks/use-toast";
import { cn } from "@/lib/utils";
import { getFaceApiModelUrl } from "@/lib/face-api-models";
import { requestCameraAccess } from "@/lib/native-camera";

interface FaceDetectionProps {
  onDetection?: (detections: faceapi.FaceDetection[]) => void;
  onFaceDescriptor?: (descriptor: Float32Array) => void;
  onCapture?: (descriptor: Float32Array, image: string) => void;
  onExpressions?: (expressions: faceapi.FaceExpressions) => void;
  isCapturing?: boolean;
  captureProgress?: number;
  captureTotal?: number;
  showLandmarks?: boolean;
  showExpressions?: boolean;
  autoCapture?: boolean;
  /** Inicia a câmera assim que os modelos carregarem (ex.: fluxo de cadastro). */
  autoStartCamera?: boolean;
  /** Layout sem card/header — ocupa largura total (mobile). */
  embedded?: boolean;
  className?: string;
  aspectRatio?: string;
}

export const FaceDetection: React.FC<FaceDetectionProps> = ({
  onDetection,
  onFaceDescriptor,
  onCapture,
  onExpressions,
  isCapturing = false,
  captureProgress = 0,
  captureTotal = 5,
  showLandmarks = false,
  showExpressions = false,
  autoCapture = false,
  autoStartCamera = false,
  embedded = false,
  className,
  aspectRatio = "aspect-video",
}) => {
  const videoRef = useRef<HTMLVideoElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const [isModelsLoaded, setIsModelsLoaded] = useState(false);
  const [isCameraActive, setIsCameraActive] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [faceStatus, setFaceStatus] = useState<string>("Posicione o rosto");
  const lastFaceStatusRef = useRef<string>("Posicione o rosto");

  type FaceAngle = "front" | "left" | "right" | "up" | "down" | "none";

  const requestRef = useRef<number>(0);
  const lastDescriptorRef = useRef<Float32Array | null>(null);
  const lastCaptureTimeRef = useRef<number>(0);
  const lastDetectionTimeRef = useRef<number>(0);
  const captureProgressRef = useRef(captureProgress);

  useEffect(() => {
    captureProgressRef.current = captureProgress;
  }, [captureProgress]);

  useEffect(() => {
    const loadModels = async () => {
      try {
        setIsLoading(true);
        const modelUrl = await getFaceApiModelUrl();
        await Promise.all([
          faceapi.nets.tinyFaceDetector.loadFromUri(modelUrl),
          faceapi.nets.faceLandmark68Net.loadFromUri(modelUrl),
          faceapi.nets.faceRecognitionNet.loadFromUri(modelUrl),
          faceapi.nets.faceExpressionNet.loadFromUri(modelUrl),
        ]);
        setIsModelsLoaded(true);
        console.log("Modelos carregados com sucesso");
      } catch (error) {
        console.error("Erro ao carregar modelos:", error);
        toast({ variant: "destructive", title: "Erro ao carregar modelos de detecção facial" });
      } finally {
        setIsLoading(false);
      }
    };

    loadModels();

    return () => {
      if (requestRef.current) {
        cancelAnimationFrame(requestRef.current);
      }
      stopCamera();
    };
  }, []);

  const isCameraActiveRef = useRef(false);

  const startCamera = async () => {
    if (isCameraActiveRef.current) return;
    try {
      setIsLoading(true);
      const stream = await requestCameraAccess({
        video: {
          width: { ideal: embedded ? 720 : 640 },
          height: { ideal: embedded ? 960 : 480 },
          facingMode: "user",
          frameRate: { ideal: 24 },
        },
      });

      if (!stream) {
        throw new Error("Permissão de câmera negada");
      }

      if (videoRef.current) {
        videoRef.current.srcObject = stream;
        await videoRef.current.play();
        isCameraActiveRef.current = true;
        setIsCameraActive(true);
        startDetection();
      }
    } catch (error) {
      console.error("Erro ao acessar câmera:", error);
      toast({
        variant: "destructive",
        title: "Erro ao acessar a câmera. Verifique as permissões.",
      });
    } finally {
      setIsLoading(false);
    }
  };

  useEffect(() => {
    const shouldStart =
      isModelsLoaded && !isCameraActiveRef.current && (autoStartCamera || isCapturing);
    if (shouldStart) {
      void startCamera();
    }
  }, [isModelsLoaded, autoStartCamera, isCapturing]);

  const stopCamera = () => {
    isCameraActiveRef.current = false;
    if (videoRef.current && videoRef.current.srcObject) {
      const stream = videoRef.current.srcObject as MediaStream;
      stream.getTracks().forEach((track) => track.stop());
      videoRef.current.srcObject = null;
      setIsCameraActive(false);
      if (requestRef.current) {
        cancelAnimationFrame(requestRef.current);
      }

      if (canvasRef.current) {
        const ctx = canvasRef.current.getContext("2d");
        ctx?.clearRect(0, 0, canvasRef.current.width, canvasRef.current.height);
      }
    }
  };

  const drawCorners = (
    ctx: CanvasRenderingContext2D,
    box: { x: number; y: number; width: number; height: number },
    size = 20,
    color = "#fb923c",
  ) => {
    const { x, y, width: w, height: h } = box;
    ctx.strokeStyle = color;
    ctx.lineWidth = 3;

    ctx.beginPath();
    ctx.moveTo(x, y + size);
    ctx.lineTo(x, y);
    ctx.lineTo(x + size, y);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(x + w - size, y);
    ctx.lineTo(x + w, y);
    ctx.lineTo(x + w, y + size);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(x, y + h - size);
    ctx.lineTo(x, y + h);
    ctx.lineTo(x + size, y + h);
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(x + w - size, y + h);
    ctx.lineTo(x + w, y + h);
    ctx.lineTo(x + w, y + h - size);
    ctx.stroke();
  };

  const startDetection = () => {
    const video = videoRef.current;
    const canvas = canvasRef.current;
    if (!video || !canvas) return;

    const detect = async () => {
      if (!isCameraActiveRef.current || !video || !canvas) return;

      if (video.paused || video.ended || video.readyState < 2) {
        requestRef.current = requestAnimationFrame(detect);
        return;
      }

      const displayWidth = video.offsetWidth;
      const displayHeight = video.offsetHeight;

      if (canvas.width !== displayWidth || canvas.height !== displayHeight) {
        canvas.width = displayWidth;
        canvas.height = displayHeight;
      }

      const now = Date.now();
      // Limita a detecção a cada 100ms (10 FPS) para poupar CPU/Bateria no tablet
      if (now - lastDetectionTimeRef.current < 100) {
        requestRef.current = requestAnimationFrame(detect);
        return;
      }
      lastDetectionTimeRef.current = now;

      try {
        const ctx = canvas.getContext("2d", { willReadFrequently: true });
        if (ctx) {
          // Usando Tiny Face Detector para performance superior em dispositivos móveis
          const options = new faceapi.TinyFaceDetectorOptions({
            inputSize: 224, // Equilíbrio entre performance e precisão
            scoreThreshold: 0.5,
          });

          const result = await faceapi
            .detectSingleFace(video, options)
            .withFaceLandmarks()
            .withFaceExpressions()
            .withFaceDescriptor();

          if (result) {
            // Limpa apenas se houver resultado para desenhar, mantendo o rastro anterior se falhar um frame
            ctx.clearRect(0, 0, canvas.width, canvas.height);

            const resized = faceapi.resizeResults(result, {
              width: canvas.width,
              height: canvas.height,
            });

            lastDescriptorRef.current = result.descriptor;

            // Estimar ângulo para feedback
            const landmarks = resized.landmarks;
            const nose = landmarks.getNose()[3];
            const leftEye = landmarks.getLeftEye()[0];
            const rightEye = landmarks.getRightEye()[3];
            const topNose = landmarks.getNose()[0];

            const eyeDist = rightEye.x - leftEye.x;
            const nosePos = (nose.x - leftEye.x) / eyeDist;
            const verticalPos = (nose.y - topNose.y) / eyeDist;

            let detectedAngle: FaceAngle = "front";
            if (nosePos < 0.35) detectedAngle = "right";
            else if (nosePos > 0.65) detectedAngle = "left";
            else if (verticalPos < 0.4) detectedAngle = "up";
            else if (verticalPos > 0.8) detectedAngle = "down";

            const statusMap: Record<FaceAngle, string> = {
              front: "Olhe para FRENTE",
              left: "Vire para a ESQUERDA",
              right: "Vire para a DIREITA",
              up: "Olhe para CIMA",
              down: "Olhe para BAIXO",
              none: "Posicione o rosto",
            };

            const newStatus = statusMap[detectedAngle];
            if (lastFaceStatusRef.current !== newStatus) {
              lastFaceStatusRef.current = newStatus;
              setFaceStatus(newStatus);
            }

            // Auto-captura por ângulo (frente → esquerda → direita → cima → baixo)
            const progress = captureProgressRef.current;
            if (
              isCapturing &&
              autoCapture &&
              onCapture &&
              lastDescriptorRef.current &&
              progress < captureTotal
            ) {
              const timeSinceLastCapture = now - lastCaptureTimeRef.current;
              const targetAngles: FaceAngle[] = ["front", "left", "right", "up", "down"];
              const currentTarget = targetAngles[progress];
              const holdMs = embedded ? 1200 : 2000;

              if (
                detectedAngle === currentTarget &&
                timeSinceLastCapture > holdMs &&
                result.detection.score > 0.55
              ) {
                lastCaptureTimeRef.current = now;
                captureFrame();
              }
            }

            // Desenhar apenas os cantos (mais leve que a malha completa)
            const color = isCapturing ? "#3b82f6" : "#fb923c";
            drawCorners(ctx, resized.detection.box, 20, color);

            if (showLandmarks) {
              faceapi.draw.drawFaceLandmarks(canvas, resized);
            }

            if (showExpressions) {
              faceapi.draw.drawFaceExpressions(canvas, resized);
            }

            if (onFaceDescriptor && result.descriptor) {
              onFaceDescriptor(result.descriptor);
            }

            if (onExpressions && result.expressions) {
              onExpressions(result.expressions);
            }

            if (onDetection) {
              onDetection([result.detection]);
            }
          } else {
            if (lastFaceStatusRef.current !== "Posicione o rosto") {
              lastFaceStatusRef.current = "Posicione o rosto";
              setFaceStatus("Posicione o rosto");
              ctx.clearRect(0, 0, canvas.width, canvas.height);
            }
            if (onDetection) onDetection([]);
          }
        }
      } catch (error) {
        console.error("Erro no processamento:", error);
      }

      requestRef.current = requestAnimationFrame(detect);
    };

    detect();
  };

  const captureFrame = () => {
    if (!videoRef.current || !lastDescriptorRef.current || !onCapture) return;
    if (captureProgressRef.current >= captureTotal) return;

    const video = videoRef.current;
    const canvas = document.createElement("canvas");
    canvas.width = video.videoWidth;
    canvas.height = video.videoHeight;
    const ctx = canvas.getContext("2d");
    if (ctx) {
      ctx.drawImage(video, 0, 0);
      const imageData = canvas.toDataURL("image/jpeg");
      onCapture(lastDescriptorRef.current, imageData);
      const n = captureProgressRef.current + 1;
      toast({ title: `Captura ${n}/${captureTotal} realizada!` });
    }
  };

  const targetAngleLabels = ["Frente", "Esquerda", "Direita", "Cima", "Baixo"];
  const currentTargetLabel =
    isCapturing && captureProgress < captureTotal ? targetAngleLabels[captureProgress] : null;

  const viewport = (
    <div className={cn("w-full h-full relative", embedded ? "min-h-0" : "")}>
      {!isCameraActive && (
        <div className="absolute inset-0 z-10 text-muted-foreground flex flex-col items-center justify-center gap-2 bg-black/40 backdrop-blur-sm">
          <Camera className="h-12 w-12 opacity-30" />
          <p className="text-sm font-medium">
            {!isModelsLoaded ? "Carregando modelos…" : "Iniciando câmera…"}
          </p>
          {isLoading && <Loader2 className="h-6 w-6 animate-spin text-orange-500" />}
        </div>
      )}

      {isCameraActive && (
        <>
          <div
            className={cn(
              "absolute z-50 flex flex-col gap-2",
              embedded ? "top-3 left-3 right-3" : "top-4 left-4",
            )}
          >
            <Badge
              variant="outline"
              className={cn(
                "text-white border-zinc-700 backdrop-blur-sm w-fit",
                embedded ? "bg-black/70 text-sm py-1.5 px-3" : "bg-black/60",
              )}
            >
              <span
                className={cn(
                  "w-2 h-2 rounded-full mr-2 animate-pulse shrink-0",
                  faceStatus.includes("Posicione") ? "bg-yellow-500" : "bg-green-500",
                )}
              />
              {faceStatus}
            </Badge>

            {isCapturing && (
              <div
                className={cn(
                  "rounded-lg border border-zinc-700 backdrop-blur-sm bg-black/70",
                  embedded ? "p-3 w-full" : "p-2",
                )}
              >
                <div className="flex justify-between text-[10px] text-zinc-400 mb-1">
                  <span>Progresso</span>
                  <span>
                    {captureProgress}/{captureTotal}
                  </span>
                </div>
                <div
                  className={cn(
                    "h-2 bg-zinc-800 rounded-full overflow-hidden",
                    embedded ? "w-full" : "w-32",
                  )}
                >
                  <div
                    className="h-full bg-orange-500 transition-all duration-300"
                    style={{
                      width: `${(captureProgress / captureTotal) * 100}%`,
                    }}
                  />
                </div>
              </div>
            )}
          </div>

          {embedded && currentTargetLabel && autoCapture && (
            <div className="absolute bottom-4 left-3 right-3 z-50 pointer-events-none">
              <p className="text-center text-lg font-black uppercase tracking-widest text-white drop-shadow-lg">
                {currentTargetLabel}
              </p>
              <p className="text-center text-[10px] text-white/80 mt-1 font-medium">
                Mantenha o rosto estável — a foto será tirada automaticamente
              </p>
            </div>
          )}
        </>
      )}

      <video
        ref={videoRef}
        autoPlay
        muted
        playsInline
        className={cn(
          "w-full h-full object-cover block",
          !isCameraActive ? "opacity-0" : "opacity-100",
        )}
      />
      <canvas
        ref={canvasRef}
        className="absolute top-0 left-0 w-full h-full pointer-events-none z-40"
        style={{
          display: isCameraActive ? "block" : "none",
          background: "transparent",
        }}
      />

      {isCameraActive && isCapturing && !autoCapture && (
        <div className="absolute bottom-6 left-1/2 -translate-x-1/2 z-50">
          <Button
            type="button"
            onClick={captureFrame}
            size="lg"
            className="rounded-full h-16 w-16 bg-white hover:bg-zinc-200 text-black border-4 border-orange-500 shadow-xl"
            disabled={faceStatus.includes("Posicione")}
          >
            <Camera className="h-8 w-8" />
          </Button>
        </div>
      )}
    </div>
  );

  if (embedded) {
    return (
      <div
        className={cn("w-full mx-auto overflow-hidden rounded-xl bg-black", aspectRatio, className)}
      >
        {viewport}
      </div>
    );
  }

  return (
    <Card className={cn("w-full max-w-2xl mx-auto overflow-hidden", className)}>
      <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
        <CardTitle className="text-xl font-bold flex items-center gap-2">
          Detecção Facial
          {isLoading && <Loader2 className="h-4 w-4 animate-spin text-muted-foreground" />}
        </CardTitle>
        <div className="flex gap-2">
          {!isCameraActive ? (
            <Button
              onClick={startCamera}
              disabled={!isModelsLoaded || isLoading}
              className="flex items-center gap-2"
            >
              <Camera className="h-4 w-4" />
              Ativar Câmera
            </Button>
          ) : (
            <Button onClick={stopCamera} variant="destructive" className="flex items-center gap-2">
              <CameraOff className="h-4 w-4" />
              Parar Câmera
            </Button>
          )}
        </div>
      </CardHeader>
      <CardContent className={cn("p-0 relative overflow-hidden", aspectRatio)}>
        {viewport}
      </CardContent>
    </Card>
  );
};
