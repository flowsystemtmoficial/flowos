package com.fightflowtmx.app;

import android.content.Intent;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import androidx.activity.EdgeToEdge;
import com.getcapacitor.Bridge;
import com.getcapacitor.BridgeActivity;
import org.json.JSONObject;

public class MainActivity extends BridgeActivity {

    private static JSONObject pendingNotificationAction = null;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());

    @Override
    public void onCreate(Bundle savedInstanceState) {
        EdgeToEdge.enable(this);
        registerPlugin(LauncherIconPlugin.class);
        super.onCreate(savedInstanceState);
        NotificationChannelHelper.ensureDefaultChannel(this);
        captureNotificationIntent(getIntent());
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        captureNotificationIntent(intent);
        deliverFightFlowNotificationAction();
    }

    @Override
    public void onStart() {
        super.onStart();
        deliverFightFlowNotificationAction();
    }

    private void captureNotificationIntent(Intent intent) {
        if (intent == null) {
            return;
        }

        String actionId = intent.getStringExtra("ff_action_id");
        if (actionId == null) {
            return;
        }

        try {
            JSONObject detail = new JSONObject();
            detail.put("actionId", actionId);

            String studentId = intent.getStringExtra("ff_student_id");
            if (studentId != null) {
                detail.put("studentId", studentId);
            }

            String approvalType = intent.getStringExtra("ff_approval_type");
            if (approvalType != null) {
                detail.put("approvalType", approvalType);
            }

            String link = intent.getStringExtra("ff_link");
            if (link != null) {
                detail.put("link", link);
            }

            pendingNotificationAction = detail;

            intent.removeExtra("ff_action_id");
            intent.removeExtra("ff_student_id");
            intent.removeExtra("ff_approval_type");
            intent.removeExtra("ff_link");
        } catch (Exception ignored) {
            pendingNotificationAction = null;
        }
    }

    private void deliverFightFlowNotificationAction() {
        if (pendingNotificationAction == null) {
            return;
        }

        Bridge bridge = getBridge();
        if (bridge == null || bridge.getWebView() == null) {
            mainHandler.postDelayed(this::deliverFightFlowNotificationAction, 250);
            return;
        }

        try {
            JSONObject detail = pendingNotificationAction;
            pendingNotificationAction = null;

            String script =
                "window.dispatchEvent(new CustomEvent('fightflow:push-action', { detail: " +
                detail.toString() +
                " }))";
            bridge.getWebView().evaluateJavascript(script, null);
        } catch (Exception ignored) {
            pendingNotificationAction = null;
        }
    }
}
