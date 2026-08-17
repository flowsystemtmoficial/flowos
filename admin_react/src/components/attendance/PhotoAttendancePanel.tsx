import { useCallback, useEffect, useRef, useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import type { Id } from "@convex/_generated/dataModel";
import {
  analyzePhotoAttendance,
  buildFaceMatcher,
  drawFaceBoxesOnCanvas,
  loadFaceApiModels,
  PHOTO_GROUP_MATCHER_THRESHOLD,
  type FaceMatchResult,
  type PhotoAnalysisResult,
} from "@/lib/faceRecognition";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { Checkbox } from "@/components/ui/checkbox";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { cn } from "@/lib/utils";
import { toast } from "@/hooks/use-toast";
import { Camera, Loader2, Upload, CheckCircle2, AlertTriangle, RotateCcw } from "lucide-react";

type FlowStep = "idle" | "processing" | "preview" | "confirming" | "done";

export function PhotoAttendancePanel() {
  const { token } = useAuth();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const [step, setStep] = useState<FlowStep>("idle");
  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [analysis, setAnalysis] = useState<PhotoAnalysisResult | null>(null);
  const [selectedIds, setSelectedIds] = useState<Set<Id<"members">>>(new Set());
  const [isDragging, setIsDragging] = useState(false);
  const [previewCanvasReady, setPreviewCanvasReady] = useState(false);

  const students = useQuery(
    api.attendance_admin.getStudentsForPhotoRecognition,
    token ? { token } : "skip",
  );

  const biometrics = useQuery(
    api.attendance_admin.getAdminBiometricDatabase,
    token ? { token } : "skip",
  );

  const registerFromPhoto = useMutation(api.attendance_admin.registerAttendanceFromPhoto);

  const reset = useCallback(() => {
    if (previewUrl) URL.revokeObjectURL(previewUrl);
    setPreviewUrl(null);
    setAnalysis(null);
    setSelectedIds(new Set());
    setPreviewCanvasReady(false);
    setStep("idle");
    if (fileInputRef.current) fileInputRef.current.value = "";
  }, [previewUrl]);

  useEffect(() => {
    if (
      (step !== "preview" && step !== "confirming") ||
      !analysis ||
      !previewUrl ||
      !students?.length
    ) {
      return;
    }

    setPreviewCanvasReady(false);

    const img = new Image();
    img.onload = () => {
      void (async () => {
        const canvas = canvasRef.current;
        const studentsWithBiometrics = students
          .map((s) => {
            const bio = biometrics?.find((b) => b._id === s._id);
            return { ...s, faceDescriptors: bio?.faceDescriptors || [] };
          })
          .filter((s) => s.faceDescriptors.length > 0);

        const matcher = await buildFaceMatcher(
          studentsWithBiometrics,
          PHOTO_GROUP_MATCHER_THRESHOLD,
        );
        if (!canvas || !matcher) return;

        const matchedIds = new Set(analysis.matches.map((m) => m.studentId));
        await drawFaceBoxesOnCanvas(canvas, img, analysis.detection, matchedIds, matcher);
        setPreviewCanvasReady(true);
      })();
    };
    img.src = previewUrl;

    return () => {
      img.onload = null;
    };
  }, [step, analysis, previewUrl, students]);

  const processFile = useCallback(
    async (file: File) => {
      if (!students || !biometrics) {
        toast({ variant: "destructive", title: "Aguarde o carregamento dos alunos com Face ID." });
        return;
      }
      if (students.length === 0 || biometrics.length === 0) {
        toast({
          variant: "destructive",
          title: "Nenhum aluno com Face ID cadastrado. Cadastre a biometria primeiro.",
        });
        return;
      }

      setStep("processing");
      if (previewUrl) URL.revokeObjectURL(previewUrl);
      const url = URL.createObjectURL(file);
      setPreviewUrl(url);

      try {
        await loadFaceApiModels();
        const studentsWithBiometrics = students
          .map((s) => {
            const bio = biometrics.find((b) => b._id === s._id);
            return { ...s, faceDescriptors: bio?.faceDescriptors || [] };
          })
          .filter((s) => s.faceDescriptors.length > 0);

        const result = await analyzePhotoAttendance(file, studentsWithBiometrics);
        setAnalysis(result);

        const initialSelected = new Set<Id<"members">>();
        for (const match of result.matches) {
          if (!match.lowConfidence) {
            initialSelected.add(match.studentId);
          }
        }
        setSelectedIds(initialSelected);
        setStep("preview");
      } catch (error) {
        URL.revokeObjectURL(url);
        setPreviewUrl(null);
        setStep("idle");
        toast({
          variant: "destructive",
          title: error instanceof Error ? error.message : "Erro ao analisar a foto.",
        });
      }
    },
    [students, biometrics, previewUrl],
  );

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (file) void processFile(file);
  };

  const handleDrop = (e: React.DragEvent) => {
    e.preventDefault();
    setIsDragging(false);
    const file = e.dataTransfer.files[0];
    if (file?.type.startsWith("image/")) void processFile(file);
  };

  const toggleStudent = (id: Id<"members">) => {
    setSelectedIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  };

  const handleConfirm = async () => {
    if (!token || selectedIds.size === 0) return;

    setStep("confirming");
    try {
      const result = await registerFromPhoto({
        token,
        studentIds: [...selectedIds],
      });

      const registeredCount = result.registered.length;
      const skippedCount = result.skippedExisting.length;
      const invalidCount = result.invalid.length;

      if (registeredCount > 0) {
        toast({
          title: `${registeredCount} presença${registeredCount > 1 ? "s" : ""} registrada${registeredCount > 1 ? "s" : ""}.`,
        });
      }
      if (skippedCount > 0) {
        toast({
          title: `${skippedCount} aluno${skippedCount > 1 ? "s" : ""} já tinha${skippedCount > 1 ? "m" : ""} presença na última hora.`,
        });
      }
      if (invalidCount > 0) {
        toast({
          variant: "destructive",
          title: `${invalidCount} aluno${invalidCount > 1 ? "s" : ""} inválido${invalidCount > 1 ? "s" : ""}.`,
        });
      }
      if (registeredCount === 0 && skippedCount === 0 && invalidCount === 0) {
        toast({ title: "Nenhuma presença foi registrada." });
      }

      setStep("done");
    } catch (error) {
      setStep("preview");
      toast({
        variant: "destructive",
        title: error instanceof Error ? error.message : "Erro ao registrar presenças.",
      });
    }
  };

  const enrolledCount = students?.length ?? 0;

  return (
    <Card className="bg-zinc-900/40 border-zinc-800/50 backdrop-blur-sm rounded-4xl overflow-hidden">
      <CardHeader>
        <CardTitle className="text-white font-black uppercase italic tracking-tight flex items-center gap-2">
          <Camera className="w-5 h-5 text-orange-500" />
          Presença por foto do treino (Beta)
        </CardTitle>
        <CardDescription className="text-zinc-500">
          Envie uma foto do treino para identificar alunos com Face ID cadastrado. Revise a lista e
          confirme antes de registrar as presenças.
          {enrolledCount > 0 && (
            <span className="block mt-1 text-zinc-600">
              {enrolledCount} aluno{enrolledCount !== 1 ? "s" : ""} com biometria cadastrada.
            </span>
          )}
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-6">
        <input
          ref={fileInputRef}
          type="file"
          accept="image/jpeg,image/png,image/webp"
          className="hidden"
          onChange={handleFileChange}
        />

        {(step === "idle" || step === "processing") && (
          <div
            role="button"
            tabIndex={0}
            className={cn(
              "border-2 border-dashed rounded-3xl p-10 flex flex-col items-center justify-center gap-4 cursor-pointer transition-colors",
              isDragging
                ? "border-orange-500 bg-orange-500/5"
                : "border-zinc-700 hover:border-zinc-500 bg-zinc-950/50",
              step === "processing" && "pointer-events-none opacity-70",
            )}
            onDragOver={(e) => {
              e.preventDefault();
              setIsDragging(true);
            }}
            onDragLeave={() => setIsDragging(false)}
            onDrop={handleDrop}
            onClick={() => fileInputRef.current?.click()}
            onKeyDown={(e) => {
              if (e.key === "Enter" || e.key === " ") {
                e.preventDefault();
                fileInputRef.current?.click();
              }
            }}
          >
            {step === "processing" ? (
              <>
                <Loader2 className="w-12 h-12 text-orange-500 animate-spin" />
                <p className="text-sm font-bold text-zinc-400 uppercase tracking-widest">
                  Analisando foto…
                </p>
              </>
            ) : (
              <>
                <Upload className="w-12 h-12 text-zinc-600" />
                <div className="text-center">
                  <p className="text-white font-bold">Arraste a foto ou clique para selecionar</p>
                  <p className="text-xs text-zinc-500 mt-1">JPEG, PNG ou WebP — até 10 MB</p>
                </div>
              </>
            )}
          </div>
        )}

        {(step === "preview" || step === "confirming" || step === "done") && analysis && (
          <div className="space-y-6">
            <div className="flex flex-wrap gap-3 text-sm">
              <Badge variant="outline" className="border-zinc-700 text-zinc-300">
                {analysis.faceCount} rosto{analysis.faceCount !== 1 ? "s" : ""} na foto
              </Badge>
              <Badge variant="outline" className="border-green-500/30 text-green-500">
                {analysis.matches.length} identificado
                {analysis.matches.length !== 1 ? "s" : ""}
              </Badge>
              {analysis.unmatchedFaceCount > 0 && (
                <Badge variant="outline" className="border-amber-500/30 text-amber-500">
                  {analysis.unmatchedFaceCount} sem match
                </Badge>
              )}
            </div>

            <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
              <div className="rounded-2xl overflow-hidden border border-zinc-800 bg-black min-h-[200px] relative">
                {previewUrl && !previewCanvasReady && (
                  <img
                    src={previewUrl}
                    alt="Foto do treino"
                    className="w-full h-auto max-h-[400px] object-contain"
                  />
                )}
                <canvas
                  ref={canvasRef}
                  className={cn(
                    "w-full h-auto max-h-[400px] object-contain",
                    previewCanvasReady ? "block" : "hidden",
                  )}
                />
              </div>

              <div className="rounded-2xl border border-zinc-800 overflow-hidden">
                <Table>
                  <TableHeader>
                    <TableRow className="border-zinc-800 hover:bg-transparent">
                      <TableHead className="w-10" />
                      <TableHead className="text-zinc-500 text-xs uppercase">Aluno</TableHead>
                      <TableHead className="text-zinc-500 text-xs uppercase">Confiança</TableHead>
                      <TableHead className="text-zinc-500 text-xs uppercase">Financeiro</TableHead>
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {analysis.matches.map((match) => (
                      <MatchRow
                        key={match.studentId}
                        match={match}
                        checked={selectedIds.has(match.studentId)}
                        disabled={step !== "preview"}
                        onToggle={() => toggleStudent(match.studentId)}
                      />
                    ))}
                    {analysis.matches.length === 0 && (
                      <TableRow>
                        <TableCell colSpan={4} className="text-center text-zinc-500 py-8 space-y-2">
                          <p>Nenhum aluno identificado nesta foto.</p>
                          {analysis.unmatchedFaceCount > 0 && (
                            <p className="text-xs text-amber-500/90 max-w-sm mx-auto">
                              {analysis.unmatchedFaceCount} rosto
                              {analysis.unmatchedFaceCount !== 1
                                ? "s foram detectados"
                                : " foi detectado"}
                              , mas não bateu com o Face ID. Tente uma foto mais perto ou recadastre
                              a biometria no perfil.
                            </p>
                          )}
                        </TableCell>
                      </TableRow>
                    )}
                  </TableBody>
                </Table>
              </div>
            </div>

            <div className="flex flex-wrap gap-3 justify-end">
              <Button
                variant="outline"
                onClick={reset}
                disabled={step === "confirming"}
                className="border-zinc-700"
              >
                <RotateCcw className="w-4 h-4 mr-2" />
                Nova foto
              </Button>
              {step !== "done" && (
                <Button
                  onClick={() => void handleConfirm()}
                  disabled={step === "confirming" || selectedIds.size === 0}
                  className="bg-orange-600 hover:bg-orange-700 text-white font-bold"
                >
                  {step === "confirming" ? (
                    <>
                      <Loader2 className="w-4 h-4 mr-2 animate-spin" />
                      Registrando…
                    </>
                  ) : (
                    <>
                      <CheckCircle2 className="w-4 h-4 mr-2" />
                      Confirmar {selectedIds.size} presença
                      {selectedIds.size !== 1 ? "s" : ""}
                    </>
                  )}
                </Button>
              )}
              {step === "done" && (
                <Button
                  onClick={reset}
                  className="bg-green-600 hover:bg-green-700 text-white font-bold"
                >
                  <CheckCircle2 className="w-4 h-4 mr-2" />
                  Concluído — enviar outra foto
                </Button>
              )}
            </div>
          </div>
        )}
      </CardContent>
    </Card>
  );
}

