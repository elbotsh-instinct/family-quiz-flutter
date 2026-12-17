package com.elbotsh.family_quiz

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.StatFs
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

/**
 * The two steps in the update path that Flutter cannot do itself: hand a
 * downloaded APK to Android's package installer, and ask the package manager
 * what a file actually is.
 *
 * Everything else about the update - asking the release for its manifest,
 * comparing versions, downloading, proving the hash, deciding what the row says
 * - is Dart. This is the native seam, and it is a few dozen lines rather than a
 * package dependency.
 *
 * `verify` exists because a SHA-256 proves the bytes and says nothing about who
 * built them. A release asset that was replaced with a correctly-hashed APK
 * signed by another key passes every check the app can make in Dart; Android
 * only refuses it at the very end, with a message that names nothing. Asking
 * first turns that into one line the person can read.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "install" -> install(call.argument<String>("path"), result)
                    "verify" -> verify(call.argument<String>("path"), result)
                    "canInstall" -> result.success(canInstallPackages())
                    "freeBytes" -> result.success(freeBytes())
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
        if (!canInstallPackages()) {
            openInstallSettings()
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

    /**
     * What the package manager says this file is: its id, its versionCode and
     * the SHA-256 of the certificate that signed it, next to the same digest for
     * the copy installed on this phone. A null answer means the file is not a
     * readable Android package, which the caller treats as a refusal.
     */
    private fun verify(path: String?, result: MethodChannel.Result) {
        if (path == null) {
            result.error("no_path", "verify was called with no file path", null)
            return
        }
        val apk = File(path)
        if (!apk.isFile) {
            result.error("missing_apk", "no file at $path", null)
            return
        }
        val archive: PackageInfo? = try {
            packageManager.getPackageArchiveInfo(path, signatureFlags())
        } catch (error: Exception) {
            null
        }
        if (archive == null) {
            result.success(null)
            return
        }
        val signature = firstSignatureSha256(archive)
        if (signature == null) {
            result.success(null)
            return
        }
        val own: PackageInfo? = try {
            packageManager.getPackageInfo(packageName, signatureFlags())
        } catch (error: Exception) {
            null
        }
        result.success(
            mapOf(
                "packageName" to archive.packageName,
                "versionCode" to versionCodeOf(archive),
                // The signers the APK itself carries. For a file, this is the
                // truth; its "history" would be the lineage a rotated key came
                // from, which is not what is being compared.
                "signatureSha256" to signature,
                "signerCount" to signerDigests(archive).size,
                // The installed app's current signer and its whole rotation
                // lineage, so a key that was rotated is accepted and a key that
                // was never part of it is not.
                "ownSignatureSha256" to own?.let { signerDigests(it).firstOrNull() },
                "ownSignatureHistory" to (own?.let { signingHistory(it) } ?: emptyList<String>()),
            ),
        )
    }

    /**
     * Room left where the update is written: the app's own files directory, the
     * same volume `getApplicationSupportDirectory()` points at. -1 when the
     * platform cannot answer, which the Dart side reads as "do not block".
     */
    private fun freeBytes(): Long = try {
        StatFs(filesDir.path).availableBytes
    } catch (error: Exception) {
        -1L
    }

    private fun canInstallPackages(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls()

    private fun openInstallSettings() {
        val settings = Intent(
            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
            Uri.parse("package:$packageName"),
        )
        settings.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(settings)
    }

    private fun signatureFlags(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }

    private fun versionCodeOf(info: PackageInfo): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode.toInt()
        } else {
            @Suppress("DEPRECATION")
            info.versionCode
        }

    /** SHA-256 of the first signing certificate, lowercase hex, or null. */
    private fun firstSignatureSha256(info: PackageInfo): String? =
        signerDigests(info).firstOrNull()

    /** SHA-256 of every certificate that actually signed this package. */
    private fun signerDigests(info: PackageInfo): List<String> {
        val certificates = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners?.toList().orEmpty()
        } else {
            @Suppress("DEPRECATION")
            info.signatures?.toList().orEmpty()
        }
        return certificates.mapNotNull { sha256(it.toByteArray()) }
    }

    /**
     * The lineage of keys the installed app has been signed with, newest first.
     * Android accepts an update signed by any key in this list, which is what
     * makes a signing-key rotation installable at all.
     */
    private fun signingHistory(info: PackageInfo): List<String> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            return signerDigests(info)
        }
        val signing = info.signingInfo ?: return emptyList()
        return signing.signingCertificateHistory.mapNotNull { sha256(it.toByteArray()) }
    }

    private fun sha256(bytes: ByteArray): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
        return digest.joinToString("") { byte -> "%02x".format(byte) }
    }

    private companion object {
        const val CHANNEL = "family_quiz/installer"
    }
}
