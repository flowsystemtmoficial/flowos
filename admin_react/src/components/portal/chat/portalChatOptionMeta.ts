import type { LucideIcon } from "lucide-react";
import {
  ArrowLeft,
  Award,
  Banknote,
  Calendar,
  CalendarDays,
  ChevronRight,
  CreditCard,
  ExternalLink,
  Globe,
  GraduationCap,
  Handshake,
  LayoutGrid,
  PlayCircle,
  ShoppingBag,
  User,
  UserPlus,
  Users,
} from "lucide-react";

export type PortalChatOptionMeta = {
  icon: LucideIcon;
  featured?: boolean;
};

const PORTAL_CHAT_OPTION_META: Record<string, PortalChatOptionMeta> = {
  student: { icon: User },
  store: { icon: ShoppingBag },
  tutorials: { icon: PlayCircle },
  site: { icon: Globe },
  instructor: { icon: GraduationCap },
  sponsor: { icon: Award },
  member: { icon: UserPlus, featured: true },
  registration: { icon: UserPlus, featured: true },
  daily: { icon: Calendar },
  monthly: { icon: CreditCard },
  back: { icon: ArrowLeft },
  menu: { icon: LayoutGrid },
  new: { icon: UserPlus },
  existing: { icon: Users },
  single: { icon: Calendar },
  pack: { icon: CalendarDays },
  open: { icon: ExternalLink },
  pix: { icon: CreditCard },
  cash: { icon: Banknote },
  partnership: { icon: Handshake },
};

const FALLBACK_META: PortalChatOptionMeta = { icon: ChevronRight };

export function getPortalChatOptionMeta(value: string): PortalChatOptionMeta {
  return PORTAL_CHAT_OPTION_META[value] ?? FALLBACK_META;
}
