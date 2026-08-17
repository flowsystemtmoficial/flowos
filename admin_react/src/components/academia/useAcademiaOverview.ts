import { useMemo } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useCt } from "@/hooks/use-ct-context";
import { buildModalityEditorState } from "@/lib/landingModalities";
import {
  filterCategoriesForToday,
  getNextClassSlot,
  sortByStartTime,
  type CategoryScheduleItem,
} from "@/lib/homeDisplay";

export type AcademiaCategoryStat = {
  categoryId: string;
  categoryName: string;
  monthlyAmount?: number;
  schedule?: string;
  time?: string;
  startTime?: string;
  endTime?: string;
  days?: number[];
  modalities?: string[];
  targetAudience?: string[];
  gender?: string[];
  target?: string;
  iconType?: string;
  instructorId?: string;
  teacher?: string;
  isDefaultCatchAll: boolean;
  active: boolean;
  studentCount: number;
  paidStudents: number;
  lateStudents: number;
  pendingStudents: number;
  expectedRevenue: number;
  receivedRevenue: number;
  lateRevenue: number;
  pendingRevenue: number;
};

export type ModalityOverviewItem = {
  name: string;
  description: string;
  image?: string;
  linkedTurmas: number;
};

function countLinkedTurmas(modalityName: string, stats: AcademiaCategoryStat[]): number {
  const key = modalityName.trim().toLowerCase();
  return stats.filter(
    (c) =>
      c.active &&
      !c.isDefaultCatchAll &&
      (c.modalities ?? []).some((m) => m.trim().toLowerCase() === key),
  ).length;
}

export function useAcademiaOverview(token: string | null) {
  const { myCT } = useCt();
  const categoryStats = useQuery(api.categories.getCategoryStats, token ? { token } : "skip") as
    | AcademiaCategoryStat[]
    | undefined;

  return useMemo(() => {
    const stats = categoryStats ?? [];
    const activeStats = stats.filter((s) => s.active && !s.isDefaultCatchAll);
    const scheduleItems: CategoryScheduleItem[] = activeStats.map((s) => ({
      categoryId: s.categoryId,
      categoryName: s.categoryName,
      name: s.categoryName,
      days: s.days,
      startTime: s.startTime,
      endTime: s.endTime,
      time: s.time,
      schedule: s.schedule,
      studentCount: s.studentCount,
      modalities: s.modalities,
      targetAudience: s.targetAudience,
      gender: s.gender,
      target: s.target,
      iconType: s.iconType,
    }));

    const todayClasses = sortByStartTime(filterCategoriesForToday(scheduleItems));
    const nextSlot = getNextClassSlot(todayClasses);

    const modalityEditor = myCT
      ? buildModalityEditorState(myCT.modalities, myCT.landingPage?.modalities)
      : null;
    const modalityItems: ModalityOverviewItem[] = (modalityEditor?.items ?? [])
      .filter((i) => i.name.trim())
      .map((item) => ({
        name: item.name,
        description: item.description,
        image: item.image,
        linkedTurmas: countLinkedTurmas(item.name, stats),
      }));

    const modalityNames = modalityItems.map((m) => m.name);
    const unlinkedModalities = modalityItems.filter((m) => m.linkedTurmas === 0);
    const turmasSemInstrutor = activeStats.filter((c) => !c.instructorId && !c.teacher?.trim());
    const turmasComInadimplencia = activeStats.filter((c) => c.lateStudents > 0);

    const totalStudents = activeStats.reduce((sum, c) => sum + c.studentCount, 0);
    const expectedRevenue = activeStats.reduce((sum, c) => sum + c.expectedRevenue, 0);
    const turmasComVaga = activeStats.filter((c) => c.studentCount > 0);
    const avgOccupancy =
      turmasComVaga.length > 0 ? Math.round(totalStudents / turmasComVaga.length) : 0;

    return {
      isLoading: categoryStats === undefined,
      stats,
      activeStats,
      scheduleItems,
      todayClasses,
      nextSlot,
      modalityNames,
      unlinkedModalities,
      turmasSemInstrutor,
      turmasComInadimplencia,
      summary: {
        activeTurmas: activeStats.length,
        totalModalities: modalityItems.length,
        totalStudents,
        expectedRevenue,
        todayCount: todayClasses.length,
        turmasEmAlerta: turmasComInadimplencia.length,
        turmasSemInstrutor: turmasSemInstrutor.length,
        unlinkedModalities: unlinkedModalities.length,
        avgOccupancy,
      },
    };
  }, [categoryStats, myCT]);
}
