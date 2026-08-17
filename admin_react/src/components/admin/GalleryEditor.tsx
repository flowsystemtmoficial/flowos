import { useEffect, useRef, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { Images, Loader2, Plus, Trash2 } from "lucide-react";
import { EditableText } from "./EditableText";
import { ImageUpload } from "./ImageUpload";
import { Button } from "@/components/ui/button";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { useAuth } from "@/hooks/use-auth";
import { useToast } from "@/hooks/use-toast";
import { compressImageForUpload } from "@/lib/compressImageForUpload";
import type { GalleryData } from "@/lib/buildVisualEditorInitialData";
import { normalizeGalleryItems } from "@/lib/galleryEditor";
import { cn } from "@/lib/utils";

interface GalleryEditorProps {
  value: GalleryData;
  onChange: (gallery: GalleryData) => void;
}

export function GalleryEditor({ value, onChange }: GalleryEditorProps) {
  const { token } = useAuth();
  const { toast } = useToast();
  const [isBulkUploading, setIsBulkUploading] = useState(false);
  const bulkInputRef = useRef<HTMLInputElement>(null);
  const generateUploadUrl = useMutation(api.auth.generateUploadUrl);

  const displayItems = normalizeGalleryItems(value.items);

  useEffect(() => {
    const normalized = normalizeGalleryItems(value.items);
    if (JSON.stringify(normalized) !== JSON.stringify(value.items)) {
      onChange({ ...value, items: normalized });
    }
    // Normaliza slots vazios extras apenas na montagem / dados legados.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const updateGallery = (updates: Partial<GalleryData>) => {
    const next = { ...value, ...updates };
    if (updates.items) {
      next.items = normalizeGalleryItems(updates.items);
    }
    onChange(next);
  };

  const updateGalleryItem = (index: number, updates: Partial<GalleryData["items"][0]>) => {
    const newItems = [...displayItems];
    newItems[index] = { ...newItems[index], ...updates };
    updateGallery({ items: newItems });
  };

  const removeGalleryItem = (index: number) => {
    updateGallery({
      items: displayItems.filter((_, i) => i !== index),
    });
  };

  const uploadImageFile = async (file: File): Promise<string | null> => {
    if (!token) return null;

    if (!file.type.startsWith("image/")) {
      return null;
    }

    const uploadFile = await compressImageForUpload(file);
    const postUrl = await generateUploadUrl({ token });
    const result = await fetch(postUrl, {
      method: "POST",
      headers: { "Content-Type": uploadFile.type },
      body: uploadFile,
    });

    if (!result.ok) {
      throw new Error("Falha no upload");
    }

    const { storageId } = (await result.json()) as { storageId: string };
    return storageId;
  };

  const handleBulkUpload = async (files: FileList | null) => {
    if (!files?.length || !token) return;

    const imageFiles = Array.from(files).filter((file) => file.type.startsWith("image/"));

    if (imageFiles.length === 0) {
      toast({
        variant: "destructive",
        title: "Arquivos inválidos",
        description: "Selecione apenas imagens.",
      });
      return;
    }

    setIsBulkUploading(true);
    let added = 0;

    try {
      const filled = displayItems.filter((item) => item.image);
      const nextItems = [...filled];

      for (const file of imageFiles) {
        try {
          const storageId = await uploadImageFile(file);
          if (!storageId) continue;
          nextItems.push({
            image: storageId,
            alt: `Galeria ${nextItems.length + 1}`,
            span: "",
          });
          added += 1;
        } catch {
          // Continua com as próximas imagens.
        }
      }

      if (added === 0) {
        throw new Error("Não foi possível enviar as imagens selecionadas.");
      }

      updateGallery({ items: nextItems });

      toast({
        title: added === 1 ? "Imagem adicionada" : "Imagens adicionadas",
        description:
          added === 1
            ? "A foto foi enviada para a galeria."
            : `${added} fotos foram enviadas para a galeria.`,
      });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Tente novamente.";
      toast({
        variant: "destructive",
        title: "Erro no upload",
        description: message,
      });
    } finally {
      setIsBulkUploading(false);
      if (bulkInputRef.current) {
        bulkInputRef.current.value = "";
      }
    }
  };

  const updateAchievement = (index: number, updates: Partial<GalleryData["achievements"][0]>) => {
    const newAchievements = [...value.achievements];
    newAchievements[index] = { ...newAchievements[index], ...updates };
    updateGallery({ achievements: newAchievements });
  };

  const addAchievement = () => {
    updateGallery({
      achievements: [...value.achievements, { value: "0", label: "Nova Conquista" }],
    });
  };

  const removeAchievement = (index: number) => {
    updateGallery({
      achievements: value.achievements.filter((_, i) => i !== index),
    });
  };

  return (
    <div className="space-y-10">
      <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4">
        <div>
          <h3 className="text-sm font-bold text-muted-foreground uppercase tracking-widest">
            Fotos da galeria
          </h3>
          <p className="text-sm text-muted-foreground mt-1">
            Envie uma foto e um novo campo aparece automaticamente. Use o botão abaixo para
            adicionar várias de uma vez.
          </p>
        </div>
        <Button
          type="button"
          variant="outline"
          disabled={isBulkUploading || !token}
          onClick={() => bulkInputRef.current?.click()}
          className="shrink-0 border-card-border"
        >
          {isBulkUploading ? (
            <Loader2 className="w-4 h-4 mr-2 animate-spin" />
          ) : (
            <Images className="w-4 h-4 mr-2" />
          )}
          Adicionar várias imagens
        </Button>
        <input
          ref={bulkInputRef}
          type="file"
          accept="image/*"
          multiple
          className="hidden"
          onChange={(e) => void handleBulkUpload(e.target.files)}
        />
      </div>

      <div className="grid grid-cols-2 md:grid-cols-4 auto-rows-[180px] md:auto-rows-[220px] gap-3">
        {displayItems.map((item, i) => (
          <div
            key={`${i}-${item.image || "empty"}`}
            className={cn(
              "group relative overflow-hidden rounded-lg border border-border/60 bg-card",
              item.span,
            )}
          >
            <ImageUpload
              value={item.image}
              onChange={(url) => updateGalleryItem(i, { image: url })}
              className="absolute inset-0 w-full h-full border-none rounded-none"
            />
            {item.image && (
              <div className="absolute bottom-2 left-2 right-2 flex gap-1 opacity-0 group-hover:opacity-100 transition-opacity items-center">
                <Select
                  value={item.span || "default"}
                  onValueChange={(val) =>
                    updateGalleryItem(i, { span: val === "default" ? "" : val })
                  }
                >
                  <SelectTrigger className="h-7 w-[100px] text-[10px] bg-black/80 border-none text-white">
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    <SelectItem value="default">Padrão</SelectItem>
                    <SelectItem value="col-span-2">Largo</SelectItem>
                    <SelectItem value="row-span-2">Alto</SelectItem>
                  </SelectContent>
                </Select>
                <Button
                  variant="destructive"
                  size="icon"
                  onClick={() => removeGalleryItem(i)}
                  className="h-5 w-5 rounded-full"
                >
                  <Trash2 className="w-3 h-3" />
                </Button>
              </div>
            )}
          </div>
        ))}
      </div>

      <div
        className={cn(
          "pt-8 border-t border-border/60 transition-opacity",
          value.showAchievements === false && "opacity-40",
        )}
      >
        <div className="flex items-center justify-between mb-8">
          <div className="flex items-center gap-4">
            <h3 className="text-sm font-bold text-muted-foreground uppercase tracking-widest">
              Conquistas
            </h3>
            <div className="flex items-center gap-2 px-3 py-1 bg-muted/50 rounded-full border border-border/40">
              <span className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
                {value.showAchievements !== false ? "Ativado" : "Desativado"}
              </span>
              <button
                type="button"
                onClick={() =>
                  updateGallery({
                    showAchievements: value.showAchievements === false,
                  })
                }
                className={cn(
                  "relative inline-flex h-5 w-9 items-center rounded-full transition-colors focus:outline-none",
                  value.showAchievements !== false ? "bg-orange-500" : "bg-muted-foreground/30",
                )}
              >
                <span
                  className={cn(
                    "inline-block h-3 w-3 transform rounded-full bg-white transition-transform",
                    value.showAchievements !== false ? "translate-x-5" : "translate-x-1",
                  )}
                />
              </button>
            </div>
          </div>
          <Button
            variant="outline"
            size="sm"
            onClick={addAchievement}
            disabled={value.showAchievements === false}
          >
            <Plus className="w-3 h-3 mr-1" /> Add Conquista
          </Button>
        </div>

        <div className="grid grid-cols-2 md:grid-cols-4 gap-8">
          {value.achievements.map((achievement, i) => (
            <div key={i} className="group relative text-center">
              <EditableText
                value={achievement.value}
                onChange={(val) => updateAchievement(i, { value: val })}
                className="text-4xl lg:text-5xl font-bold text-orange-500"
                disabled={value.showAchievements === false}
              />
              <EditableText
                value={achievement.label}
                onChange={(val) => updateAchievement(i, { label: val })}
                className="mt-2 text-[10px] uppercase tracking-[0.2em] text-muted-foreground font-bold"
                disabled={value.showAchievements === false}
              />
              <Button
                variant="ghost"
                size="icon"
                onClick={() => removeAchievement(i)}
                className="absolute -top-4 -right-4 h-6 w-6 rounded-full bg-red-500 text-white opacity-0 group-hover:opacity-100 transition-opacity"
                disabled={value.showAchievements === false}
              >
                <Trash2 className="w-3 h-3" />
              </Button>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
