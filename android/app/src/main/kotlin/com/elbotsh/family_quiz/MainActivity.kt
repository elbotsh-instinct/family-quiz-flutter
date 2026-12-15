package com.elbotsh.family_quiz

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * The one step in the update path that Flutter cannot do itself: hand a
 * downloaded APK to Android's package installer.
 *
 * Everything else about the update - asking the release for its manifest,
 * comparing versions, downloading, proving the hash - is Dart. This is the
 * native seam, and it is twenty lines rather than a package dependency.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "install" -> install(call.argument<String>("path"), result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun install(path: String?, result: MethodChannel.Result) {
        if (path == null) {
            result.error("no_path", "install was called with no file path", null)
            return
        }
        val apk = File(path)
        if (!apk.isFile) {
            // A file that is not there means the download and the install
            // disagree about where it went. Name the path rather than failing
            // silently on a tap that appears to do nothing.
            result.error("missing_apk", "no file at $path", null)
            return
        }
        // Android 8 and later: this app needs the "install unknown apps"
        // allowance. Without it the intent opens nothing at all, so say which
        // state we are in and open the one screen that fixes it.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            val settings = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName"),
            )
            settings.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(settings)
            result.success("needs_permission")
            return
        }
        try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", apk)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success("started")
        } catch (error: Exception) {
            result.error("install_failed", error.message ?: error.toString(), null)
        }
    }

    private companion object {
        const val CHANNEL = "family_quiz/installer"
    }
}
