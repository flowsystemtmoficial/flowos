import { useCallback, useState } from "react";
import type { PortalDraft } from "../portalTypes";
import { useInstructorRegistrationSubmit } from "@/hooks/use-instructor-registration-submit";

type UsePortalInstructorRegistrationArgs = {
  draft: PortalDraft;
  subdomain: string;
  isCustom: boolean;
};

export function usePortalInstructorRegistration({
  draft,
  subdomain,
  isCustom,
}: UsePortalInstructorRegistrationArgs) {
  const { isLoading, submit } = useInstructorRegistrationSubmit({
    subdomain,
    isCustom,
    validateOptions: { photoRequired: true },
  });

  const submitRegistration = useCallback(async (): Promise<boolean> => {
    return submit({
      name: draft.instructorName,
      email: draft.instructorEmail,
      phone: draft.instructorPhone,
      specialty: draft.instructorSpecialty,
      bio: draft.instructorBio,
      instagram: draft.instructorInstagram,
      imageStorageId: draft.instructorImageStorageId,
    });
  }, [
    draft.instructorBio,
    draft.instructorEmail,
    draft.instructorImageStorageId,
    draft.instructorInstagram,
    draft.instructorName,
    draft.instructorPhone,
    draft.instructorSpecialty,
    submit,
  ]);

  return {
    isLoading,
    submitRegistration,
  };
}
