import { v } from "convex/values";
import { heroStatValidator } from "./landingStats";

export const galleryValidator = v.object({
  title: v.string(),
  subtitle: v.string(),
  items: v.array(
    v.object({
      image: v.string(),
      span: v.optional(v.string()),
      alt: v.optional(v.string()),
    }),
  ),
  achievements: v.array(
    v.object({
      value: v.string(),
      label: v.string(),
    }),
  ),
  showAchievements: v.optional(v.boolean()),
});

export const galleryFieldValidator = v.optional(v.union(galleryValidator, v.array(v.string())));

export const landingPageValidator = v.object({
  hero: v.optional(
    v.object({
      tagline: v.optional(v.string()),
      title: v.optional(v.string()),
      subtitle: v.optional(v.string()),
      backgroundImage: v.optional(v.string()),
      backgroundImageId: v.optional(v.id("_storage")),
      stats: v.optional(v.array(heroStatValidator)),
    }),
  ),
  about: v.optional(
    v.object({
      title: v.string(),
      subtitle: v.optional(v.string()),
      description: v.string(),
      image: v.optional(v.string()),
      badgeYear: v.optional(v.string()),
      badgeLabel: v.optional(v.string()),
      features: v.optional(
        v.array(
          v.object({
            title: v.string(),
            description: v.string(),
            icon: v.optional(v.string()),
          }),
        ),
      ),
    }),
  ),
  modalities: v.optional(
    v.union(
      v.array(
        v.object({
          name: v.string(),
          description: v.string(),
          image: v.optional(v.string()),
          icon: v.optional(v.string()),
        }),
      ),
      v.object({
        title: v.string(),
        subtitle: v.optional(v.string()),
        items: v.array(
          v.object({
            name: v.string(),
            description: v.string(),
            image: v.optional(v.string()),
            icon: v.optional(v.string()),
          }),
        ),
      }),
    ),
  ),
  teachers: v.optional(
    v.array(
      v.object({
        name: v.string(),
        specialty: v.string(),
        bio: v.string(),
        image: v.optional(v.string()),
        instagram: v.optional(v.string()),
      }),
    ),
  ),
  testimonials: v.optional(
    v.array(
      v.object({
        name: v.string(),
        text: v.string(),
        role: v.string(),
        image: v.optional(v.string()),
      }),
    ),
  ),
  gallery: galleryFieldValidator,
  contact: v.optional(
    v.object({
      whatsapp: v.optional(v.string()),
      googleMapsUrl: v.optional(v.string()),
    }),
  ),
  events: v.optional(
    v.object({
      enabled: v.boolean(),
      title: v.optional(v.string()),
      subtitle: v.optional(v.string()),
    }),
  ),
  sponsors: v.optional(
    v.object({
      title: v.optional(v.string()),
      subtitle: v.optional(v.string()),
    }),
  ),
});
