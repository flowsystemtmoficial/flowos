"use client";

// Rascunho dos planos de /planos. Só "publicar" muda o site.
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { normalize, type Catalog, type CatalogState } from "@/lib/gestao/plans";
import { changes } from "./model";
import { P } from "@/lib/gestao/product";

export function useDraft(state: CatalogState, onPublished: (c: Catalog) => Promise<void>) {
  const published = state.published ? normalize(state.published) : null;
  const base = published ?? normalize(state.draft);
  const [draft, setDraft] = useState(base);
  const { busy, run } = useAction();
  const unsaved = JSON.stringify(draft) !== JSON.stringify(published);
  const changed = JSON.stringify(draft) !== JSON.stringify(base);
  const diff = unsaved ? changes(published, draft) : [];

  const publish = () => {
    if (!window.confirm(`Salvar e publicar?\n\nA página /planos muda na hora:\n${diff.map((d) => `• ${d}`).join("\n")}`)) return;
    void run(async () => {
      const next = await mutate<CatalogState>(`${P.ns}:adminPublishPlanCatalog`, { catalog: draft });
      const live = next.published ? normalize(next.published) : draft;
      setDraft(live);
      await onPublished(live);
    }, "Preço salvo e publicado no site.");
  };

  return {
    published, draft, setDraft, unsaved, changed, diff, busy, publish,
    discard: () => setDraft(base),
    publishedAt: state.publishedAt, publishedBy: state.publishedBy,
  };
}

export type Draft = ReturnType<typeof useDraft>;
