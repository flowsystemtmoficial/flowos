import { useState } from "react";
import { Link } from "wouter";
import { useUnreadNotificationCount } from "@/hooks/use-unread-notification-count";
import { Bell } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { NotificationsFeed } from "@/components/notifications/NotificationsFeed";
import { NOTIFICATION_ROUTES } from "@/lib/notificationRoutes";

export function NotificationBellLink() {
  const unreadCount = useUnreadNotificationCount();

  return (
    <Link href={NOTIFICATION_ROUTES.inbox}>
      <Button
        variant="ghost"
        size="icon"
        className="relative text-muted-foreground hover:text-foreground hover:bg-accent transition-all duration-200"
        aria-label={
          unreadCount
            ? `Notificações, ${unreadCount} não lida${unreadCount !== 1 ? "s" : ""}`
            : "Notificações"
        }
      >
        <Bell className="w-5 h-5" />
        {unreadCount ? (
          <span className="absolute -top-0.5 -right-0.5 min-w-[16px] h-4 px-1 rounded-full bg-primary text-[10px] font-bold text-primary-foreground flex items-center justify-center shadow-[0_0_8px_rgba(255,122,0,0.6)] animate-pulse">
            {unreadCount > 9 ? "9+" : unreadCount}
          </span>
        ) : null}
      </Button>
    </Link>
  );
}

export function NotificationCenter() {
  const [isOpen, setIsOpen] = useState(false);
  const unreadCount = useUnreadNotificationCount();

  return (
    <Popover open={isOpen} onOpenChange={setIsOpen}>
      <PopoverTrigger asChild>
        <Button
          variant="ghost"
          size="icon"
          className="relative text-muted-foreground hover:text-foreground hover:bg-accent transition-all duration-200"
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
        <NotificationsFeed variant="embedded" onNavigate={() => setIsOpen(false)} />
      </PopoverContent>
    </Popover>
  );
}
