package app.looplane.looplane

import android.app.NotificationManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// AudioServiceActivity keeps one Flutter engine shared with the background
// playback service, so the UI reconnects to the music that is already playing.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The playback channel's name follows the app's language.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.looplane/notifications")
            .setMethodCallHandler { call, result ->
                if (call.method == "rename" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val manager = getSystemService(NotificationManager::class.java)
                    manager.getNotificationChannel(call.argument<String>("id"))?.let {
                        it.name = call.argument<String>("name")
                        manager.createNotificationChannel(it)
                    }
                }
                result.success(null)
            }
        // Wiki pages of towers and realms open in the browser.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.looplane/links")
            .setMethodCallHandler { call, result ->
                try {
                    val url = call.argument<String>("url")!!
                    if (call.method != "open" || !url.startsWith("https://")) {
                        result.notImplemented()
                    } else {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(null)
                    }
                } catch (e: Exception) {
                    result.error("links", e.message, null)
                }
            }
        // App updates from the home server: the APK is downloaded by Dart into
        // cache/updates/, then handed to the system installer, which asks the user.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.looplane/installer")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "version" -> {
                            val info = packageManager.getPackageInfo(packageName, 0)
                            result.success(info.versionName)
                        }
                        "canInstall" -> result.success(
                            Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls()
                        )
                        "openInstallSettings" -> {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startActivity(
                                    Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                                )
                            }
                            result.success(null)
                        }
                        "install" -> {
                            val file = File(call.argument<String>("path")!!)
                            val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("installer", e.message, null)
                }
            }
    }
}
