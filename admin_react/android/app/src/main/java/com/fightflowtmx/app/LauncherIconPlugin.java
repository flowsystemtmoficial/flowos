package com.fightflowtmx.app;

import android.content.ComponentName;
import android.content.Context;
import android.content.pm.PackageManager;
import android.content.res.AssetManager;
import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;

@CapacitorPlugin(name = "LauncherIcon")
public class LauncherIconPlugin extends Plugin {

    private static final String MANIFEST_ASSET = "branded-launcher-manifest.json";
    private List<String> knownAliases = null;
    private String currentAlias = "LauncherDefault";

    private List<String> getKnownAliases() {
        if (knownAliases != null) {
            return knownAliases;
        }

        knownAliases = new ArrayList<>();
        knownAliases.add("LauncherDefault");

        try {
            Context context = getContext();
            AssetManager assets = context.getAssets();
            InputStream stream = assets.open(MANIFEST_ASSET);
            BufferedReader reader = new BufferedReader(
                new InputStreamReader(stream, StandardCharsets.UTF_8)
            );
            StringBuilder jsonBuilder = new StringBuilder();
            String line;
            while ((line = reader.readLine()) != null) {
                jsonBuilder.append(line);
            }
            reader.close();

            JSONObject manifest = new JSONObject(jsonBuilder.toString());
            JSONArray aliases = manifest.optJSONArray("aliases");
            if (aliases != null) {
                for (int i = 0; i < aliases.length(); i++) {
                    String alias = aliases.optString(i, "").trim();
                    if (!alias.isEmpty() && !knownAliases.contains(alias)) {
                        knownAliases.add(alias);
                    }
                }
            }
        } catch (Exception ignored) {
            // Manifest ausente ou inválido — só LauncherDefault disponível.
        }

        return knownAliases;
    }

    private void setEnabledAlias(String targetAlias) {
        PackageManager pm = getContext().getPackageManager();
        String packageName = getContext().getPackageName();

        for (String alias : getKnownAliases()) {
            ComponentName component = new ComponentName(packageName, packageName + "." + alias);
            int state =
                alias.equals(targetAlias)
                    ? PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                    : PackageManager.COMPONENT_ENABLED_STATE_DISABLED;

            pm.setComponentEnabledSetting(
                component,
                state,
                PackageManager.DONT_KILL_APP
            );
        }

        currentAlias = targetAlias;
    }

    @PluginMethod
    public void setAlias(PluginCall call) {
        String alias = call.getString("alias");
        if (alias == null || alias.trim().isEmpty()) {
            call.reject("alias é obrigatório");
            return;
        }

        alias = alias.trim();
        if (!getKnownAliases().contains(alias)) {
            call.reject("Alias de launcher desconhecido: " + alias);
            return;
        }

        try {
            setEnabledAlias(alias);
            JSObject result = new JSObject();
            result.put("alias", alias);
            call.resolve(result);
        } catch (Exception error) {
            call.reject("Falha ao trocar ícone do launcher: " + error.getMessage());
        }
    }

    @PluginMethod
    public void reset(PluginCall call) {
        try {
            setEnabledAlias("LauncherDefault");
            JSObject result = new JSObject();
            result.put("alias", "LauncherDefault");
            call.resolve(result);
        } catch (Exception error) {
            call.reject("Falha ao resetar ícone do launcher: " + error.getMessage());
        }
    }

    @PluginMethod
    public void getCurrentAlias(PluginCall call) {
        JSObject result = new JSObject();
        result.put("alias", currentAlias);
        call.resolve(result);
    }
}
