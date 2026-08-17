import { Link } from "wouter";
import { GraduationCap, Users, Upload } from "lucide-react";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { MEMBERS_ROUTES } from "@/lib/membersRoutes";

type MembersCreateMenuProps = {
  onBulkImport?: () => void;
};

function CreateMenuItems({ onBulkImport }: MembersCreateMenuProps) {
  return (
    <>
      <DropdownMenuItem asChild>
        <Link href={MEMBERS_ROUTES.alunoNovo} className="flex items-center cursor-pointer">
          <Users className="w-4 h-4 mr-2" />
          Novo aluno
        </Link>
      </DropdownMenuItem>
      <DropdownMenuItem asChild>
        <Link href={MEMBERS_ROUTES.instrutorNovo} className="flex items-center cursor-pointer">
          <GraduationCap className="w-4 h-4 mr-2" />
          Novo instrutor
        </Link>
      </DropdownMenuItem>
      {onBulkImport && (
        <DropdownMenuItem onClick={onBulkImport}>
          <Upload className="w-4 h-4 mr-2" />
          Importar em lote
        </DropdownMenuItem>
      )}
    </>
  );
}

export function MembersCreateHeaderButton({ onBulkImport }: MembersCreateMenuProps) {
  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild></DropdownMenuTrigger>
      <DropdownMenuContent align="end">
        <CreateMenuItems onBulkImport={onBulkImport} />
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
