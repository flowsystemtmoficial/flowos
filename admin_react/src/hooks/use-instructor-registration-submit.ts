import { useCallback, useState } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useToast } from "@/hooks/use-toast";
import {
  buildInstructorRegistrationMutationArgs,
  validateInstructorRegistrationFields,
  type InstructorRegistrationFields,
  type InstructorRegistrationValidateOptions,
} from "@/lib/instructorRegistration";

type UseInstructorRegistrationSubmitArgs = {
  subdomain: string;
  isCustom: boolean;
  validateOptions?: InstructorRegistrationValidateOptions;
};

export function useInstructorRegistrationSubmit({
  subdomain,
  isCustom,
  validateOptions,
}: UseInstructorRegistrationSubmitArgs) {
  const { toast } = useToast();
  const registerFromDomain = useMutation(api.members.registerFromDomain);
  const [isLoading, setIsLoading] = useState(false);

  const submit = useCallback(
    async (fields: InstructorRegistrationFields): Promise<boolean> => {
      const validationError = validateInstructorRegistrationFields(fields, validateOptions);
      if (validationError) {
        toast({
          variant: "destructive",
          title: "Dados incompletos",
          description: validationError,
        });
        return false;
      }

      setIsLoading(true);
      try {
        await registerFromDomain(
          buildInstructorRegistrationMutationArgs(fields, { subdomain, isCustom }),
        );
        return true;
      } catch (error: unknown) {
        toast({
          variant: "destructive",
          title: "Erro no cadastro",
          description: error instanceof Error ? error.message : "Tente novamente.",
        });
        return false;
      } finally {
        setIsLoading(false);
      }
    },
    [isCustom, registerFromDomain, subdomain, toast, validateOptions],
  );

  return { isLoading, submit };
}
