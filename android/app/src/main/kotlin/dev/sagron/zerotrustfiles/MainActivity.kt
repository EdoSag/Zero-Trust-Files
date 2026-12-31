package dev.sagron.zerotrustfiles

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * FlutterFragmentActivity, not FlutterActivity: the biometric unlock prompt
 * (local_auth, in the shared core) needs a FragmentActivity.
 *
 * The channel is the Phone tab's Android side (lib/phone/phone_access.dart):
 * where shared storage is, whether "All files access" is on, the settings
 * screen that turns it on, and "Open with" for one file. Listing, copying
 * and deleting are plain dart:io once access is on.
 */
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "root" -> result.success(root())
                        "granted" -> result.success(granted())
                        "request" -> {
                            request()
                            result.success(null)
                        }
                        "open" -> result.success(open(call))
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("storage", e.message, null)
                }
            }
    }

    /** Shared storage: the folder with Download, Documents, DCIM… */
    @Suppress("DEPRECATION")
    private fun root(): String = Environment.getExternalStorageDirectory().absolutePath

    private fun granted(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            Environment.isExternalStorageManager()
        } else {
            ContextCompat.checkSelfPermission(
                this, Manifest.permission.WRITE_EXTERNAL_STORAGE
            ) == PackageManager.PERMISSION_GRANTED
        }

    /** Android's own screen for it; the Phone tab looks again on return. */
    private fun request() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.READ_EXTERNAL_STORAGE,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                ),
                STORAGE_REQUEST,
            )
            return
        }
        try {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                    Uri.parse("package:$packageName"),
                )
            )
        } catch (e: ActivityNotFoundException) {
            // Some phones only have the list of all apps.
            startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
        }
    }

    /**
     * Android's "Open with" for one file. With no app for this kind of
     * file the chooser says so itself; false only when it can't be shown.
     */
    private fun open(call: MethodCall): Boolean {
        val path = call.argument<String>("path") ?: return false
        val uri = FileProvider.getUriForFile(this, "$packageName.opened", File(path))
        val view = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, call.argument<String>("mime") ?: "*/*")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return try {
            startActivity(Intent.createChooser(view, null))
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    private companion object {
        const val CHANNEL = "dev.sagron.zerotrustfiles/storage"
        const val STORAGE_REQUEST = 4101
    }
}