function MatchRow({
  match,
  checked,
  disabled,
  onToggle,
}: {
  match: FaceMatchResult;
  checked: boolean;
  disabled: boolean;
  onToggle: () => void;
}) {
  return (
    <TableRow className="border-zinc-800">
      <TableCell>
        <Checkbox checked={checked} disabled={disabled} onCheckedChange={onToggle} />
      </TableCell>
      <TableCell className="font-medium text-white">
        <div className="flex items-center gap-2">
          {match.name}
          {match.lowConfidence && <AlertTriangle className="w-4 h-4 text-amber-500 shrink-0" />}
        </div>
      </TableCell>
      <TableCell>
        <span
          className={cn(
            "text-sm font-mono",
            match.lowConfidence ? "text-amber-500" : "text-green-500",
          )}
        >
          {match.confidencePercent}%
        </span>
      </TableCell>
      <TableCell>
        {match.paymentStatus === "paid" ? (
          <Badge className="bg-green-500/10 text-green-500 border-none text-[10px]">Em dia</Badge>
        ) : match.paymentStatus === "late" ? (
          <Badge variant="destructive" className="text-[10px]">
            Atrasado
          </Badge>
        ) : (
          <Badge variant="outline" className="text-yellow-500 border-yellow-500/50 text-[10px]">
            Pendente
          </Badge>
        )}
      </TableCell>
    </TableRow>
  );
}
