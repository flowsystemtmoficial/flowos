import type { GalleryData } from "@/lib/buildVisualEditorInitialData";

export function normalizeGalleryItems(items: GalleryData["items"]): GalleryData["items"] {
  const filled = items.filter((item) => item.image);
  return [...filled, { image: "", alt: `Galeria ${filled.length + 1}`, span: "" }];
}

export function galleryItemsForPersist(items: GalleryData["items"]): GalleryData["items"] {
  return items.filter((item) => item.image);
}

export function galleryForPersist(gallery: GalleryData): GalleryData {
  return {
    ...gallery,
    items: galleryItemsForPersist(gallery.items),
  };
}

export function galleryEquals(a: GalleryData, b: GalleryData): boolean {
  return JSON.stringify(galleryForPersist(a)) === JSON.stringify(galleryForPersist(b));
}
