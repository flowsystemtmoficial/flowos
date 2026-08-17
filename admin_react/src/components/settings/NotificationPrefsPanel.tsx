import { CalendarDays, CreditCard, Mail, MessageCircle, ShoppingBag, UserPlus } from "lucide-react";
import { cn } from "@/lib/utils";
import { Switch } from "@/components/ui/switch";
import { Button } from "@/components/ui/button";

export type NotificationPrefs = {
  emailAlerts: boolean;
  whatsappOperational: boolean;
  billingReminders: boolean;
  newStudentSignup: boolean;
  newStoreOrders: boolean;
  weeklySummary: boolean;
};

export const DEFAULT_NOTIFICATION_PREFS: NotificationPrefs = {
  emailAlerts: true,
  whatsappOperational: true,
  billingReminders: true,
  newStudentSignup: true,
  newStoreOrders: true,
  weeklySummary: false,
};

const NOTIFICATION_OPTIONS: {
  key: keyof NotificationPrefs;
  label: string;
  hint: string;
  icon: typeof Mail;
}[] = [
  {
    key: "emailAlerts",
    label: "Alertas por e-mail",
    hint: "Relatórios diários e alertas de segurança da conta.",
    icon: Mail,
  },
  {
    key: "whatsappOperational",
    label: "Notificações WhatsApp",
    hint: "Lembretes automáticos enviados aos alunos.",
    icon: MessageCircle,
  },
  {
    key: "billingReminders",
    label: "Cobranças e vencimentos",
    hint: "Push no app do aluno e avisos na central quando houver mensalidades pendentes ou atrasadas.",
    icon: CreditCard,
  },
  {
    key: "newStudentSignup",
    label: "Novas matrículas",
    hint: "Saiba na hora quando um aluno se cadastrar.",
    icon: UserPlus,
  },
  {
    key: "newStoreOrders",
    label: "Novos pedidos na loja",
    hint: "Receba aviso quando um cliente concluir um pedido na loja.",
    icon: ShoppingBag,
  },
  {
    key: "weeklySummary",
    label: "Resumo semanal",
    hint: "Panorama da semana: alunos, turmas e financeiro.",
    icon: CalendarDays,
  },
];

interface NotificationPrefsPanelProps {
  prefs: NotificationPrefs;
  onPrefsChange: (prefs: NotificationPrefs) => void;
}

export function NotificationPrefsPanel({ prefs, onPrefsChange }: NotificationPrefsPanelProps) {
  const activeCount = NOTIFICATION_OPTIONS.filter((o) => prefs[o.key]).length;
  const allOn = activeCount === NOTIFICATION_OPTIONS.length;
  const allOff = activeCount === 0;

  const setAll = (value: boolean) => {
    onPrefsChange({
      emailAlerts: value,
      whatsappOperational: value,
      billingReminders: value,
      newStudentSignup: value,
      newStoreOrders: value,
      weeklySummary: value,
    });
  };

  const toggle = (key: keyof NotificationPrefs, value: boolean) => {
    onPrefsChange({ ...prefs, [key]: value });
  };

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2">
          <div className="w-1 h-3 bg-orange-500 rounded-full" />
          <p className="text-[10px] font-black uppercase tracking-widest text-muted-foreground">
            Tipos de aviso
          </p>
        </div>
        <div className="flex gap-2">
          <Button
            type="button"
            variant="outline"
            size="sm"
            disabled={allOn}
            className="h-8 text-[9px] font-black uppercase tracking-wider rounded-lg border-border bg-muted/50 hover:bg-orange-500/10 hover:text-orange-400 hover:border-orange-500/30 transition-all"
            onClick={() => setAll(true)}
          >
            Ativar todas
          </Button>
          <Button
            type="button"
            variant="ghost"
            size="sm"
            disabled={allOff}
            className="h-8 text-[9px] font-black uppercase tracking-wider rounded-lg text-muted-foreground hover:text-foreground"
            onClick={() => setAll(false)}
          >
            Desativar todas
          </Button>
        </div>
      </div>

      <ul className="grid grid-cols-1 gap-1">
        {NOTIFICATION_OPTIONS.map((option) => {
          const Icon = option.icon;
          const enabled = prefs[option.key];

          return (
            <li key={option.key}>
              <label
                className={cn(
                  "group flex cursor-pointer items-center gap-3 rounded-lg border px-3.5 py-3 transition-colors",
                  "border-border/60 bg-transparent hover:bg-muted/50",
                  enabled && "border-border",
                )}
              >
                <Icon
                  className={cn(
                    "h-4 w-4 shrink-0 transition-colors",
                    enabled ? "text-foreground" : "text-muted-foreground/60",
                  )}
                />

                <div className="min-w-0 flex-1 space-y-0.5">
                  <p
                    className={cn(
                      "text-sm font-medium transition-colors",
                      enabled ? "text-foreground" : "text-muted-foreground",
                    )}
                  >
                    {option.label}
                  </p>
                  <p className="text-xs text-muted-foreground/80 leading-snug">{option.hint}</p>
                </div>

                <Switch
                  checked={enabled}
                  onCheckedChange={(v) => toggle(option.key, v)}
                  className="shrink-0 data-[state=checked]:bg-orange-500"
                  aria-label={option.label}
                />
              </label>
            </li>
          );
        })}
      </ul>
    </div>
  );
}

export function getActiveNotificationCount(prefs: NotificationPrefs): number {
  return NOTIFICATION_OPTIONS.filter((o) => prefs[o.key]).length;
}

export const NOTIFICATION_OPTIONS_COUNT = NOTIFICATION_OPTIONS.length;
