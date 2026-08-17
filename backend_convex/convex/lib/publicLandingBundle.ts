import type { Doc, Id } from "../_generated/dataModel";
import type { QueryCtx } from "../_generated/server";
import { isDefaultCatchAllCategory } from "./defaultCatchAllCategory";
import { resolveUserAvatarUrl } from "./userAvatar";
import { isSponsorPubliclyVisible } from "./sponsorVisibility";
import { hasMemberRole } from "./memberTypes";
import { buildLandingStudentPhotos } from "../studentLanding";

async function resolveCategoryInstructor(
  ctx: QueryCtx,
  cat: {
    ctId: Id<"cts">;
    instructorMemberId?: Id<"members">;
    instructorId?: Id<"members">;
    teacher?: string;
  },
) {
  const instructorRef = cat.instructorMemberId ?? cat.instructorId;
  if (!instructorRef) {
    return { instructorPhotoUrl: null, teacher: cat.teacher };
  }

  const instructor = await ctx.db.get(instructorRef);
  if (!instructor || instructor.ctId !== cat.ctId) {
    return { instructorPhotoUrl: null, teacher: cat.teacher };
  }

  let instructorPhotoUrl: string | null = null;
  if (instructor.imageStorageId) {
    instructorPhotoUrl = await ctx.storage.getUrl(instructor.imageStorageId);
  }

  return {
    instructorPhotoUrl,
    teacher: cat.teacher ?? instructor.name,
  };
}

async function enrichSponsor(ctx: QueryCtx, sponsor: Doc<"sponsors">) {
  const logoUrl = sponsor.logoStorageId ? await ctx.storage.getUrl(sponsor.logoStorageId) : null;
  let planName: string | undefined;
  if (sponsor.planId) {
    const plan = await ctx.db.get(sponsor.planId);
    planName = plan?.name;
  }
  return { ...sponsor, logoUrl, planName };
}

export async function buildPublicLandingBundle(ctx: QueryCtx, ctId: Id<"cts">) {
  const categories = await ctx.db
    .query("categories")
    .withIndex("by_ct_active", (q) => q.eq("ctId", ctId).eq("active", true))
    .collect();

  const publicCategories = categories.filter((c) => !isDefaultCatchAllCategory(c));

  const activeEnrollments = await ctx.db
    .query("enrollments")
    .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "active"))
    .collect();

  const enrolledCountByCategory = new Map<string, number>();
  for (const enrollment of activeEnrollments) {
    const key = enrollment.categoryId as string;
    enrolledCountByCategory.set(key, (enrolledCountByCategory.get(key) ?? 0) + 1);
  }

  const categoriesWithCount = await Promise.all(
    publicCategories.map(async (cat) => {
      const enrolledCount =
        cat.activeEnrollmentCount ?? enrolledCountByCategory.get(cat._id as string) ?? 0;
      const { instructorPhotoUrl, teacher } = await resolveCategoryInstructor(ctx, cat);
      return { ...cat, teacher, instructorPhotoUrl, enrolledCount };
    }),
  );

  const plans = (
    await ctx.db
      .query("plans")
      .withIndex("by_ct", (q) => q.eq("ctId", ctId))
      .collect()
  )
    .filter((p) => p.active)
    .sort((a, b) => (a.order ?? 0) - (b.order ?? 0));

  const testimonialRows = await ctx.db
    .query("studentTestimonials")
    .withIndex("by_ct_status", (q) => q.eq("ctId", ctId).eq("status", "approved"))
    .collect();

  const testimonials = await Promise.all(
    testimonialRows.map(async (t) => {
      const student = t.studentId ? await ctx.db.get(t.studentId) : null;
      const user = await ctx.db.get(t.userId);
      const studentAvatar = user ? await resolveUserAvatarUrl(ctx, user) : undefined;
      return {
        ...t,
        studentName: student?.name || "Aluno",
        studentRole: "Aluno",
        studentAvatar,
      };
    }),
  );

  const sponsorRows = await ctx.db
    .query("sponsors")
    .withIndex("by_ct", (q) => q.eq("ctId", ctId))
    .collect();

  const sponsors = await Promise.all(
    sponsorRows
      .filter((s) => s.showOnSite && isSponsorPubliclyVisible(s))
      .sort((a, b) => (a.order ?? 0) - (b.order ?? 0))
      .map((s) => enrichSponsor(ctx, s)),
  );

  const studentsWithPhotos = await buildLandingStudentPhotos(ctx, ctId);

  const activeStudents = await ctx.db
    .query("members")
    .withIndex("by_ct_student_status", (q) => q.eq("ctId", ctId).eq("studentStatus", "active"))
    .collect();
  const activeStudentCount = activeStudents.filter((m) => hasMemberRole(m.roles, "student")).length;

  const instructorMembers = await ctx.db
    .query("members")
    .withIndex("by_ct_instructor_status", (q) =>
      q.eq("ctId", ctId).eq("instructorStatus", "active"),
    )
    .collect();
  const visibleInstructorCount = instructorMembers.filter(
    (m) => hasMemberRole(m.roles, "instructor") && m.showOnLanding === true,
  ).length;

  const visibleSponsorCount = sponsors.length;

  return {
    categories: categoriesWithCount,
    plans,
    testimonials,
    sponsors,
    studentsWithPhotos,
    stats: {
      activeStudentCount,
      visibleInstructorCount,
      visibleSponsorCount,
    },
  };
}
