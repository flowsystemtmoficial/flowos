import type { Id } from "@convex/_generated/dataModel";
import type { PortalCategoryOption } from "@/components/portal/DailyPassCheckoutForm";
import type { MonthlyMatch } from "@/components/portal/PortalMonthlyCheckoutForm";
import type { StoreBuyerMode } from "@/components/store/StoreCheckoutBuyer";
import type {
  ChatMessage as BaseChatMessage,
  ScriptTurn as BaseScriptTurn,
  StepScript as BaseStepScript,
  ValidationResult as BaseValidationResult,
} from "@/components/chat/types";

export type PortalStepId =
  | "welcome"
  | "main_menu"
  | "member_menu"
  | "student_menu"
  | "daily_audience"
  | "daily_type"
  | "daily_form"
  | "daily_search"
  | "daily_checkout"
  | "monthly_search"
  | "monthly_confirm"
  | "monthly_checkout"
  | "registration"
  | "post_reg_bandage_question"
  | "post_reg_bandage_offer"
  | "post_reg_bandage_tutorial"
  | "store_catalog"
  | "store_audience"
  | "store_buyer"
  | "store_payment"
  | "instructor_form"
  | "sponsor_plans"
  | "sponsor_form"
  | "sponsor_checkout"
  | "tutorials_list"
  | "site_intro";

export type PortalWidgetType =
  | "student_search"
  | "daily_pass"
  | "pix_checkout"
  | "registration"
  | "store"
  | "bandage_offer"
  | "instructor"
  | "sponsor"
  | "tutorials";

export type DailyLookupMode = "new" | "existing";
export type DailyPassMode = "single" | "pack";

export type PortalEnrollmentPlan = {
  _id: Id<"plans">;
  name: string;
  description?: string;
  amount: number;
  type?: "monthly" | "daily";
  maxModalities?: number;
  maxCategories?: number;
  allowsDefaultCatchAll: boolean;
  pixCopiaECola?: string;
  pixKey?: string;
  pixRecipientName?: string;
  pixRecipientCpf?: string;
  pixBank?: string;
  pixIdentifier?: string;
};

export type PortalSponsorPlan = {
  _id: Id<"sponsorPlans">;
  name: string;
  amount: number;
  description?: string;
  benefits?: string[];
};

export type PortalDraft = {
  activeFlow: PortalStepId | null;
  dailyLookupMode: DailyLookupMode;
  dailyMode: DailyPassMode;
  dailyName: string;
  dailyPhone: string;
  dailyCategoryId: string;
  dailySearchName: string;
  dailySubmittedName: string;
  dailySelectedMatchId: string | null;
  packDates: string[];
  monthlySearchName: string;
  monthlySubmittedName: string;
  monthlySelectedMatchId: string | null;
  storeBuyerMode: StoreBuyerMode | null;
  storePaymentMethod: "pix" | "cash" | null;
  sponsorPlanId: string;
  sponsorName: string;
  sponsorEmail: string;
  sponsorPhone: string;
  sponsorWebsite: string;
  sponsorLogoStorageId: string;
  instructorName: string;
  instructorEmail: string;
  instructorPhone: string;
  instructorSpecialty: string;
  instructorInstagram: string;
  instructorBio: string;
  instructorImageStorageId: string;
  instructorComplete: boolean;
  regName: string;
  regEmail: string;
  regPhone: string;
  regBirthDate: string;
  regBirthDay: string;
  regBirthMonth: string;
  regBirthYear: string;
  regGuardianName: string;
  regGuardianPhone: string;
  regAvatarUrl: string;
  regPlanId: string;
  regSelectedModality: string;
  regCategoryIds: string[];
  regHasCoupon: boolean | null;
  regCouponCode: string;
  regPaymentMethod: "pix" | "cash" | null;
  regIsPartnership: boolean;
  regEmailRetry: boolean;
  regStudentId: string | null;
  regPaymentId: string | null;
  registrationComplete: boolean;
  regHasBandage: boolean | null;
  postRegistrationComplete: boolean;
  selectedTutorialId: string | null;
};

export type PortalContextData = {
  ctId: Id<"unidades">;
  name: string;
  logoUrl?: string;
  customDomain?: string;
  primaryColor?: string;
  phone?: string;
  address?: string;
  storeEnabled?: boolean;
  tutorialsCount?: number;
  onboardingBandage?: {
    tutorialId: Id<"ctTutorials">;
    tutorialTitle: string;
    productId?: Id<"storeProducts">;
    productName?: string;
    productPriceCents?: number;
    productImageUrl?: string;
  } | null;
  ctPix?: {
    pixCopiaECola?: string;
    pixKey?: string;
    pixRecipientName?: string;
    pixRecipientCpf?: string;
    pixBank?: string;
    pixIdentifier?: string;
  };
  dailyPlans: {
    _id: Id<"plans">;
    name: string;
    amount: number;
    description?: string;
    pixCopiaECola?: string;
  }[];
  enrollmentPlans: PortalEnrollmentPlan[];
  sponsorPlans: PortalSponsorPlan[];
  categories: (PortalCategoryOption & {
    modalities?: string[];
    isDefaultCatchAll?: boolean;
  })[];
};

export type PortalChatContext = {
  stepId: PortalStepId;
  subStepId: string;
  draft: PortalDraft;
  portal: PortalContextData;
  subdomain: string;
  isCustom: boolean;
  ctSiteHref: string;
  ctSiteExternal: boolean;
  facialAttendanceEnabled?: boolean;
  couponsEnabled?: boolean;
};

export type ChatMessage = BaseChatMessage<PortalWidgetType>;
export type ValidationResult = BaseValidationResult<PortalDraft> & {
  nextStepId?: PortalStepId;
  registrationJump?: boolean;
};
export type ScriptTurn = BaseScriptTurn<PortalChatContext, PortalDraft, PortalWidgetType> & {
  validate?: (input: string, ctx: PortalChatContext) => ValidationResult;
};
export type StepScript = BaseStepScript<PortalChatContext> & {
  turns: ScriptTurn[];
};

export type DailyMatch = {
  studentId: Id<"members">;
  displayName: string;
  categoryLabel?: string;
  categoryId?: Id<"categories">;
  phoneMasked?: string;
  studentStatus?: string;
  paymentState?: string;
};

export type PixCheckoutData = {
  ctId: Id<"unidades">;
  paymentId: Id<"payments">;
  amount: number;
  studentName?: string;
  studentPhone?: string;
  studentEmail?: string;
  pixQrCode?: string;
  pixError?: string;
  hasStaticPix?: boolean;
  pixKey?: string;
  pixRecipientName?: string;
  pixRecipientCpf?: string;
  pixBank?: string;
  pixIdentifier?: string;
};

export type PortalChatSession = {
  version: number;
  stepIdx: number;
  subStepId: string;
  messages: ChatMessage[];
  sessionTurns: { stepId: string; turnId: string; userDisplay: string }[];
  draft: PortalDraft;
  savedAt: number;
};

export type { MonthlyMatch };
