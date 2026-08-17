package com.fightflowtmx.app;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Context;
import android.os.Build;

public final class NotificationChannelHelper {

    private NotificationChannelHelper() {}

    public static void ensureDefaultChannel(Context context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return;
        }

        NotificationManager manager = context.getSystemService(NotificationManager.class);
        if (manager == null) {
            return;
        }

        NotificationChannel existing = manager.getNotificationChannel(FightFlowMessagingService.CHANNEL_ID);
        if (existing != null) {
            return;
        }

        NotificationChannel channel = new NotificationChannel(
            FightFlowMessagingService.CHANNEL_ID,
            "FightFlow",
            NotificationManager.IMPORTANCE_HIGH
        );
        channel.setDescription("Notificações operacionais do FightFlow");
        manager.createNotificationChannel(channel);
    }
}
