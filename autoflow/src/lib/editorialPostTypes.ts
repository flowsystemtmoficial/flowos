import type { LucideIcon } from "lucide-react";
import { Clapperboard, ImageIcon, Images, CircleDot } from "lucide-react";

export const POST_TYPES = [
  "feed_photo",
  "carousel",
  "reel",
  "story",
] as const;

export type EditorialPostType = (typeof POST_TYPES)[number];

export const POST_TYPE_LABELS: Record<EditorialPostType, string> = {
  feed_photo: "Foto feed",
  carousel: "Carrossel",
  reel: "Reels",
  story: "Stories",
};

export const POST_TYPE_ICONS: Record<EditorialPostType, LucideIcon> = {
  feed_photo: ImageIcon,
  carousel: Images,
  reel: Clapperboard,
  story: CircleDot,
};

export function inferPostTypeFromMedia(
  mediaType: "image" | "video",
  postType?: EditorialPostType | null,
): EditorialPostType {
  if (postType && POST_TYPES.includes(postType)) return postType;
  return mediaType === "video" ? "reel" : "feed_photo";
}

export function defaultMediaTypeForPostType(
  postType: EditorialPostType,
): "image" | "video" {
  if (postType === "reel" || postType === "story") return "video";
  return "image";
}

export function normalizeMediaForPostType(
  postType: EditorialPostType,
  mediaType: "image" | "video",
): "image" | "video" {
  if (postType === "reel" || postType === "story") return "video";
  if (postType === "feed_photo" || postType === "carousel") return mediaType;
  return mediaType;
}
