import { useState } from "react";
import { cn } from "@/lib/utils";
import { Dialog, DialogContent, DialogDescription, DialogTitle } from "@/components/ui/dialog";
import { getStudentAvatarColor, getStudentInitials } from "./studentAvatar";

type StudentExpandableAvatarProps = {
  id: string;
  name: string;
  avatarUrl?: string;
  className?: string;
};

export function StudentExpandableAvatar({
  id,
  name,
  avatarUrl,
  className,
}: StudentExpandableAvatarProps) {
  const [open, setOpen] = useState(false);

  const avatarClassName = cn(
    "w-10 h-10 rounded-xl flex items-center justify-center text-white text-xs font-bold shrink-0 overflow-hidden",
    avatarUrl ? "" : getStudentAvatarColor(id),
    className,
  );

  if (!avatarUrl) {
    return <div className={avatarClassName}>{getStudentInitials(name)}</div>;
  }

  return (
    <>
      <button
        type="button"
        onClick={(event) => {
          event.preventDefault();
          event.stopPropagation();
          setOpen(true);
        }}
        className={cn(
          avatarClassName,
          "cursor-zoom-in focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/50",
        )}
        aria-label={`Expandir foto de ${name}`}
      >
        <img src={avatarUrl} alt={name} className="w-full h-full object-cover" />
      </button>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="max-w-sm border-none bg-transparent p-0 shadow-none sm:max-w-md [&>button]:text-white [&>button]:opacity-90 [&>button]:hover:opacity-100">
          <DialogTitle className="sr-only">Foto de {name}</DialogTitle>
          <DialogDescription className="sr-only">
            Visualização ampliada da foto do aluno {name}.
          </DialogDescription>
          <div className="overflow-hidden rounded-2xl border border-white/10 bg-card shadow-2xl">
            <img
              src={avatarUrl}
              alt={name}
              className="max-h-[70vh] w-full object-contain bg-black/40"
            />
            <p className="px-4 py-3 text-center text-sm font-medium text-foreground">{name}</p>
          </div>
        </DialogContent>
      </Dialog>
    </>
  );
}
