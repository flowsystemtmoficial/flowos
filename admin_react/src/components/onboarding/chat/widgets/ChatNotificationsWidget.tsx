import { NotificationPrefsPanel } from "@/components/settings/NotificationPrefsPanel";
import { Button } from "@/components/ui/button";
import type { NotificationPrefs } from "@/components/settings/NotificationPrefsPanel";

interface ChatNotificationsWidgetProps {
  prefs: NotificationPrefs;
  onPrefsChange: (prefs: NotificationPrefs) => void;
  onConfirm: () => void;
  busy?: boolean;
}

export function ChatNotificationsWidget({
  prefs,
  onPrefsChange,
  onConfirm,
  busy,
}: ChatNotificationsWidgetProps) {
  return (
    <div className="space-y-3">
      <NotificationPrefsPanel prefs={prefs} onPrefsChange={onPrefsChange} />
      <Button
        type="button"
        onClick={onConfirm}
        disabled={busy}
        className="w-full rounded-full bg-orange-500 hover:bg-orange-600"
      >
        Salvar preferências
      </Button>
    </div>
  );
}
