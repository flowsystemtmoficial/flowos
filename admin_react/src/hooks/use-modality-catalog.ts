import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { useAuth } from "@/hooks/use-auth";
import { useMyCTWithLanding } from "@/hooks/use-my-ct-landing";
import { useToast } from "@/hooks/use-toast";
import {
  applyModalitySectionHeaders,
  buildLandingModalitiesPayload,
  buildModalityEditorState,
  computeModalitySyncDiff,
  detectMigrationNeeded,
  editorStateToPersistPayload,
  migrateFromSiteToEditor,
  MODALITY_SECTION_SUBTITLE,
  normalizeModalityName,
  withInitialNames,
  type ModalityEditorState,
  type ModalityRecord,
} from "@/lib/landingModalities";
import { findModalityPreset } from "@/lib/modalityPresets";

export type LinkedTurma = {
  id: Id<"categories">;
  name: string;
};

type Category = {
  _id: Id<"categories">;
  name: string;
  modalities?: string[];
  isDefaultCatchAll?: boolean;
};

const EMPTY_EDITOR: ModalityEditorState = applyModalitySectionHeaders({
  sectionTitle: "",
  sectionSubtitle: MODALITY_SECTION_SUBTITLE,
  items: [],
});

export function useModalityCatalog() {
  const { token } = useAuth();
  const { toast } = useToast();

  const myCT = useMyCTWithLanding();
  const categories = useQuery(api.categories.listByCT, token ? { token } : "skip") as
    | Category[]
    | undefined;

  const updateCT = useMutation(api.cts.updateCT);
  const syncCategories = useMutation(api.categories.syncCategoriesWithModalityChanges);

  const [editor, setEditor] = useState<ModalityEditorState>(EMPTY_EDITOR);
  const editorRef = useRef(editor);
  const initialItemsRef = useRef<ModalityRecord[]>([]);
  const [dirty, setDirty] = useState(false);
  const [isSaving, setIsSaving] = useState(false);
  const [isMigrating, setIsMigrating] = useState(false);
  const [catalogReady, setCatalogReady] = useState(false);
  const saveInFlightRef = useRef(false);

  useEffect(() => {
    editorRef.current = editor;
  }, [editor]);

  useEffect(() => {
    if (!myCT) {
      setCatalogReady(false);
      return;
    }
    if (dirty) {
      setCatalogReady(true);
      return;
    }
    const built = buildModalityEditorState(myCT.modalities, myCT.landingPage?.modalities);
    setEditor(built);
    initialItemsRef.current = built.items.map((i) => ({ ...i }));
    setDirty(false);
    setCatalogReady(true);
  }, [myCT?._id, myCT?.modalities, myCT?.landingPage?.modalities, dirty, myCT]);

  const migrationStatus = useMemo(
    () =>
      myCT
        ? detectMigrationNeeded(myCT.modalities, myCT.landingPage?.modalities, categories)
        : {
            needed: false,
            landingItemCount: 0,
            operationalCount: 0,
            categoryOnlyCount: 0,
            message: "",
          },
    [myCT?.modalities, myCT?.landingPage?.modalities, categories],
  );

  const turmasByModality = useMemo(() => {
    const map = new Map<string, LinkedTurma[]>();
    if (!categories) return map;
    for (const cat of categories) {
      for (const mod of cat.modalities ?? []) {
        const key = normalizeModalityName(mod);
        if (!key) continue;
        const list = map.get(key) ?? [];
        if (!list.some((t) => t.id === cat._id)) {
          list.push({ id: cat._id, name: cat.name });
        }
        map.set(key, list);
      }
    }
    return map;
  }, [categories]);

  const getLinkedTurmas = useCallback(
    (modalityName: string): LinkedTurma[] =>
      turmasByModality.get(normalizeModalityName(modalityName)) ?? [],
    [turmasByModality],
  );

  const markDirty = useCallback((next: ModalityEditorState) => {
    setEditor(applyModalitySectionHeaders(next));
    setDirty(true);
  }, []);

  const persist = useCallback(
    async (state: ModalityEditorState, baselineItems: ModalityRecord[]): Promise<number> => {
      if (!token || !myCT) return 0;

      const diff = computeModalitySyncDiff(baselineItems, state.items);
      const { operational, landingSection } = editorStateToPersistPayload(state);

      await updateCT({
        token,
        modalities: operational,
        landingPage: {
          ...myCT.landingPage,
          modalities: buildLandingModalitiesPayload(landingSection),
        },
      });

      if (diff.renames.length === 0) {
        return 0;
      }

      const { updatedCount } = await syncCategories({
        token,
        renames: diff.renames,
        removed: [],
      });
      return updatedCount;
    },
    [token, myCT, updateCT, syncCategories],
  );

  const performSave = useCallback(async (): Promise<boolean> => {
    if (!token || !myCT || saveInFlightRef.current) return false;

    const state = editorRef.current;
    const invalid = state.items.some((i) => !i.name.trim());
    if (invalid) {
      toast({
        variant: "destructive",
        title: "Nome obrigatório",
        description: "Todas as modalidades precisam de um nome.",
      });
      return false;
    }
    const names = state.items.map((i) => normalizeModalityName(i.name));
    if (new Set(names).size !== names.length) {
      toast({
        variant: "destructive",
        title: "Nomes duplicados",
        description: "Cada modalidade deve ter um nome único.",
      });
      return false;
    }

    const snapshot = JSON.stringify(state.items);

    saveInFlightRef.current = true;
    setIsSaving(true);
    try {
      const updatedTurmas = await persist(state, initialItemsRef.current);
      const savedItems = withInitialNames(state.items);
      initialItemsRef.current = savedItems.map((i) => ({ ...i }));

      if (JSON.stringify(editorRef.current.items) === snapshot) {
        const savedEditor = applyModalitySectionHeaders({
          ...state,
          items: savedItems,
        });
        setEditor(savedEditor);
        editorRef.current = savedEditor;
        setDirty(false);
      } else {
        setDirty(true);
      }

      if (updatedTurmas > 0) {
        toast({
          title: "Turmas sincronizadas",
          description: `${updatedTurmas} turma${updatedTurmas > 1 ? "s" : ""} atualizada${updatedTurmas > 1 ? "s" : ""} com o novo nome da modalidade.`,
        });
      }
      return true;
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Erro desconhecido";
      toast({
        variant: "destructive",
        title: "Erro ao salvar",
        description: message,
      });
      return false;
    } finally {
      saveInFlightRef.current = false;
      setIsSaving(false);
    }
  }, [token, myCT, persist, toast]);

  useEffect(() => {
    if (!dirty || isSaving || !token || !myCT) return;
    const timer = setTimeout(() => {
      void performSave();
    }, 700);
    return () => clearTimeout(timer);
  }, [dirty, editor, isSaving, token, myCT, performSave]);

  const handleMigrate = useCallback(async () => {
    if (!token || !myCT) return;
    setIsMigrating(true);
    try {
      const migrated = migrateFromSiteToEditor(
        myCT.modalities,
        myCT.landingPage?.modalities,
        categories,
      );
      const updatedTurmas = await persist(migrated, initialItemsRef.current);
      initialItemsRef.current = migrated.items.map((i) => ({ ...i }));
      setEditor(migrated);
      setDirty(false);
      toast({
        title: "Importação concluída!",
        description:
          updatedTurmas > 0
            ? `${migrated.items.length} modalidade(s) importada(s); ${updatedTurmas} turma(s) sincronizada(s).`
            : `${migrated.items.length} modalidade(s) importada(s) do site e das turmas.`,
      });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : "Erro desconhecido";
      toast({
        variant: "destructive",
        title: "Erro na importação",
        description: message,
      });
    } finally {
      setIsMigrating(false);
    }
  }, [token, myCT, categories, persist, toast]);

  const updateItemAt = useCallback(
    (index: number, updates: Partial<ModalityRecord>) => {
      const items = [...editorRef.current.items];
      if (!items[index]) return;
      items[index] = { ...items[index], ...updates };
      markDirty({ ...editorRef.current, items });
    },
    [markDirty],
  );

  const saveModalityDraft = useCallback(
    (
      editingIndex: number | null,
      draft: { name: string; description: string; image: string },
    ): ModalityRecord | null => {
      const name = draft.name.trim();
      if (!name) {
        toast({
          variant: "destructive",
          title: "Nome obrigatório",
          description: "Informe o nome da modalidade.",
        });
        return null;
      }

      const isDuplicate = editorRef.current.items.some(
        (i, idx) =>
          normalizeModalityName(i.name) === normalizeModalityName(name) && idx !== editingIndex,
      );
      if (isDuplicate) {
        toast({
          variant: "destructive",
          title: "Erro",
          description: "Esta modalidade já existe.",
        });
        return null;
      }

      if (editingIndex === null) {
        const preset = findModalityPreset(name);
        const description = draft.description.trim() || preset?.description || "";
        const image = draft.image || preset?.image || "";
        const newItem: ModalityRecord = {
          name,
          description,
          image,
          initialName: name,
        };
        markDirty({
          ...editorRef.current,
          items: [...editorRef.current.items, newItem],
        });
        if (preset && (!draft.description.trim() || !draft.image)) {
          toast({
            title: "Padrão aplicado",
            description: `Texto e foto sugeridos para ${preset.displayName}.`,
          });
        }
        return newItem;
      }

      const existing = editorRef.current.items[editingIndex];
      if (!existing) return null;
      const updated: ModalityRecord = {
        ...existing,
        name,
        description: draft.description,
        image: draft.image,
      };
      updateItemAt(editingIndex, {
        name,
        description: draft.description,
        image: draft.image,
      });
      return updated;
    },
    [markDirty, toast, updateItemAt],
  );

  const moveItem = useCallback(
    (index: number, direction: "up" | "down") => {
      const target = direction === "up" ? index - 1 : index + 1;
      const items = [...editorRef.current.items];
      if (target < 0 || target >= items.length) return;
      [items[index], items[target]] = [items[target], items[index]];
      markDirty({ ...editorRef.current, items });
    },
    [markDirty],
  );

  const removeItemAt = useCallback(
    (index: number) => {
      markDirty({
        ...editorRef.current,
        items: editorRef.current.items.filter((_, i) => i !== index),
      });
    },
    [markDirty],
  );

  return {
    token,
    myCT,
    categories,
    editor,
    dirty,
    isSaving,
    isMigrating,
    migrationStatus,
    getLinkedTurmas,
    markDirty,
    performSave,
    handleMigrate,
    saveModalityDraft,
    moveItem,
    removeItemAt,
    isLoading: Boolean(token) && myCT === undefined,
    isCatalogReady: catalogReady,
  };
}
