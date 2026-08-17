import { useRef } from "react";
import { ImageIcon, Loader2, Upload } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Progress } from "@/components/ui/progress";

interface ChatUploadWidgetProps {
  label: string;
  accept?: string;
  previewUrl?: string;
  uploadProgress?: number;
  isUploading?: boolean;
  onFileSelect: (file: File) => void;
  onSkip: () => void;
  onConfirm: () => void;
  busy?: boolean;
}

export function ChatUploadWidget({
  label,
  accept = "image/jpeg,image/png,image/webp",
  previewUrl,
  uploadProgress = 0,
  isUploading,
  onFileSelect,
  onSkip,
  onConfirm,
  busy,
}: ChatUploadWidgetProps) {
  const inputRef = useRef<HTMLInputElement>(null);

  return (
    <div className="space-y-3">
      <input
        ref={inputRef}
        type="file"
        accept={accept}
        className="hidden"
        onChange={(e) => {
          const file = e.target.files?.[0];
          if (file) onFileSelect(file);
        }}
      />
      {previewUrl ? (
        <div className="relative overflow-hidden rounded-xl border border-white/10">
          <img src={previewUrl} alt="Preview" className="h-32 w-full object-cover" />
        </div>
      ) : (
        <button
          type="button"
          onClick={() => inputRef.current?.click()}
          disabled={isUploading}
          className="flex w-full flex-col items-center gap-2 rounded-xl border border-dashed border-white/15 bg-white/[0.02] p-6 text-muted-foreground hover:border-orange-500/30 hover:bg-orange-500/5 transition-colors"
        >
          {isUploading ? (
            <Loader2 className="h-8 w-8 animate-spin text-orange-400" />
          ) : (
            <ImageIcon className="h-8 w-8 text-orange-400/70" />
          )}
          <span className="text-xs">{label}</span>
        </button>
      )}
      {isUploading && uploadProgress > 0 && <Progress value={uploadProgress} className="h-1" />}
      <div className="flex flex-col gap-2 sm:flex-row">
        <Button
          type="button"
          variant="outline"
          onClick={() => inputRef.current?.click()}
          disabled={busy || isUploading}
          className="flex-1 rounded-full"
        >
          <Upload className="mr-2 h-4 w-4" />
          Escolher arquivo
        </Button>
        <Button
          type="button"
          onClick={onConfirm}
          disabled={busy || isUploading}
          className="flex-1 rounded-full bg-orange-500 hover:bg-orange-600"
        >
          {previewUrl ? "Continuar" : "Pular"}
        </Button>
        {previewUrl && (
          <Button
            type="button"
            variant="ghost"
            onClick={onSkip}
            disabled={busy}
            className="rounded-full text-muted-foreground"
          >
            Pular
          </Button>
        )}
      </div>
    </div>
  );
}
