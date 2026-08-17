import { Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  DailyPassCategorySection,
  DailyPassIdentityFields,
  DailyPassPackCheckoutSummary,
  DailyPassPackDatesSection,
  DailyPassPriceHero,
  DailyPassSubmitButton,
  type DailyPassMode,
  type PortalCategoryOption,
} from "@/components/portal/DailyPassCheckoutForm";

type ChatDailyPassWidgetProps = {
  primaryColor: string;
  mode: DailyPassMode;
  name: string;
  phone: string;
  categoryId: string;
  packDates: string[];
  categories: PortalCategoryOption[];
  dailyAmount: number;
  packTotalAmount: number;
  packSessionMinDate: string;
  onNameChange: (v: string) => void;
  onPhoneChange: (v: string) => void;
  onCategoryChange: (v: string) => void;
  onPackDatesChange: (dates: string[]) => void;
  onConfirm: () => void;
  busy?: boolean;
};

export function ChatDailyPassWidget({
  primaryColor,
  mode,
  name,
  phone,
  categoryId,
  packDates,
  categories,
  dailyAmount,
  packTotalAmount,
  packSessionMinDate,
  onNameChange,
  onPhoneChange,
  onCategoryChange,
  onPackDatesChange,
  onConfirm,
  busy,
}: ChatDailyPassWidgetProps) {
  const filledPackDates = packDates.map((d) => d.trim()).filter(Boolean);

  return (
    <div className="space-y-4">
      <DailyPassPriceHero
        mode={mode}
        unitAmount={dailyAmount}
        totalAmount={packTotalAmount}
        sessionCount={filledPackDates.length}
        primaryColor={primaryColor}
      />

      <DailyPassIdentityFields
        name={name}
        phone={phone}
        onNameChange={onNameChange}
        onPhoneChange={onPhoneChange}
      />

      <DailyPassCategorySection
        categories={categories}
        selectedId={categoryId}
        onSelect={onCategoryChange}
        primaryColor={primaryColor}
      />

      {mode === "pack" && (
        <DailyPassPackDatesSection
          packDates={packDates}
          filledDates={filledPackDates}
          minDate={packSessionMinDate}
          primaryColor={primaryColor}
          onPackDatesChange={onPackDatesChange}
        />
      )}

      <DailyPassSubmitButton
        mode={mode}
        primaryColor={primaryColor}
        isLoading={!!busy}
        disabled={!!busy}
        onClick={onConfirm}
      />
    </div>
  );
}

export function ChatDailyPassCheckoutSummary({
  mode,
  primaryColor,
  packSessionDates,
}: {
  mode: DailyPassMode;
  primaryColor: string;
  packSessionDates: string[];
}) {
  if (mode !== "pack" || packSessionDates.length === 0) return null;
  return (
    <DailyPassPackCheckoutSummary sessionDates={packSessionDates} primaryColor={primaryColor} />
  );
}
