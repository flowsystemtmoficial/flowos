import React, { useState, useMemo } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import {
  Bell,
  Check,
  Trash2,
  Info,
  AlertTriangle,
  AlertCircle,
  ChevronRight,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import {
  Popover,
  PopoverContent,
  PopoverTrigger,
} from "@/components/ui/popover";
import {
  Sheet,
  SheetContent,
  SheetTitle,
  SheetTrigger,
} from "@/components/ui/sheet";
import { ScrollArea } from "@/components/ui/scroll-area";
import { cn } from "@/lib/utils";
import { formatDistanceToNow, differenceInDays, startOfDay } from "date-fns";
import { ptBR } from "date-fns/locale";
import { motion, AnimatePresence } from "framer-motion";
import { useIsMobile } from "@/hooks/use-mobile";

type TabFilter = "all" | "unread";

type NotificationItem = {
  _id: any;
  title: string;
  message: string;
  type: "info" | "alert" | "urgent";
  status: "read" | "unread";
  createdAt: number;
  link?: string;
};

function getTypeChipClasses(type: string) {
  switch (type) {
    case "urgent":
      return "bg-destructive/15 text-destructive ring-destructive/25";
    case "alert":
      return "bg-amber-500/15 text-amber-400 ring-amber-500/25";
    case "info":
    default:
      return "bg-blue-500/15 text-blue-400 ring-blue-500/25";
  }
}

function getTypeIcon(type: string) {
  switch (type) {
    case "urgent":
      return <AlertCircle className="w-4 h-4" />;
    case "alert":
      return <AlertTriangle className="w-4 h-4" />;
    case "info":
    default:
      return <Info className="w-4 h-4" />;
  }
}

function groupByDate(items: NotificationItem[]) {
  const today: NotificationItem[] = [];
  const week: NotificationItem[] = [];
  const older: NotificationItem[] = [];
  const todayStart = startOfDay(new Date()).getTime();
  for (const n of items) {
    const diffDays = differenceInDays(
      todayStart,
      startOfDay(n.createdAt).getTime()
    );
    if (diffDays <= 0) today.push(n);
    else if (diffDays < 7) week.push(n);
    else older.push(n);
  }
  return { today, week, older };
}

export function NotificationCenter({
  triggerClassName,
}: {
  triggerClassName?: string;
} = {}) {
  const { token } = useAuth();
  const isMobile = useIsMobile();
  const [isOpen, setIsOpen] = useState(false);
  const [tab, setTab] = useState<TabFilter>("all");

  const notifications = useQuery(
    api.notifications.get,
    token ? { token } : "skip"
  );
  const unreadCount = useQuery(
    api.notifications.getUnreadCount,
    token ? { token } : "skip"
  );

  const markAsRead = useMutation(api.notifications.markAsRead);
  const markAllAsRead = useMutation(api.notifications.markAllAsRead);
  const clearAll = useMutation(api.notifications.clearAll);

  const handleMarkAsRead = async (id: any) => {
    if (!token) return;
    try {
      await markAsRead({ token, id });
    } catch (error) {
      console.error("Erro ao marcar como lida:", error);
    }
  };

  const handleMarkAllAsRead = async () => {
    if (!token) return;
    try {
      await markAllAsRead({ token });
    } catch (error) {
      console.error("Erro ao marcar todas como lidas:", error);
    }
  };

  const handleClearAll = async () => {
    if (!token) return;
    if (window.confirm("Tem certeza que deseja limpar todas as notificações?")) {
      try {
        await clearAll({ token });
      } catch (error) {
        console.error("Erro ao limpar notificações:", error);
      }
    }
  };

  const filtered = useMemo<NotificationItem[]>(() => {
    if (!notifications) return [];
    if (tab === "unread")
      return notifications.filter((n) => n.status === "unread") as NotificationItem[];
    return notifications as NotificationItem[];
  }, [notifications, tab]);

  const grouped = useMemo(() => groupByDate(filtered), [filtered]);

  const renderGroup = (label: string, items: NotificationItem[]) => {
    if (items.length === 0) return null;
    return (
      <div key={label}>
        <div className="sticky top-0 z-10 px-4 py-1.5 bg-popover/95 backdrop-blur-sm">
          <span className="text-[10px] font-bold uppercase tracking-[0.12em] text-muted-foreground/70">
            {label}
          </span>
        </div>
        {items.map((n) => (
          <motion.div
            key={n._id}
            initial={{ opacity: 0, x: -12 }}
            animate={{ opacity: 1, x: 0 }}
            exit={{ opacity: 0, scale: 0.96 }}
            transition={{ duration: 0.18 }}
            className={cn(
              "relative group px-4 py-3.5 border-b border-border/40 last:border-0 cursor-pointer transition-colors",
              "hover:bg-accent/40",
              n.status === "unread" &&
                "bg-gradient-to-r from-primary/[0.06] to-transparent"
            )}
            onClick={() => handleMarkAsRead(n._id)}
          >
            {n.status === "unread" && (
              <span className="absolute left-0 top-2 bottom-2 w-[3px] rounded-r-full bg-primary shadow-[0_0_8px_rgba(255,122,0,0.6)]" />
            )}
            <div className="flex gap-3">
              <div
                className={cn(
                  "flex-shrink-0 w-9 h-9 rounded-xl flex items-center justify-center ring-1",
                  getTypeChipClasses(n.type)
                )}
              >
                {getTypeIcon(n.type)}
              </div>
              <div className="flex-1 min-w-0 space-y-1">
                <div className="flex items-start justify-between gap-2">
                  <p
                    className={cn(
                      "text-[13px] font-semibold leading-tight",
                      n.status === "unread"
                        ? "text-foreground"
                        : "text-muted-foreground"
                    )}
                  >
                    {n.title}
                  </p>
                  <span className="text-[10.5px] uppercase tracking-wide text-muted-foreground/80 whitespace-nowrap pt-0.5">
                    {formatDistanceToNow(n.createdAt, {
                      addSuffix: true,
                      locale: ptBR,
                    })}
                  </span>
                </div>
                <p className="text-xs text-muted-foreground line-clamp-2 leading-relaxed">
                  {n.message}
                </p>
                {n.link && (
                  <div className="flex items-center mt-1.5">
                    <span className="inline-flex items-center gap-1 text-[10px] font-bold uppercase tracking-wider text-primary bg-primary/10 px-2 py-0.5 rounded-full">
                      Ver detalhes
                      <ChevronRight className="w-3 h-3" />
                    </span>
                  </div>
                )}
              </div>
              {n.status === "unread" && !isMobile && (
                <div className="flex items-start opacity-0 group-hover:opacity-100 transition-opacity">
                  <Button
                    variant="ghost"
                    size="icon"
                    className="h-7 w-7 text-muted-foreground hover:text-primary"
                    onClick={(e) => {
                      e.stopPropagation();
                      handleMarkAsRead(n._id);
                    }}
                    title="Marcar como lida"
                  >
                    <Check className="w-3.5 h-3.5" />
                  </Button>
                </div>
              )}
            </div>
          </motion.div>
        ))}
      </div>
    );
  };

  const NotificationList = () => (
    <div className="flex flex-col h-full max-h-[560px]">
      {isMobile && (
        <div className="flex justify-center pt-2 pb-1">
          <div className="w-10 h-1 rounded-full bg-muted-foreground/30" />
        </div>
      )}
      <div className="px-4 pt-4 pb-3">
        <div className="flex items-center justify-between gap-2">
          <div className="flex items-center gap-2">
            <h3 className="font-bold text-lg leading-none">Notificações</h3>
            {unreadCount ? (
              <span className="inline-flex items-center justify-center min-w-[22px] h-5 px-1.5 text-[11px] font-bold rounded-full bg-primary/15 text-primary border border-primary/30">
                {unreadCount}
              </span>
            ) : null}
          </div>
          {notifications && notifications.length > 0 && (
            <div className="flex items-center gap-0.5 bg-muted/40 rounded-full p-0.5">
              <Button
                variant="ghost"
                size="icon"
                onClick={handleMarkAllAsRead}
                title="Marcar todas como lidas"
                className="h-7 w-7 rounded-full text-muted-foreground hover:text-foreground hover:bg-background"
              >
                <Check className="w-3.5 h-3.5" />
              </Button>
              <Button
                variant="ghost"
                size="icon"
                onClick={handleClearAll}
                title="Limpar tudo"
                className="h-7 w-7 rounded-full text-muted-foreground hover:text-destructive hover:bg-background"
              >
                <Trash2 className="w-3.5 h-3.5" />
              </Button>
            </div>
          )}
        </div>

        <div className="mt-3 flex items-center gap-1">
          {(["all", "unread"] as TabFilter[]).map((t) => (
            <button
              key={t}
              type="button"
              onClick={() => setTab(t)}
              className={cn(
                "text-[11px] font-semibold px-3 py-1.5 rounded-full transition-all",
                tab === t
                  ? "bg-primary/15 text-primary ring-1 ring-primary/30"
                  : "text-muted-foreground hover:bg-muted/60 hover:text-foreground"
              )}
            >
              {t === "all" ? "Todas" : "Não lidas"}
              {t === "unread" && unreadCount ? (
                <span className="ml-1.5 opacity-80">{unreadCount}</span>
              ) : null}
            </button>
          ))}
        </div>
      </div>

      <div className="relative h-px">
        <div className="absolute inset-x-0 top-0 h-px bg-border/60" />
        <div className="absolute inset-x-0 top-0 h-px bg-gradient-to-r from-transparent via-primary/40 to-transparent" />
      </div>

      <ScrollArea className="flex-1">
        {notifications === undefined ? (
          <div className="p-8 text-center space-y-3">
            <div className="flex justify-center">
              <div className="w-8 h-8 border-4 border-primary border-t-transparent rounded-full animate-spin" />
            </div>
            <p className="text-sm text-muted-foreground">Carregando...</p>
          </div>
        ) : filtered.length === 0 ? (
          <div className="p-12 text-center space-y-4">
            <div className="relative mx-auto w-20 h-20">
              <div className="absolute inset-0 rounded-full bg-primary/10 blur-xl" />
              <div className="relative w-20 h-20 rounded-full bg-gradient-to-br from-primary/20 to-primary/5 border border-primary/20 flex items-center justify-center">
                <motion.div
                  animate={{ rotate: [0, -8, 8, -4, 4, 0] }}
                  transition={{
                    duration: 2,
                    repeat: Infinity,
                    repeatDelay: 3,
                  }}
                >
                  <Bell className="w-8 h-8 text-primary" />
                </motion.div>
              </div>
            </div>
            <div className="space-y-1">
              <p className="font-semibold text-base">
                {tab === "unread" ? "Nenhuma não lida" : "Tudo em ordem!"}
              </p>
              <p className="text-sm text-muted-foreground">
                {tab === "unread"
                  ? "Você não tem notificações pendentes."
                  : "Você não tem novas notificações."}
              </p>
            </div>
          </div>
        ) : (
          <div className="flex flex-col">
            <AnimatePresence initial={false}>
              {renderGroup("Hoje", grouped.today)}
              {renderGroup("Esta semana", grouped.week)}
              {renderGroup("Anteriores", grouped.older)}
            </AnimatePresence>
          </div>
        )}
      </ScrollArea>
    </div>
  );

  if (isMobile) {
    return (
      <Sheet open={isOpen} onOpenChange={setIsOpen}>
        <SheetTrigger asChild>
          <Button
            variant="ghost"
            size="icon"
            className={cn(
              "relative text-muted-foreground hover:text-foreground hover:bg-accent transition-all duration-200",
              triggerClassName,
            )}
            aria-label="Notificações"
          >
            <Bell className="w-5 h-5" />
            {unreadCount ? (
              <span className="absolute -top-0.5 -right-0.5 min-w-[16px] h-4 px-1 rounded-full bg-primary text-[10px] font-bold text-primary-foreground flex items-center justify-center shadow-[0_0_8px_rgba(255,122,0,0.6)] animate-pulse">
                {unreadCount > 9 ? "9+" : unreadCount}
              </span>
            ) : null}
          </Button>
        </SheetTrigger>
        <SheetContent
          side="bottom"
          className="p-0 rounded-t-3xl border-t h-[80vh]"
        >
          <SheetTitle className="sr-only">Notificações</SheetTitle>
          <NotificationList />
        </SheetContent>
      </Sheet>
    );
  }

  return (
    <Popover open={isOpen} onOpenChange={setIsOpen}>
      <PopoverTrigger asChild>
        <Button
          variant="ghost"
          size="icon"
          className={cn(
            "relative text-muted-foreground hover:text-foreground hover:bg-accent transition-all duration-200",
            triggerClassName,
          )}
          aria-label="Notificações"
        >
          <Bell className="w-5 h-5" />
          {unreadCount ? (
            <span className="absolute -top-0.5 -right-0.5 min-w-[16px] h-4 px-1 rounded-full bg-primary text-[10px] font-bold text-primary-foreground flex items-center justify-center shadow-[0_0_8px_rgba(255,122,0,0.6)] animate-pulse">
              {unreadCount > 9 ? "9+" : unreadCount}
            </span>
          ) : null}
        </Button>
      </PopoverTrigger>
      <PopoverContent
        className="w-[400px] p-0 mr-4 mt-2 rounded-2xl border border-border/80 bg-popover/95 backdrop-blur-md shadow-[0_0_24px_rgba(255,122,0,0.08),_0_8px_32px_rgba(0,0,0,0.6)]"
        align="end"
      >
        <NotificationList />
      </PopoverContent>
    </Popover>
  );
}
