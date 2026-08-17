package com.fightflowtmx.app;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;
import com.capacitorjs.plugins.pushnotifications.MessagingService;
import com.capacitorjs.plugins.pushnotifications.PushNotificationsPlugin;
import com.google.firebase.messaging.RemoteMessage;
import java.util.Map;

public class FightFlowMessagingService extends MessagingService {

    public static final String CHANNEL_ID = "fightflow_default";
    public static final String ACTION_APPROVE = "approve_payment";

    @Override
    public void onMessageReceived(RemoteMessage remoteMessage) {
        Map<String, String> data = remoteMessage.getData();
        if (ACTION_APPROVE.equals(data.get("actionId"))) {
            NotificationChannelHelper.ensureDefaultChannel(this);
            showApprovalNotification(data);
            PushNotificationsPlugin.sendRemoteMessage(remoteMessage);
            return;
        }
        super.onMessageReceived(remoteMessage);
    }

    private void showApprovalNotification(Map<String, String> data) {
        String title = data.containsKey("title") ? data.get("title") : "FightFlow";
        String body = data.containsKey("body") ? data.get("body") : "";
        String link = data.get("link");
        String studentId = data.get("studentId");
        String approvalType = data.get("approvalType");

        int notificationId = studentId != null ? studentId.hashCode() : (int) System.currentTimeMillis();

        Intent approveIntent = new Intent(this, MainActivity.class);
        approveIntent.setFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        approveIntent.putExtra("ff_action_id", ACTION_APPROVE);
        if (studentId != null) {
            approveIntent.putExtra("ff_student_id", studentId);
        }
        if (approvalType != null) {
            approveIntent.putExtra("ff_approval_type", approvalType);
        }
        if (link != null) {
            approveIntent.putExtra("ff_link", link);
        }

        PendingIntent approvePending = PendingIntent.getActivity(
            this,
            notificationId + 1,
            approveIntent,
            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
        );

        Intent tapIntent = new Intent(this, MainActivity.class);
        tapIntent.setFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        tapIntent.putExtra("ff_action_id", "tap");
        if (link != null) {
            tapIntent.putExtra("ff_link", link);
        }
        for (Map.Entry<String, String> entry : data.entrySet()) {
            tapIntent.putExtra("ff_data_" + entry.getKey(), entry.getValue());
        }

        PendingIntent tapPending = PendingIntent.getActivity(
            this,
            notificationId,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
        );

        NotificationCompat.Builder builder = new NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(tapPending)
            .addAction(0, "Aprovar pagamento", approvePending);

        NotificationManagerCompat.from(this).notify(notificationId, builder.build());
    }
}
