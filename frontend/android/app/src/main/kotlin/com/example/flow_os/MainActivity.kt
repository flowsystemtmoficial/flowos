package com.example.flow_os

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val otaChannel = "fitflow/ota_installer"

    /** Conteúdo recebido pelo "Compartilhar" (só o ImobGrowth declara o filtro no manifest). */
    private var shared: Map<String, String>? = null
    private var shareChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Reabrir pelos recentes repete o Intent antigo: não é um novo compartilhamento.
        if (savedInstanceState == null && intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) {
            shared = readShared(intent)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val received = readShared(intent) ?: return
        shared = received
        shareChannel?.invokeMethod("shared", null)
    }

    private fun readShared(intent: Intent?): Map<String, String>? {
        if (intent?.action != Intent.ACTION_SEND) return null
        if (intent.type?.contains("vcard") == true) {
            @Suppress("DEPRECATION")
            val uri = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM) ?: return null
            // Só content:// — um file:// poderia apontar para arquivos do próprio app.
            if (uri.scheme != "content") return null
            return try {
                contentResolver.openInputStream(uri)?.use { stream ->
                    val buffer = CharArray(64 * 1024)
                    val read = stream.bufferedReader().read(buffer)
                    if (read > 0) mapOf("vcard" to String(buffer, 0, read)) else null
                }
            } catch (e: Exception) {
                null
            }
        }
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
        return if (text.isNullOrBlank()) null else mapOf("text" to text.take(4000))
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flowos/share").apply {
            setMethodCallHandler { call, result ->
                if (call.method != "takeShared") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                result.success(shared)
                shared = null
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, otaChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "installApk") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("bad_args", "path obrigatório", null)
                    return@setMethodCallHandler
                }
                try {
                    installApkFile(path)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("install_failed", e.message, null)
                }
            }
    }

    private fun installApkFile(path: String) {
        val file = File(path)
        if (!file.exists() || file.length() < 1L) {
            throw IllegalArgumentException("APK inválido: $path")
        }

        val authority = "${applicationContext.packageName}.ota.fileprovider"
        val uri: Uri = FileProvider.getUriForFile(this, authority, file)

        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        val flags = PackageManager.MATCH_DEFAULT_ONLY
        val resolvers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            packageManager.queryIntentActivities(intent, flags)
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(intent, flags)
        }
        for (info in resolvers) {
            grantUriPermission(
                info.activityInfo.packageName,
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        }

        startActivity(intent)
    }
}
